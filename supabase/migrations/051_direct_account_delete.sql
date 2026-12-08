-- 051_direct_account_delete.sql
-- Allows admins with 'purge' (or 'moderate' for standard delete) to permanently
-- delete a member account in one step without requiring a prior soft-delete.

create or replace function public.admin_purge_member(member uuid)
 returns jsonb
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  p public.profiles;
  files jsonb;
begin
  if not public.has_perm('purge') and not public.has_perm('moderate') then
    raise exception 'not allowed';
  end if;
  select * into p from public.profiles where id = member;
  if not found then raise exception 'member not found'; end if;
  if member = auth.uid() then raise exception 'you can''t delete your own account from admin'; end if;

  files := jsonb_build_object(
    'photos', to_jsonb(coalesce(p.photos, '{}')),
    'voice', to_jsonb(array_remove(array[coalesce(p.voice_path, '')], '')),
    'verifications', coalesce((select jsonb_agg(f) from public.verification_requests r,
                                unnest(r.frames) f where r.user_id = member), '[]'));

  perform public.log_admin('purge', member, jsonb_build_object('name', p.name));

  -- End any active sessions and permanently delete from auth.users (cascades to profiles & all user tables)
  delete from auth.sessions where user_id = member;
  delete from auth.users where id = member;

  return files;
end $function$;

revoke all on function public.admin_purge_member(uuid) from public, anon;
grant execute on function public.admin_purge_member(uuid) to authenticated;
