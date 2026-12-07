-- 050_admin_enhancements.sql
-- Additive enhancements for Everlane Admin Panel:
-- Wallet/coin balances, manual adjustments with reasons, withdrawal requests,
-- subscription status listing, and secure config backup/restore.
-- Preserves all existing tables, RPCs, and user data.

-- 1. Add coin_balance column to profiles (safe & non-destructive)
alter table public.profiles
  add column if not exists coin_balance integer not null default 0 check (coin_balance >= 0);

-- 2. Wallet transactions & withdrawal requests
create table if not exists public.wallet_transactions (
  id bigint generated always as identity primary key,
  user_id uuid references public.profiles (id) on delete set null,
  kind text not null check (kind in ('credit', 'debit', 'deposit', 'withdrawal')),
  amount integer not null check (amount > 0),
  balance_after integer not null default 0,
  reason text not null default '',
  reference text not null default '',
  status text not null default 'completed' check (status in ('completed', 'pending', 'approved', 'rejected')),
  admin_id uuid,
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);
create index if not exists wallet_transactions_user_idx on public.wallet_transactions (user_id, created_at desc);
create index if not exists wallet_transactions_status_idx on public.wallet_transactions (status, created_at desc);

alter table public.wallet_transactions enable row level security;
revoke all on public.wallet_transactions from anon, authenticated;

-- 3. Return coin balances map for directory without breaking existing admin_members() signature
create or replace function public.admin_wallet_balances()
returns table (user_id uuid, coin_balance integer)
language plpgsql stable security definer set search_path = public as $$
begin
  perform public.require_admin('members');
  return query
    select p.id, p.coin_balance
      from public.profiles p
     where not p.is_bot;
end $$;

-- 4. Manual coin adjustment (add or deduct) with mandatory reason
create or replace function public.admin_wallet_adjust(
  p_user_id uuid,
  p_amount integer,
  p_reason text,
  p_kind text default 'credit'
)
returns integer
language plpgsql security definer set search_path = public as $$
declare
  cur integer;
  nxt integer;
  clean_reason text := trim(coalesce(p_reason, ''));
begin
  perform public.require_admin('billing');
  if p_amount is null or p_amount <= 0 then
    raise exception 'amount must be greater than 0';
  end if;
  if clean_reason = '' then
    raise exception 'a reason is required for every manual adjustment';
  end if;
  if p_kind not in ('credit', 'debit') then
    raise exception 'invalid adjustment type';
  end if;

  select coin_balance into cur from public.profiles where id = p_user_id for update;
  if not found then
    raise exception 'member not found';
  end if;

  nxt := case when p_kind = 'credit' then cur + p_amount else cur - p_amount end;
  if nxt < 0 then
    raise exception 'insufficient coin balance (current: %)', cur;
  end if;

  update public.profiles set coin_balance = nxt where id = p_user_id;

  insert into public.wallet_transactions (user_id, kind, amount, balance_after, reason, status, admin_id, reviewed_at)
  values (p_user_id, p_kind, p_amount, nxt, clean_reason, 'completed', auth.uid(), now());

  perform public.log_admin(
    'wallet_' || p_kind,
    p_user_id,
    jsonb_build_object('amount', p_amount, 'balance_after', nxt, 'reason', clean_reason)
  );
  return nxt;
end $$;

-- 5. Wallet & withdrawal transaction history
create or replace function public.admin_wallet_history(p_user_id uuid default null, p_kind text default null)
returns table (
  id bigint,
  user_id uuid,
  member_name text,
  member_email text,
  kind text,
  amount integer,
  balance_after integer,
  reason text,
  reference text,
  status text,
  admin_email text,
  created_at timestamptz,
  reviewed_at timestamptz
)
language plpgsql stable security definer set search_path = public as $$
#variable_conflict use_column
begin
  perform public.require_admin('billing');
  return query
    select w.id, w.user_id, coalesce(p.name, '')::text, coalesce(au.email, '')::text,
           w.kind, w.amount, w.balance_after, w.reason, w.reference, w.status,
           coalesce(ad.email, '')::text, w.created_at, w.reviewed_at
      from public.wallet_transactions w
      left join public.profiles p on p.id = w.user_id
      left join auth.users au on au.id = w.user_id
      left join auth.users ad on ad.id = w.admin_id
     where (p_user_id is null or w.user_id = p_user_id)
       and (p_kind is null or p_kind = '' or w.kind = p_kind)
     order by (w.status = 'pending') desc, w.created_at desc
     limit 500;
end $$;

-- 6. Approve or reject pending withdrawal requests
create or replace function public.admin_review_withdrawal(p_id bigint, p_approve boolean, p_reason text default '')
returns void
language plpgsql security definer set search_path = public as $$
declare
  w public.wallet_transactions;
  nxt integer;
begin
  perform public.require_admin('billing');
  select * into w from public.wallet_transactions where id = p_id for update;
  if not found then raise exception 'withdrawal request not found'; end if;
  if w.status <> 'pending' then raise exception 'already reviewed'; end if;

  if p_approve then
    update public.wallet_transactions
       set status = 'approved',
           reason = coalesce(nullif(trim(p_reason), ''), w.reason),
           admin_id = auth.uid(),
           reviewed_at = now()
     where id = p_id;
  else
    -- Refund deducted coins if withdrawal is rejected
    if w.user_id is not null then
      update public.profiles
         set coin_balance = coin_balance + w.amount
       where id = w.user_id
       returning coin_balance into nxt;
    end if;
    update public.wallet_transactions
       set status = 'rejected',
           reason = coalesce(nullif(trim(p_reason), ''), 'Withdrawal rejected'),
           balance_after = coalesce(nxt, w.balance_after),
           admin_id = auth.uid(),
           reviewed_at = now()
     where id = p_id;
  end if;

  perform public.log_admin(
    case when p_approve then 'withdrawal_approved' else 'withdrawal_rejected' end,
    w.user_id,
    jsonb_build_object('id', p_id, 'amount', w.amount, 'reason', p_reason)
  );
end $$;

-- 7. Subscription status overview (active, expired, cancelled/free)
create or replace function public.admin_subscription_list()
returns table (
  user_id uuid,
  member_name text,
  member_email text,
  plan text,
  plan_until timestamptz,
  sub_state text,
  last_paid_at timestamptz,
  total_spent numeric
)
language plpgsql stable security definer set search_path = public as $$
begin
  perform public.require_admin('billing');
  return query
    select p.id, coalesce(p.name, '')::text, coalesce(au.email, '')::text,
           p.plan, p.plan_until,
           case
             when p.plan in ('plus', 'gold', 'platinum') and (p.plan_until is null or p.plan_until > now()) then 'active'
             when p.plan in ('plus', 'gold', 'platinum') and p.plan_until <= now() then 'expired'
             else 'cancelled'
           end as sub_state,
           (select max(t.created_at) from public.transactions t where t.user_id = p.id and t.status = 'paid'),
           coalesce((select sum(t.amount) from public.transactions t where t.user_id = p.id and t.status = 'paid'), 0)
      from public.profiles p
      left join auth.users au on au.id = p.id
     where not p.is_bot
       and (p.plan in ('plus', 'gold', 'platinum') or exists (select 1 from public.transactions t where t.user_id = p.id))
     order by p.plan_until desc nulls last, p.created_at desc
     limit 500;
end $$;

-- 8. Secure backup export (configuration & content, no user PII/secrets)
create or replace function public.admin_backup_export()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform public.require_admin('team');
  return jsonb_build_object(
    'exported_at', now(),
    'app_config', (select coalesce(jsonb_agg(row_to_json(c)), '[]'::jsonb) from public.app_config c),
    'plan_prices', (select coalesce(jsonb_agg(row_to_json(p)), '[]'::jsonb) from public.plan_prices p),
    'promo_codes', (select coalesce(jsonb_agg(row_to_json(r)), '[]'::jsonb) from public.promo_codes r),
    'iap_products', (select coalesce(jsonb_agg(row_to_json(i)), '[]'::jsonb) from public.iap_products i),
    'faq', (select coalesce(jsonb_agg(row_to_json(f)), '[]'::jsonb) from public.faq f),
    'legal_docs', (select coalesce(jsonb_agg(row_to_json(l)), '[]'::jsonb) from public.legal_docs l)
  );
end $$;

-- 9. Secure config restore from backup JSON
create or replace function public.admin_backup_restore(p_data jsonb)
returns void
language plpgsql security definer set search_path = public as $$
declare
  item jsonb;
begin
  perform public.require_admin('team');
  if p_data ? 'app_config' then
    for item in select * from jsonb_array_elements(p_data->'app_config') loop
      insert into public.app_config (key, value, updated_at, updated_by)
      values (item->>'key', item->'value', now(), auth.uid())
      on conflict (key) do update set value = excluded.value, updated_at = now(), updated_by = auth.uid();
    end loop;
  end if;
  perform public.log_admin('backup_restored', null, jsonb_build_object('keys', jsonb_array_length(coalesce(p_data->'app_config', '[]'::jsonb))));
end $$;

revoke all on function public.admin_wallet_balances() from public, anon;
revoke all on function public.admin_wallet_adjust(uuid, integer, text, text) from public, anon;
revoke all on function public.admin_wallet_history(uuid, text) from public, anon;
revoke all on function public.admin_review_withdrawal(bigint, boolean, text) from public, anon;
revoke all on function public.admin_subscription_list() from public, anon;
revoke all on function public.admin_backup_export() from public, anon;
revoke all on function public.admin_backup_restore(jsonb) from public, anon;

grant execute on function public.admin_wallet_balances() to authenticated;
grant execute on function public.admin_wallet_adjust(uuid, integer, text, text) to authenticated;
grant execute on function public.admin_wallet_history(uuid, text) to authenticated;
grant execute on function public.admin_review_withdrawal(bigint, boolean, text) to authenticated;
grant execute on function public.admin_subscription_list() to authenticated;
grant execute on function public.admin_backup_export() to authenticated;
grant execute on function public.admin_backup_restore(jsonb) to authenticated;
