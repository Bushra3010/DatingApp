import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'admin.dart';
import 'cities.dart';
import 'crossed_paths.dart';
import 'match_celebration.dart';
import 'models.dart';
import 'photo_picker.dart';
import 'selfie_verification.dart';
import 'theme.dart';
import 'voice.dart';
import 'widgets.dart';
import 'hangouts.dart';
import 'introductions.dart';
import 'legal.dart';
import 'onboarding.dart';
import 'responsive.dart';
import 'support.dart';
import 'upi.dart';

class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({super.key, required this.store});
  final PreviewStore store;

  /// No snackbar here: it would cover the Undo button in the action row.
  void pass(BuildContext context, Person person) {
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    store.skip(person);
  }

  /// Right swipe: a plain like on the whole profile, without the composer.
  bool swipeLike(BuildContext context, Person person) {
    if (store.outOfLikes) {
      showOutOfLikes(context, store);
      return false;
    }
    HapticFeedback.lightImpact();
    store.like(person, target: 'profile');
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('You liked ${person.name}')));
    return true;
  }

  void undoPass(BuildContext context) {
    if (!store.canRewind) {
      showUpgrade(context, store,
          title: 'Passed by mistake?',
          detail:
              'Rewind brings back the last profile you passed on. It comes with Plus, Gold and Platinum.');
      return;
    }
    final person = store.undoLastPass();
    if (person == null) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    showNotice(context, '${person.name} is back');
  }

  @override
  Widget build(BuildContext context) {
    final people = store.discover;
    if (people.isEmpty) {
      if (!store.paused && store.refreshingDiscover) {
        return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text('Finding people nearby…',
              style: TextStyle(color: EverlaneColors.muted)),
        ]));
      }
      final empty = EmptyState(
        icon: Icons.wb_sunny_outlined,
        title: store.paused ? 'Take your time.' : 'You’re all caught up.',
        detail: store.paused
            ? 'Your profile is paused. Your conversations are still here.'
            : 'Try widening your preferences to meet more people.',
        action: Column(children: [
          FilledButton(
              onPressed: () {
                if (store.paused) {
                  store.paused = false;
                  store.update();
                } else {
                  showFilters(context, store);
                }
              },
              child: Text(
                  store.paused ? 'Resume discovering' : 'Adjust preferences')),
          if (!store.paused && store.canUndo && store.settings.rewind) ...[
            const SizedBox(height: 8),
            TextButton.icon(
                onPressed: () => undoPass(context),
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: const Text('Undo last pass')),
          ],
        ]),
      );
      if (store.banner == null) return empty;
      return ListView(children: [AnnouncementBanner(store: store), empty]);
    }
    final person = people.first;
    final card = GlobalObjectKey<SwipeCardState>(person);

    /// The buttons send the card off the same way a swipe does.
    void like() {
      if (store.outOfLikes) {
        showOutOfLikes(context, store);
        return;
      }
      HapticFeedback.lightImpact();
      final swipe = card.currentState;
      if (swipe == null) {
        showLikeComposer(context, store, person, 'photo');
      } else {
        swipe.flyOut(
            right: true,
            then: () {
              if (context.mounted) {
                showLikeComposer(context, store, person, 'photo');
              }
            });
      }
    }

    void passTap() {
      final swipe = card.currentState;
      if (swipe == null) {
        pass(context, person);
      } else {
        swipe.flyOut(
            right: false,
            then: () {
              if (context.mounted) pass(context, person);
            });
      }
    }

    void details() => Navigator.push(
        context,
        editorialRoute<void>(
            (_) => PersonDetailsScreen(person: person, store: store)));
    final flags = store.settings;
    final swipeCard = SwipeCard(
        key: card,
        onLike: () => swipeLike(context, person),
        onPass: () => pass(context, person),
        child: _PersonCard(
            person: person,
            onOpen: details,
            onMore: () => showSafety(context, store, person),
            onBoost: flags.boost ? () => showBoost(context, store) : null,
            onPass: passTap,
            onLike: like,
            onSpark:
                flags.sparks ? () => showSpark(context, store, person) : null,
            showUndo: flags.rewind,
            onUndo: store.canUndo ? () => undoPass(context) : null,
            onPrompt: (target) {
              HapticFeedback.selectionClick();
              showCommentComposer(context, store, person, target);
            }));
    if (isWide(context)) {
      return LayoutBuilder(builder: (context, c) {
        final twoPane = c.maxWidth >= Breakpoints.twoPane;
        final pad = centredPadding(c.maxWidth, twoPane ? 1180 : 560,
            const EdgeInsets.symmetric(horizontal: 32));
        final header = Padding(
            padding: EdgeInsets.fromLTRB(pad.left, 28, pad.right, 18),
            child: Row(children: [
              Expanded(
                  child: Text('Discover',
                      style: EverlaneFonts.playfair(
                          size: 34,
                          weight: FontWeight.w700,
                          color: EverlaneColors.plum))),
              OutlinedButton.icon(
                  onPressed: () => showFilters(context, store),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('Preferences')),
            ]));
        return Column(children: [
          AnnouncementBanner(store: store),
          header,
          Expanded(
              child: Padding(
                  padding: EdgeInsets.fromLTRB(pad.left, 0, pad.right, 28),
                  child: twoPane
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                              // A portrait card, sized from the height
                              // available, never stretched to the width.
                              LayoutBuilder(
                                  builder: (context, cc) => SizedBox(
                                      width: (cc.maxHeight * .7)
                                          .clamp(340.0, 500.0),
                                      child: swipeCard)),
                              const SizedBox(width: 32),
                              Expanded(
                                  child: Container(
                                      decoration: BoxDecoration(
                                          color: EverlaneColors.card,
                                          borderRadius:
                                              BorderRadius.circular(28),
                                          border: Border.all(
                                              color: EverlaneColors.line)),
                                      child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(28),
                                          child: ListView(
                                              key: ObjectKey(person),
                                              padding: const EdgeInsets.all(28),
                                              children: personDetails(
                                                  context, store, person))))),
                            ])
                      : Center(
                          child:
                              AspectRatio(aspectRatio: .7, child: swipeCard)))),
        ]);
      });
    }
    return Column(children: [
      AnnouncementBanner(store: store),
      Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: SizedBox(
              width: double.infinity,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Discover',
                        style: EverlaneFonts.playfair(
                            size: 30,
                            weight: FontWeight.w700,
                            color: EverlaneColors.plum)),
                  ]))),
      Expanded(
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: swipeCard)),
      const SizedBox(height: 10),
    ]);
  }
}

/// A round action laid over the Discover card: a [gradient] or solid [fill]
/// circle with a soft shadow, faded when [onTap] is null.
class _RoundAction extends StatelessWidget {
  const _RoundAction(
      {required this.icon,
      required this.label,
      required this.color,
      required this.size,
      required this.onTap,
      this.fill,
      this.gradient,
      this.glow});
  final IconData icon;
  final String label;
  final Color color;
  final double size;
  final Color? fill;
  final Gradient? gradient;

  /// Shadow colour; a dark drop shadow when null.
  final Color? glow;

  /// Null shows the button faded and disabled.
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: onTap == null ? .4 : 1,
      child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: gradient,
              color: gradient == null
                  ? fill ?? Colors.white.withValues(alpha: .16)
                  : null,
              border: gradient == null && fill == null
                  ? Border.all(color: Colors.white.withValues(alpha: .22))
                  : null,
              boxShadow: [
                BoxShadow(
                    color: glow ?? Colors.black.withValues(alpha: .35),
                    blurRadius: glow == null ? 14 : 28,
                    offset: const Offset(0, 8))
              ]),
          child: IconButton(
              tooltip: label,
              onPressed: onTap,
              icon: Icon(icon, color: color, size: size * .45))));
}

/// Drag the card right to like or left to pass. Short drags spring back.
/// Each new card eases in; [SwipeCardState.flyOut] lets buttons send it off.
class SwipeCard extends StatefulWidget {
  const SwipeCard(
      {super.key,
      required this.child,
      required this.onLike,
      required this.onPass});
  final Widget child;

  /// Returns false when the like is refused, which springs the card back.
  final bool Function() onLike;
  final VoidCallback onPass;
  @override
  State<SwipeCard> createState() => SwipeCardState();
}

class SwipeCardState extends State<SwipeCard> with TickerProviderStateMixin {
  late final controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420))
    ..addListener(() => setState(() => dx = animation.value));
  late final enter = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 320))
    ..forward();
  Animation<double> animation = const AlwaysStoppedAnimation(0);
  double dx = 0;
  double width = 0;
  bool leaving = false;

  @override
  void dispose() {
    controller.dispose();
    enter.dispose();
    super.dispose();
  }

  /// Sends the card off to the right (like) or left (pass), then runs [then].
  Future<void> flyOut({required bool right, required VoidCallback then}) async {
    if (leaving) return;
    leaving = true;
    await animateTo((right ? 1.5 : -1.5) * width);
    if (mounted) then();
    leaving = false;
  }

  Future<void> animateTo(double target) {
    animation = Tween(begin: dx, end: target).animate(
        CurvedAnimation(parent: controller, curve: Curves.easeOutCubic));
    return controller.forward(from: 0);
  }

  Future<void> release(double width, double velocity) async {
    final right = dx > width * .3 || velocity > 800;
    final left = dx < -width * .3 || velocity < -800;
    if (!right && !left) return animateTo(0);
    await animateTo((right ? 1.5 : -1.5) * width);
    if (!mounted) return;
    if (right) {
      if (!widget.onLike()) await animateTo(0);
    } else {
      widget.onPass();
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        width = c.maxWidth;
        final progress = (dx / (c.maxWidth * .3)).clamp(-1.0, 1.0);
        final rise = CurvedAnimation(parent: enter, curve: Curves.easeOutBack);
        return GestureDetector(
            onHorizontalDragStart: (_) {
              if (!leaving) controller.stop();
            },
            onHorizontalDragUpdate: (d) {
              if (!leaving) setState(() => dx += d.delta.dx);
            },
            onHorizontalDragEnd: (d) {
              if (!leaving) release(c.maxWidth, d.velocity.pixelsPerSecond.dx);
            },
            // The next card rises gently from behind the one that left.
            child: FadeTransition(
                opacity: enter,
                child: ScaleTransition(
                    scale: Tween(begin: .92, end: 1.0).animate(rise),
                    child: Transform.translate(
                        offset: Offset(dx, 0),
                        // A slight 3D turn, like lifting a magazine page.
                        child: Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..setEntry(3, 2, .0012)
                              ..rotateY(-progress * .28)
                              ..rotateZ(progress * .04),
                            child: Stack(children: [
                              widget.child,
                              if (progress > 0)
                                _SwipeStamp(
                                    label: 'LIKE',
                                    color: EverlaneColors.like,
                                    opacity: progress,
                                    alignment: Alignment.topLeft),
                              if (progress < 0)
                                _SwipeStamp(
                                    label: 'PASS',
                                    color: EverlaneColors.pass,
                                    opacity: -progress,
                                    alignment: Alignment.topRight),
                            ]))))));
      });
}

class _SwipeStamp extends StatelessWidget {
  const _SwipeStamp(
      {required this.label,
      required this.color,
      required this.opacity,
      required this.alignment});
  final String label;
  final Color color;
  final double opacity;
  final Alignment alignment;
  @override
  Widget build(BuildContext context) => Positioned.fill(
      child: IgnorePointer(
          child: Padding(
              padding: const EdgeInsets.all(30),
              child: Align(
                  alignment: alignment,
                  child: Opacity(
                      opacity: opacity,
                      child: Transform.rotate(
                          angle: alignment == Alignment.topLeft ? -.25 : .25,
                          child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                  color: EverlaneColors.card
                                      .withValues(alpha: .85),
                                  border: Border.all(color: color, width: 3),
                                  borderRadius: BorderRadius.circular(10)),
                              child: Text(label,
                                  style: TextStyle(
                                      color: color,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 2)))))))));
}

class _PersonCard extends StatelessWidget {
  const _PersonCard(
      {required this.person,
      required this.onOpen,
      required this.onMore,
      required this.onBoost,
      required this.onPass,
      required this.onLike,
      required this.onSpark,
      required this.onUndo,
      required this.onPrompt,
      this.showUndo = true});
  final Person person;
  final VoidCallback onOpen, onMore, onPass, onLike;

  /// Null hides the button (switched off in the admin panel).
  final VoidCallback? onBoost, onSpark;

  /// False hides Undo altogether (Rewind switched off).
  final bool showUndo;

  /// Null when there is no pass to undo.
  final VoidCallback? onUndo;

  /// Opens a message box about a photo detail ('photo', 'soundtrack').
  final ValueChanged<String> onPrompt;

  static const _goldGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFFD25A), Color(0xFFF59E0B)]);
  static const _pinkGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF9A8D4), Color(0xFFEC4899), Color(0xFFC026D3)]);

  Widget _chip(String text) => _GlassPill(
      child: Text(text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
              color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)));

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        // Shrinks the overlay on short screens so the photo stays visible.
        final big = c.maxHeight > 560 ? 72.0 : 62.0;
        final small = c.maxHeight > 560 ? 50.0 : 44.0;
        return DecoratedBox(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                      color: EverlaneColors.deep.withValues(alpha: .28),
                      blurRadius: 30,
                      offset: const Offset(0, 14))
                ]),
            child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: Stack(fit: StackFit.expand, children: [
                  GestureDetector(
                      onTap: onOpen,
                      child: Hero(
                          tag: 'portrait-${person.id}',
                          child: Portrait(person, radius: 0))),
                  const IgnorePointer(
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: [
                        0,
                        .22,
                        .45,
                        .75,
                        1
                      ],
                                  colors: [
                        Color(0x73000000),
                        Color(0x00000000),
                        Color(0x14000000),
                        Color(0xB30B0812),
                        Color(0xFA0B0812),
                      ])))),
                  Positioned(
                      top: 14,
                      left: 14,
                      right: 10,
                      child: Row(children: [
                        // Activity now shows at the bottom (PresenceBadge).
                        const Spacer(),
                        if (onBoost != null) ...[
                          Material(
                              color: Colors.black.withValues(alpha: .35),
                              shape: const CircleBorder(),
                              child: IconButton(
                                  tooltip: 'Boost your profile',
                                  onPressed: onBoost,
                                  icon: const Icon(Icons.bolt_rounded,
                                      color: EverlaneColors.lavender,
                                      size: 22))),
                          const SizedBox(width: 8),
                        ],
                        Material(
                            color: Colors.black.withValues(alpha: .35),
                            shape: const CircleBorder(),
                            child: IconButton(
                                tooltip: 'Profile options',
                                onPressed: onMore,
                                icon: const Icon(Icons.more_horiz,
                                    color: Colors.white, size: 22))),
                      ])),
                  // Name and details, bottom left above the like bar.
                  Positioned(
                      left: 18,
                      right: small + 28,
                      bottom: big + 30,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(children: [
                              // Long names shrink to fit, so the age always shows.
                              Flexible(
                                  child: GestureDetector(
                                      onTap: onOpen,
                                      child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text.rich(
                                              EverlaneFonts.nameAge(
                                                  person.name, person.age,
                                                  size: 38),
                                              maxLines: 1,
                                              softWrap: false)))),
                              if (person.verified) ...[
                                const SizedBox(width: 8),
                                const Tooltip(
                                    message: 'Selfie verified',
                                    child: Icon(Icons.verified_rounded,
                                        size: 24, color: Color(0xFF60A5FA))),
                              ],
                            ]),
                            const SizedBox(height: 4),
                            Row(children: [
                              const Icon(Icons.location_on_rounded,
                                  size: 18, color: Color(0xFFF43F5E)),
                              const SizedBox(width: 6),
                              Flexible(
                                  child: Text(person.city,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 16,
                                          color: Colors.white
                                              .withValues(alpha: .92)))),
                            ]),
                            const SizedBox(height: 10),
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              _chip(person.distanceLabel),
                              if (person.heightCm != null)
                                _chip('${person.heightCm} cm'),
                              if (person.job.isNotEmpty) _chip(person.job),
                              _chip(person.lookingFor.first.short),
                            ]),
                          ])),
                  // Spark, undo and ask-about-photo down the right edge.
                  Positioned(
                      right: 14,
                      bottom: big + 30,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        if (onSpark != null) ...[
                          _RoundAction(
                              icon: Icons.star_rounded,
                              label: 'Send ${person.name} a Spark',
                              color: const Color(0xFF2A1A05),
                              size: small + 4,
                              gradient: _goldGradient,
                              glow: const Color(0x80F59E0B),
                              onTap: onSpark),
                          const SizedBox(height: 12),
                        ],
                        if (showUndo) ...[
                          _RoundAction(
                              icon: Icons.undo_rounded,
                              label: 'Undo last pass',
                              color: Colors.white,
                              size: small,
                              onTap: onUndo),
                          const SizedBox(height: 12),
                        ],
                        _RoundAction(
                            icon: Icons.chat_bubble_rounded,
                            label: 'Ask about this photo',
                            color: Colors.white,
                            size: small,
                            fill: Colors.black,
                            onTap: () => onPrompt('photo')),
                      ])),
                  // The like bar: pass, hint, like.
                  Positioned(
                      left: 16,
                      right: 16,
                      bottom: 18,
                      child: Row(children: [
                        _RoundAction(
                            icon: Icons.heart_broken_rounded,
                            label: 'Pass on ${person.name}',
                            color: const Color(0xFF111111),
                            size: big,
                            fill: Colors.white,
                            onTap: onPass),
                        // Activity badge; read-only, so swipes and taps
                        // still reach the card.
                        Expanded(
                            child: IgnorePointer(
                                child: Center(
                                    child: person.presence == null
                                        ? const SizedBox.shrink()
                                        : PresenceBadge(person.presence!)))),
                        _RoundAction(
                            icon: Icons.favorite_rounded,
                            label: 'Like ${person.name}’s photo',
                            color: Colors.white,
                            size: big,
                            gradient: _pinkGradient,
                            glow: const Color(0x99EC4899),
                            onTap: onLike),
                      ])),
                ])));
      });
}

/// A translucent dark pill laid over a photo.
class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: .38),
          border: Border.all(color: Colors.white.withValues(alpha: .18)),
          borderRadius: BorderRadius.circular(30)),
      child: child);
}

class PersonDetailsScreen extends StatelessWidget {
  const PersonDetailsScreen(
      {super.key,
      required this.person,
      required this.store,
      this.fromChat = false});
  final Person person;
  final PreviewStore store;

  /// Opened from a conversation: you've already matched, so there's nothing
  /// to like.
  final bool fromChat;
  @override
  Widget build(BuildContext context) => Scaffold(
        // Opaque, so nothing scrolls up under it.
        appBar: AppBar(
            backgroundColor: EverlaneColors.paper,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            title: Text(fromChat ? person.name : 'Discover',
                style: const TextStyle(fontSize: 17)),
            actions: [
              IconButton(
                  tooltip: 'Profile options',
                  onPressed: () => showSafety(context, store, person),
                  icon: const Icon(Icons.more_horiz)),
              const SizedBox(width: 12)
            ]),
        // Pass or like from anywhere on the page, without scrolling back up.
        bottomNavigationBar:
            fromChat ? null : _DetailActions(store: store, person: person),
        body: LayoutBuilder(builder: (context, c) {
          final photo = ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Hero(
                  tag: 'portrait-${person.id}',
                  child: _Parallax(child: Portrait(person, radius: 0))));
          final details = personDetails(context, store, person,
              fromChat: fromChat,
              onLiked: fromChat ? null : () => Navigator.of(context).pop());
          if (c.maxWidth >= Breakpoints.twoPane) {
            // Computers: the photo fills the left half, details scroll on
            // the right.
            final pad = centredPadding(
                c.maxWidth, 1160, const EdgeInsets.fromLTRB(32, 12, 32, 30));
            return Padding(
                padding: EdgeInsets.only(left: pad.left, right: pad.right),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                          child: Padding(
                              padding:
                                  const EdgeInsets.only(top: 12, bottom: 30),
                              child: Align(
                                  alignment: Alignment.topCenter,
                                  child: AspectRatio(
                                      aspectRatio: .78, child: photo)))),
                      const SizedBox(width: 40),
                      Expanded(
                          child: ListView(
                              padding:
                                  const EdgeInsets.only(top: 12, bottom: 30),
                              children: [
                            ...details,
                          ])),
                    ]));
          }
          return ListView(
              padding: centredPadding(
                  c.maxWidth, 480, const EdgeInsets.fromLTRB(24, 12, 24, 30)),
              children: [
                AspectRatio(aspectRatio: 1.05, child: photo),
                const SizedBox(height: 22),
                ...details,
              ]);
        }),
      );
}

/// Everything on a profile below the photo: name, tags, voice, chemistry,
/// about, interests and the prompt. Shared by the details page and the
/// desktop Discover panel.
List<Widget> personDetails(
        BuildContext context, PreviewStore store, Person person,
        {bool fromChat = false, VoidCallback? onLiked}) =>
    [
      Row(children: [
        Expanded(
            child: Text('${person.name}, ${person.age}',
                style: Theme.of(context).textTheme.titleLarge)),
        if (!fromChat)
          RoundButton(
              icon: Icons.favorite_border_rounded,
              label: 'Like ${person.name}’s photo',
              onTap: () => showLikeComposer(context, store, person, 'photo',
                  onLiked: onLiked))
      ]),
      Text('${person.city} · ${person.distanceLabel}',
          style: TextStyle(fontSize: 16, color: EverlaneColors.muted)),
      const SizedBox(height: 16),
      Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final c in person.lookingFor) Tag(c.icon, c.title)]),
      if (person.hasVoice) ...[
        const SizedBox(height: 22),
        VoicePrompt.of(person),
      ],
      if (store.settings.quiz) ...[
        const SizedBox(height: 22),
        ListenableBuilder(
            listenable: store,
            builder: (context, _) =>
                ChemistryCard(store: store, person: person)),
      ],
      const SizedBox(height: 30),
      const DetailHeading(
          icon: Icons.person_outline_rounded,
          title: 'About',
          color: EverlaneColors.star),
      const SizedBox(height: 12),
      Text(
          person.bio.isNotEmpty
              ? person.bio
              : '${person.job}. Looking for a lasting connection and someone to share the everyday adventures with.',
          style: TextStyle(color: EverlaneColors.muted, height: 1.7)),
      if (lifestyleTags(person).isNotEmpty) ...[
        const SizedBox(height: 14),
        Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final t in lifestyleTags(person)) _EmojiTag(t)]),
      ],
      const SizedBox(height: 28),
      const DetailHeading(
          icon: Icons.favorite_rounded,
          title: 'Interests',
          color: EverlaneColors.like),
      const SizedBox(height: 16),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (final tag in person.interests)
          Tag(Icons.auto_awesome_outlined, tag),
      ]),
      const SizedBox(height: 28),
      Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
              color: EverlaneColors.blush,
              borderRadius: BorderRadius.circular(20)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('My ideal Sunday',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Text(person.answer,
                style: const TextStyle(fontSize: 20, height: 1.5)),
            if (!fromChat)
              Align(
                  alignment: Alignment.centerRight,
                  child: RoundButton(
                      icon: Icons.favorite_border,
                      label: 'Like this prompt',
                      onTap: () => showLikeComposer(
                          context, store, person, 'My ideal Sunday',
                          onLiked: onLiked))),
          ])),
    ];

/// A person's lifestyle answers as short tags, e.g. "🍷 Socially".
List<String> lifestyleTags(Person p) => [
      if (Lifestyle.label(Lifestyle.drinking, p.drinking) case final l
          when l.isNotEmpty)
        '🍷 $l',
      if (Lifestyle.label(Lifestyle.smoking, p.smoking) case final l
          when l.isNotEmpty)
        '${p.smoking == 'non_smoker' ? '🚭' : '🚬'} $l',
      if (Lifestyle.label(Lifestyle.education, p.education) case final l
          when l.isNotEmpty)
        '🎓 $l',
      if (Lifestyle.label(Lifestyle.familyPlans, p.familyPlans) case final l
          when l.isNotEmpty)
        '👶 $l',
    ];

/// Like [Tag], with an emoji in the text instead of an icon.
class _EmojiTag extends StatelessWidget {
  const _EmojiTag(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: EverlaneColors.card.withValues(alpha: .7),
            border: Border.all(color: EverlaneColors.line),
            borderRadius: BorderRadius.circular(30)),
        child: Text(text, style: const TextStyle(fontSize: 12)),
      );
}

class DetailHeading extends StatelessWidget {
  const DetailHeading(
      {super.key,
      required this.icon,
      required this.title,
      required this.color});
  final IconData icon;
  final String title;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, color: Colors.white, size: 17)),
        const SizedBox(width: 9),
        Text(title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ]);
}

/// Likes a photo, prompt or soundtrack straight away. A like doesn't open a
/// message box; writing to someone first is what a Spark is for.
Future<void> showLikeComposer(BuildContext context, PreviewStore store,
    Person person, String target,
    {VoidCallback? onLiked}) async {
  if (store.outOfLikes) {
    showOutOfLikes(context, store);
    return;
  }
  store.like(person, target: target);
  onLiked?.call();
  showNotice(
      context,
      person.remote
          ? 'Like sent to ${person.name}.'
          : 'Like sent to ${person.name} in this preview.');
}

/// Asks about a photo: opens a message box and sends just the message, not
/// a like. Nothing is sent until you tap Send.
void showCommentComposer(
    BuildContext context, PreviewStore store, Person person, String target) {
  final comment = TextEditingController();
  showEverlaneSheet(
      context,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Message ${person.name}',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 10),
        Text(
            'Ask about their photo. If they reply, you’ll match and can keep chatting.',
            style: TextStyle(color: EverlaneColors.muted, height: 1.6)),
        const SizedBox(height: 16),
        TextField(
            controller: comment,
            autofocus: true,
            maxLength: 150,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Write a message')),
        const SizedBox(height: 12),
        Builder(
            builder: (sheet) => ValueListenableBuilder<TextEditingValue>(
                valueListenable: comment,
                builder: (_, value, __) => FilledButton(
                    onPressed: value.text.trim().isEmpty
                        ? null
                        : () {
                            HapticFeedback.mediumImpact();
                            store.message(person, value.text);
                            Navigator.pop(sheet);
                            showNotice(
                                context, 'Message sent to ${person.name}.');
                          },
                    child: const Text('Send')))),
        const SizedBox(height: 8),
      ]));
}

Future<void> showFilters(BuildContext context, PreviewStore store) =>
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: EverlaneColors.paper,
        builder: (sheet) => FractionallySizedBox(
            heightFactor: .94,
            child: _FiltersSheet(store: store, screen: context)));

/// The Discover filters: edits a copy of [PreviewStore.filters] and only
/// saves it on "Show my people".
class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({required this.store, required this.screen});
  final PreviewStore store;

  /// The screen underneath, which outlives the sheet (upgrades open there).
  final BuildContext screen;
  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  PreviewStore get store => widget.store;
  late DiscoverFilters f = store.filters;
  late String showMe = store.interestedIn;

  void edit(DiscoverFilters next) => setState(() => f = next);

  void upgrade(String title, String detail) {
    Navigator.pop(context);
    if (widget.screen.mounted) {
      showUpgrade(widget.screen, store, title: title, detail: detail);
    }
  }

  void verifiedUpgrade() => upgrade('See only the real deal.',
      'Filter to selfie-verified profiles with Plus, Gold or Platinum.');
  void intentionsUpgrade() => upgrade('Meet people who want what you want.',
      'Filter by relationship intentions with Plus, Gold or Platinum.');

  /// What would be saved: locked choices never apply.
  DiscoverFilters get pending => f.copyWith(
      verifiedOnly: store.canFilterVerified && f.verifiedOnly,
      intents: store.canFilterIntentions ? f.intents : const {});

  void apply() {
    final old = store.filters;
    final next = pending;
    final showMeChanged = showMe != store.interestedIn;
    final refetch = showMeChanged ||
        next.strictDistance != old.strictDistance ||
        (next.strictDistance && next.distance.round() != old.distance.round());
    store.setFilters(next);
    if (showMeChanged) {
      store.interestedIn = showMe;
      // The server filters by who you want to meet, so save it first.
      store.saveProfile().then((_) => store.refreshMembers());
    } else if (refetch) {
      store.refreshMembers();
    }
    Navigator.pop(context);
  }

  Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 8), child: Eyebrow(text));

  Widget valueRow(String label, String value) => Row(children: [
        Expanded(child: Text(label)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ]);

  Widget toggle(String title, bool value, ValueChanged<bool>? onChanged) =>
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(title, style: const TextStyle(fontSize: 14)),
          value: value,
          onChanged: onChanged);

  Widget chips<T>(Iterable<(T, String)> options, Set<T> selected,
          ValueChanged<Set<T>>? onChanged) =>
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (value, label) in options)
          FilterChip(
              label: Text(label),
              selected: selected.contains(value),
              onSelected: onChanged == null
                  ? null
                  : (on) => onChanged(on
                      ? {...selected, value}
                      : ({...selected}..remove(value)))),
      ]);

  Widget group(String title, List<(String, String)> options, Set<String> chosen,
          ValueChanged<Set<String>> onChanged) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 16),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        chips(options, chosen, onChanged),
      ]);

  @override
  Widget build(BuildContext context) {
    final count = store.discoverWith(pending).length;
    final more = f.moreCount;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 12, 4),
          child: Row(children: [
            Expanded(
                child: Text('Filters',
                    style: Theme.of(context).textTheme.headlineMedium)),
            TextButton(
                onPressed: () => edit(const DiscoverFilters()),
                style:
                    TextButton.styleFrom(foregroundColor: EverlaneColors.muted),
                child: const Text('Reset')),
          ])),
      Expanded(
          child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              children: [
            Text('Widen your circle. Or make it a little closer.',
                style: TextStyle(color: EverlaneColors.muted)),
            heading('Show me'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final option in const ['Women', 'Men', 'Everyone'])
                ChoiceChip(
                    label: Text(option),
                    selected: showMe == option,
                    showCheckmark: false,
                    selectedColor: EverlaneColors.deep,
                    backgroundColor: EverlaneColors.card,
                    side: BorderSide(
                        color: showMe == option
                            ? EverlaneColors.deep
                            : EverlaneColors.line),
                    labelStyle: TextStyle(
                        color: showMe == option
                            ? Colors.white
                            : EverlaneColors.plum),
                    onSelected: (_) => setState(() => showMe = option)),
            ]),
            heading('Age and distance'),
            valueRow(
                'Age range', '${f.ages.start.round()}–${f.ages.end.round()}'),
            RangeSlider(
                values: f.ages,
                min: 18,
                max: 60,
                divisions: 42,
                labels: RangeLabels(
                    '${f.ages.start.round()}', '${f.ages.end.round()}'),
                onChanged: (v) => edit(f.copyWith(ages: v))),
            toggle('Only show people in this range', f.strictAges,
                (v) => edit(f.copyWith(strictAges: v))),
            const SizedBox(height: 10),
            valueRow('Maximum distance', '${f.distance.round()} km'),
            Slider(
                value: f.distance,
                min: 1,
                max: 100,
                divisions: 99,
                label: '${f.distance.round()} km',
                onChanged: (v) => edit(f.copyWith(distance: v))),
            toggle('Only show people within this distance', f.strictDistance,
                (v) => edit(f.copyWith(strictDistance: v))),
            Text(
                'From where you are now (or your city when location is off). We never show exact locations.',
                style: TextStyle(fontSize: 12, color: EverlaneColors.muted)),
            heading('Activity'),
            toggle('Online now', f.onlineNow,
                (v) => edit(f.copyWith(onlineNow: v))),
            toggle('Active in the last 24 hours', f.activeToday,
                (v) => edit(f.copyWith(activeToday: v))),
            toggle('New members (joined this week)', f.newMembers,
                (v) => edit(f.copyWith(newMembers: v))),
            // Locked controls stay greyed out but open the upgrade.
            Row(children: [
              Expanded(
                  child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: store.canFilterVerified ? null : verifiedUpgrade,
                      child: toggle(
                          'Selfie-verified only',
                          store.canFilterVerified && f.verifiedOnly,
                          store.canFilterVerified
                              ? (v) => edit(f.copyWith(verifiedOnly: v))
                              : null))),
              if (!store.canFilterVerified)
                TextButton.icon(
                    onPressed: verifiedUpgrade,
                    icon: const Icon(Icons.lock_outline_rounded, size: 16),
                    label: const Text('Plus')),
            ]),
            Padding(
                padding: const EdgeInsets.only(top: 26, bottom: 8),
                child: Row(children: [
                  const Expanded(child: Eyebrow('Relationship intentions')),
                  if (!store.canFilterIntentions)
                    TextButton.icon(
                        onPressed: intentionsUpgrade,
                        icon: const Icon(Icons.lock_outline_rounded, size: 16),
                        label: const Text('Plus')),
                ])),
            GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: store.canFilterIntentions ? null : intentionsUpgrade,
                child: chips<LookingFor>(
                    [for (final c in LookingFor.values) (c, c.short)],
                    store.canFilterIntentions ? f.intents : const {},
                    store.canFilterIntentions
                        ? (v) => edit(f.copyWith(intents: v))
                        : null)),
            const SizedBox(height: 18),
            Theme(
                // No divider lines around the expander.
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: EdgeInsets.zero,
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    expandedAlignment: Alignment.centerLeft,
                    title: Row(children: [
                      const Flexible(
                          child: Text('More preferences',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w700))),
                      if (more > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                                color: EverlaneColors.deep,
                                borderRadius: BorderRadius.circular(20)),
                            child: Text('$more',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700))),
                      ],
                    ]),
                    subtitle: Text(
                        'Languages, height, lifestyle and profile quality',
                        style: TextStyle(
                            fontSize: 12, color: EverlaneColors.muted)),
                    children: [
                      const SizedBox(height: 4),
                      const Text('Languages',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      chips([
                        for (final l in PreviewStore.languageOptions) (l, l)
                      ], f.languages, (v) => edit(f.copyWith(languages: v))),
                      const SizedBox(height: 16),
                      valueRow(
                          'Height',
                          f.anyHeightChosen
                              ? 'Any height'
                              : '${f.heights.start.round()}–${f.heights.end.round()} cm'),
                      RangeSlider(
                          values: f.heights,
                          min: DiscoverFilters.minHeight,
                          max: DiscoverFilters.maxHeight,
                          divisions: 70,
                          labels: RangeLabels('${f.heights.start.round()} cm',
                              '${f.heights.end.round()} cm'),
                          onChanged: (v) => edit(f.copyWith(heights: v))),
                      group('Drinking', Lifestyle.drinking, f.drinking,
                          (v) => edit(f.copyWith(drinking: v))),
                      group('Smoking', Lifestyle.smoking, f.smoking,
                          (v) => edit(f.copyWith(smoking: v))),
                      group('Education', Lifestyle.education, f.education,
                          (v) => edit(f.copyWith(education: v))),
                      group(
                          'Family plans',
                          Lifestyle.familyPlans,
                          f.familyPlans,
                          (v) => edit(f.copyWith(familyPlans: v))),
                      const SizedBox(height: 16),
                      const Text('Profile quality',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      toggle('Has a bio or prompt', f.hasBioOrPrompt,
                          (v) => edit(f.copyWith(hasBioOrPrompt: v))),
                      toggle('Has a voice note', f.hasVoice,
                          (v) => edit(f.copyWith(hasVoice: v))),
                      toggle('3+ photos', f.threePhotos,
                          (v) => edit(f.copyWith(threePhotos: v))),
                    ])),
          ])),
      Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          decoration: BoxDecoration(
              color: EverlaneColors.paper,
              border: Border(top: BorderSide(color: EverlaneColors.line))),
          child:
              GradientButton(label: 'Show my people ($count)', onTap: apply)),
    ]);
  }
}

class ExploreScreen extends StatelessWidget {
  const ExploreScreen({super.key, required this.store});
  final PreviewStore store;
  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(24), children: [
        const Eyebrow('Find your kind of plan'),
        const SizedBox(height: 10),
        Text('Explore', style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 10),
        Text('Meet people who are looking for the same thing you are.',
            style: TextStyle(color: EverlaneColors.muted)),
        const SizedBox(height: 24),
        if (store.settings.hangouts) ...[
          HangoutsBanner(store: store),
          const SizedBox(height: 12),
        ],
        if (store.settings.introductions) ...[
          IntroductionBanner(store: store),
          const SizedBox(height: 12),
        ],
        _NearbyBanner(store: store),
        if (store.settings.crossedPaths) ...[
          const SizedBox(height: 12),
          _CrossedPathsBanner(store: store),
        ],
        const SizedBox(height: 24),
        GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                mainAxisExtent: 196),
            children: [
              for (final c in LookingFor.values)
                _CategoryTile(
                    category: c,
                    count: store.exploring(c).length,
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) => ExploreCategoryScreen(
                                store: store, category: c))))
            ]),
      ]);
}

/// A wide Explore card that opens a screen.
class _ExploreLink extends StatelessWidget {
  const _ExploreLink(
      {required this.icon,
      required this.color,
      required this.title,
      required this.subtitle,
      required this.onTap});
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
      color: EverlaneColors.card,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: EverlaneColors.line)),
              child: Row(children: [
                Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                        color: color, borderRadius: BorderRadius.circular(16)),
                    child: Icon(icon, color: Colors.white, size: 26)),
                const SizedBox(width: 16),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(subtitle,
                          style: TextStyle(
                              fontSize: 13, color: EverlaneColors.muted)),
                    ])),
                Icon(Icons.chevron_right_rounded, color: EverlaneColors.muted),
              ]))));
}

class _NearbyBanner extends StatelessWidget {
  const _NearbyBanner({required this.store});
  final PreviewStore store;
  @override
  Widget build(BuildContext context) {
    final count = store.nearby.length;
    return _ExploreLink(
        icon: Icons.near_me_rounded,
        color: EverlaneColors.boost,
        title: 'Nearby profiles',
        subtitle: count == 0
            ? 'No one close by right now'
            : count == 1
                ? '1 person close to you'
                : '$count people close to you',
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => NearbyScreen(store: store))));
  }
}

class _CrossedPathsBanner extends StatelessWidget {
  const _CrossedPathsBanner({required this.store});
  final PreviewStore store;
  @override
  Widget build(BuildContext context) {
    final count = store.crossings.length;
    return _ExploreLink(
        icon: Icons.map_rounded,
        color: EverlaneColors.like,
        title: 'Crossed paths',
        subtitle: count == 0
            ? 'See who you’ve crossed paths with'
            : count == 1
                ? '1 person you’ve crossed paths with'
                : '$count people you’ve crossed paths with',
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => CrossedPathsScreen(store: store))));
  }
}

/// People within a few km. Distances stay rounded ("Nearby"), never exact.
class NearbyScreen extends StatelessWidget {
  const NearbyScreen({super.key, required this.store});
  final PreviewStore store;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final people = store.nearby;
        return Scaffold(
            appBar: AppBar(
                title: const Text('Nearby', style: TextStyle(fontSize: 17))),
            body: people.isEmpty
                ? const EmptyState(
                    icon: Icons.near_me_outlined,
                    title: 'No one close by yet.',
                    detail:
                        'Check back later, or widen your distance in preferences.')
                : ListView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    children: [
                        Text(
                            'People close to you. We never show exact distance or location.',
                            style: TextStyle(color: EverlaneColors.muted)),
                        const SizedBox(height: 20),
                        for (final p in people)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: _ExplorePerson(
                                  person: p,
                                  onTap: () => Navigator.push(
                                      context,
                                      editorialRoute<void>((_) =>
                                          PersonDetailsScreen(
                                              person: p, store: store))))),
                      ]));
      });
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile(
      {required this.category, required this.count, required this.onTap});
  final LookingFor category;
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
      color: EverlaneColors.card,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: EverlaneColors.line)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                            color: category.color,
                            borderRadius: BorderRadius.circular(14)),
                        child:
                            Icon(category.icon, color: Colors.white, size: 23)),
                    const Spacer(),
                    Text(category.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15,
                            height: 1.25,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(category.blurb,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11, color: EverlaneColors.muted)),
                    const SizedBox(height: 8),
                    Text(count == 1 ? '1 person' : '$count people',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: category.color)),
                  ]))));
}

class ExploreCategoryScreen extends StatelessWidget {
  const ExploreCategoryScreen(
      {super.key, required this.store, required this.category});
  final PreviewStore store;
  final LookingFor category;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final people = store.exploring(category);
        return Scaffold(
            appBar: AppBar(
                title:
                    Text(category.title, style: const TextStyle(fontSize: 17))),
            body: people.isEmpty
                ? EmptyState(
                    icon: category.icon,
                    title: 'No one here yet.',
                    detail: 'Check back soon, or explore another kind of plan.')
                : ListView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    children: [
                        Text(category.blurb,
                            style: TextStyle(color: EverlaneColors.muted)),
                        const SizedBox(height: 20),
                        for (final p in people)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: _ExplorePerson(
                                  person: p,
                                  onTap: () => Navigator.push(
                                      context,
                                      editorialRoute<void>((_) =>
                                          PersonDetailsScreen(
                                              person: p, store: store))))),
                      ]));
      });
}

class _ExplorePerson extends StatelessWidget {
  const _ExplorePerson({required this.person, required this.onTap});
  final Person person;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
      color: EverlaneColors.card,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Portrait(person, height: 96, width: 84, radius: 16),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('${person.name}, ${person.age}',
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text('${person.job} · ${person.distanceLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: EverlaneColors.muted)),
                      const SizedBox(height: 10),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final c in person.lookingFor) Tag(c.icon, c.short)
                      ]),
                    ])),
              ]))));
}

class LikesScreen extends StatelessWidget {
  const LikesScreen({super.key, required this.store});
  final PreviewStore store;
  @override
  Widget build(BuildContext context) => !store.settings.likesYou
      ? const EmptyState(
          icon: Icons.favorite_border,
          title: 'Not available right now.',
          detail: 'Likes you is taking a short break. Check back soon.')
      : LayoutBuilder(builder: (context, c) {
          // One card per row on phones; a grid of cards on bigger screens.
          final pad = centredPadding(c.maxWidth, 1200,
              EdgeInsets.all(c.maxWidth >= Breakpoints.tablet ? 32 : 24));
          final inner = c.maxWidth - pad.horizontal;
          const gap = 22.0;
          final cols = c.maxWidth >= Breakpoints.tablet
              ? (inner / 340).floor().clamp(1, 4)
              : 1;
          final cardWidth = (inner - gap * (cols - 1)) / cols;
          return ListView(padding: pad, children: [
            const Eyebrow('The feeling could be mutual'),
            const SizedBox(height: 10),
            Text('Likes you', style: Theme.of(context).textTheme.headlineLarge),
            const SizedBox(height: 10),
            Text('A little interest. A lovely place to start.',
                style: TextStyle(color: EverlaneColors.muted)),
            const SizedBox(height: 28),
            if (store.incoming.isNotEmpty && !store.canSeeLikes)
              Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: _HiddenLikes(store: store)))
            else if (store.incoming.isEmpty)
              const EmptyState(
                  icon: Icons.favorite_border,
                  title: 'Room for something good.',
                  detail:
                      'You’re all caught up. New likes will find their way here.'),
            if (store.canSeeLikes)
              Wrap(spacing: gap, children: [
                for (final p in store.incoming)
                  SizedBox(
                      width: cardWidth,
                      child: Padding(
                          padding: const EdgeInsets.only(bottom: 22),
                          child: Container(
                              decoration: BoxDecoration(
                                  color: EverlaneColors.card,
                                  borderRadius: BorderRadius.circular(22),
                                  border:
                                      Border.all(color: EverlaneColors.line)),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Portrait(p,
                                        height: 240, width: double.infinity),
                                    Padding(
                                        padding: const EdgeInsets.all(20),
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(children: [
                                                Text('${p.name}, ${p.age}',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleLarge),
                                                if (p.verified) ...[
                                                  const SizedBox(width: 7),
                                                  const Icon(Icons.verified,
                                                      size: 17,
                                                      color:
                                                          EverlaneColors.boost),
                                                ],
                                              ]),
                                              const SizedBox(height: 5),
                                              Text(
                                                  _likedWhat(
                                                      store.likeNotes[p.id]),
                                                  style: TextStyle(
                                                      fontSize: 12,
                                                      color: EverlaneColors
                                                          .muted)),
                                              if (_likeQuote(store, p)
                                                  case final quote?) ...[
                                                const SizedBox(height: 16),
                                                Text('“$quote”',
                                                    style: const TextStyle(
                                                        fontSize: 20,
                                                        height: 1.45)),
                                              ],
                                              const SizedBox(height: 20),
                                              Row(children: [
                                                RoundButton(
                                                    icon: Icons.close,
                                                    label:
                                                        'Remove ${p.name}’s like',
                                                    onTap: () =>
                                                        store.removeLike(p)),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                    child: FilledButton(
                                                        onPressed: () async {
                                                          final chat =
                                                              store.match(p);
                                                          final openChat = await Navigator.push<
                                                                  bool>(
                                                              context,
                                                              PageRouteBuilder<
                                                                      bool>(
                                                                  transitionDuration:
                                                                      const Duration(
                                                                          milliseconds:
                                                                              420),
                                                                  pageBuilder: (_,
                                                                          __,
                                                                          ___) =>
                                                                      MatchCelebration(
                                                                          store:
                                                                              store,
                                                                          person:
                                                                              p),
                                                                  transitionsBuilder: (context,
                                                                          animation,
                                                                          _,
                                                                          child) =>
                                                                      FadeTransition(
                                                                          opacity:
                                                                              animation,
                                                                          child: child)));
                                                          if (openChat ==
                                                                  true &&
                                                              context.mounted) {
                                                            Navigator.push(
                                                                context,
                                                                MaterialPageRoute<
                                                                        void>(
                                                                    builder: (_) => ChatScreen(
                                                                        store:
                                                                            store,
                                                                        chat:
                                                                            chat)));
                                                          }
                                                        },
                                                        child: const Text(
                                                            'Like back & say hello')))
                                              ]),
                                            ])),
                                  ])))),
              ]),
            if (!store.live)
              const Center(child: Eyebrow('Demo likes · UI preview')),
          ]);
        });
}

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key, required this.store});
  final PreviewStore store;
  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  PreviewStore get store => widget.store;

  /// The conversation open beside the list on wide screens.
  Conversation? open;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final twoPane = c.maxWidth >= Breakpoints.twoPane;
        // A conversation that went away (unmatched, deleted) closes.
        if (open != null && !store.conversations.contains(open)) open = null;
        if (!twoPane) {
          return _list(context,
              centredPadding(c.maxWidth, 640, const EdgeInsets.all(24)),
              twoPane: false);
        }
        // Computers: conversations on the left, the open chat on the right.
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
              width: c.maxWidth >= 1200 ? 400 : 340,
              child: _list(context, const EdgeInsets.fromLTRB(24, 28, 16, 24),
                  twoPane: true)),
          VerticalDivider(width: 1, color: EverlaneColors.line),
          Expanded(
              child: open == null
                  ? const EmptyState(
                      icon: Icons.forum_outlined,
                      title: 'Pick a conversation.',
                      detail:
                          'Choose someone on the left to read and reply to your messages.')
                  : ChatScreen(
                      key: ObjectKey(open),
                      store: store,
                      chat: open!,
                      embedded: true)),
        ]);
      });

  Widget _list(BuildContext context, EdgeInsets padding,
          {required bool twoPane}) =>
      ListView(padding: padding, children: [
        Text('Messages', style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 28),
        Row(children: [
          Text('YOUR CONNECTIONS',
              style: TextStyle(
                  fontSize: 10, letterSpacing: 2, color: EverlaneColors.muted)),
          const SizedBox(width: 8),
          Text('${store.conversations.length}',
              style: const TextStyle(fontSize: 12, color: EverlaneColors.like))
        ]),
        const SizedBox(height: 16),
        if (store.conversations.isEmpty)
          const EmptyState(
              icon: Icons.chat_bubble_outline,
              title: 'Your next hello is out there.',
              detail:
                  'When a like becomes mutual, your conversation begins here.'),
        for (final chat in store.conversations)
          Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                contentPadding: EdgeInsets.symmetric(
                    vertical: 12, horizontal: twoPane ? 12 : 0),
                leading:
                    Portrait(chat.person, height: 62, width: 62, radius: 31),
                title: Row(children: [
                  Flexible(
                      child: Text(chat.person.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: chat.unread > 0
                                  ? FontWeight.w800
                                  : FontWeight.w600))),
                  if (chat.person.verified) ...[
                    const SizedBox(width: 5),
                    const Icon(Icons.verified,
                        size: 15, color: EverlaneColors.boost),
                  ],
                ]),
                subtitle: Text(
                    chat.messages.isEmpty
                        ? 'Start with a little hello'
                        : chat.messages.last.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            chat.unread > 0 ? FontWeight.w600 : FontWeight.w400,
                        color: chat.unread > 0
                            ? EverlaneColors.plum
                            : EverlaneColors.muted)),
                trailing: chat.unread > 0
                    ? UnreadBadge(chat.unread)
                    : Icon(Icons.chevron_right, color: EverlaneColors.muted),
                selected: twoPane && identical(open, chat),
                selectedTileColor:
                    EverlaneColors.lavender.withValues(alpha: .12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
                onTap: twoPane
                    ? () => setState(() => open = chat)
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) =>
                                ChatScreen(store: store, chat: chat))),
              )),
        const SizedBox(height: 30),
        Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: EverlaneColors.blush,
                borderRadius: BorderRadius.circular(18)),
            child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline, color: EverlaneColors.like),
                  SizedBox(width: 12),
                  Expanded(
                      child: Text(
                          'A good question goes a long way. Ask about something that made you curious.',
                          style: TextStyle(fontSize: 13, height: 1.6)))
                ])),
      ]);
}

class ChatScreen extends StatefulWidget {
  const ChatScreen(
      {super.key,
      required this.store,
      required this.chat,
      this.draft = '',
      this.embedded = false});
  final PreviewStore store;
  final Conversation chat;

  /// Shown in the Messages pane on wide screens rather than as its own page.
  final bool embedded;

  /// Prefilled, unsent text, e.g. when messaging a Hangout host.
  final String draft;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final controller = TextEditingController(text: widget.draft);
  final scroll = ScrollController();
  late int seen = widget.chat.messages.length;

  @override
  void initState() {
    super.initState();
    // Live replies from a real match arrive through the store.
    widget.store.addListener(changed);
    widget.store.markRead(widget.chat);
  }

  void changed() {
    if (!mounted || widget.chat.messages.length == seen) return;
    seen = widget.chat.messages.length;
    setState(() {});
    toBottom();
  }

  void toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) {
          scroll.animateTo(scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut);
        }
      });

  void send() {
    if (controller.text.trim().isEmpty) return;
    setState(() {
      widget.store.send(widget.chat, controller.text);
      controller.clear();
    });
    toBottom();
  }

  @override
  void dispose() {
    widget.store.removeListener(changed);
    widget.store.closeChat(widget.chat);
    controller.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            automaticallyImplyLeading: !widget.embedded,
            // Tapping the name or photo opens their profile.
            title: Semantics(
                button: true,
                label: 'View ${widget.chat.person.name}’s profile',
                child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => PersonDetailsScreen(
                                person: widget.chat.person,
                                store: widget.store,
                                fromChat: true))),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Portrait(widget.chat.person,
                              height: 38, width: 38, radius: 19),
                          const SizedBox(width: 12),
                          Flexible(
                              child: Text(widget.chat.person.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 18))),
                          const SizedBox(width: 6),
                          const Icon(Icons.verified,
                              size: 16, color: EverlaneColors.boost),
                          const SizedBox(width: 8),
                        ])))),
            actions: [
              IconButton(
                  tooltip: 'Conversation safety',
                  onPressed: () => showSafety(
                      context, widget.store, widget.chat.person,
                      chat: widget.chat),
                  icon: const Icon(Icons.shield_outlined))
            ]),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints:
                        BoxConstraints(maxWidth: isWide(context) ? 820 : 480),
                    child: Column(children: [
                      Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          color: EverlaneColors.blush,
                          child: Text(
                              widget.chat.person.remote
                                  ? 'You matched · Be kind, be yourself'
                                  : 'Demo conversation · Messages stay on this device',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 11, color: EverlaneColors.muted))),
                      Expanded(
                          child: ListView(
                              controller: scroll,
                              padding: const EdgeInsets.all(22),
                              children: [
                            const Padding(
                                padding: EdgeInsets.symmetric(vertical: 22),
                                child: Center(
                                    child: Eyebrow(
                                        'Every good story starts somewhere'))),
                            for (final (i, message)
                                in widget.chat.messages.indexed) ...[
                              if (i == 0 ||
                                  !_sameDay(widget.chat.messages[i - 1].sentAt,
                                      message.sentAt))
                                Padding(
                                    padding: const EdgeInsets.only(
                                        top: 6, bottom: 14),
                                    child: Center(
                                        child: Text(_dayLabel(message.sentAt),
                                            style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: EverlaneColors.muted)))),
                              Align(
                                  alignment: message.mine
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                      constraints: BoxConstraints(
                                          maxWidth:
                                              isWide(context) ? 460 : 300),
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.fromLTRB(
                                          18, 12, 14, 8),
                                      decoration: BoxDecoration(
                                          color: message.mine
                                              ? EverlaneColors.deep
                                              : EverlaneColors.card,
                                          borderRadius:
                                              BorderRadius.circular(18)),
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Align(
                                                alignment: Alignment.centerLeft,
                                                widthFactor: 1,
                                                child: Text(message.text,
                                                    style: TextStyle(
                                                        color: message.mine
                                                            ? Colors.white
                                                            : EverlaneColors
                                                                .plum,
                                                        height: 1.5))),
                                            const SizedBox(height: 2),
                                            Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(_clock(message.sentAt),
                                                      style: TextStyle(
                                                          fontSize: 10.5,
                                                          color: message.mine
                                                              ? Colors.white
                                                                  .withValues(
                                                                      alpha: .7)
                                                              : EverlaneColors
                                                                  .muted)),
                                                  if (message.mine) ...[
                                                    const SizedBox(width: 4),
                                                    _ReadTicks(
                                                        read: widget
                                                            .chat.messages
                                                            .skip(i + 1)
                                                            .any((m) =>
                                                                !m.mine)),
                                                  ],
                                                ]),
                                          ]))),
                            ],
                          ])),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                    child: TextField(
                                        controller: controller,
                                        minLines: 1,
                                        maxLines: 4,
                                        maxLength: 2000,
                                        decoration: const InputDecoration(
                                            hintText: 'A little hello…',
                                            counterText: ''),
                                        onSubmitted: (_) => send())),
                                const SizedBox(width: 10),
                                RoundButton(
                                    icon: Icons.arrow_upward_rounded,
                                    label: 'Send message',
                                    filled: true,
                                    onTap: send)
                              ])),
                    ])))),
      );
}

Future<void> confirmDeleteAccount(
    BuildContext context, PreviewStore store) async {
  // Deleting signs out, so remember which kind of account this was.
  final signedIn = store.signedIn;
  final confirmed = await showEverlaneSheet<bool>(
      context,
      Builder(
          builder: (context) =>
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Delete your account?',
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 12),
                Text(
                    signedIn
                        ? 'This permanently deletes your profile, photos, voice prompt, likes, matches and messages. It can’t be undone.\n\nIf you just need a break, you can take a pause instead and keep your chats.'
                        : 'You’re in the preview, so there’s no account on our servers. This clears the profile, photos and voice prompt you added on this device and takes you back to the start.',
                    style: TextStyle(color: EverlaneColors.muted, height: 1.5)),
                const SizedBox(height: 22),
                SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 52),
                            backgroundColor: EverlaneColors.like,
                            foregroundColor: Colors.white,
                            backgroundBuilder: (context, states, child) =>
                                child!),
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(
                            signedIn
                                ? 'Delete permanently'
                                : 'Clear preview profile',
                            style: TextStyle(fontWeight: FontWeight.w700)))),
                const SizedBox(height: 6),
                Center(
                    child: TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Keep my account'))),
                const SizedBox(height: 10),
              ])));
  if (confirmed != true || !context.mounted) return;
  try {
    await store.deleteAccount();
    if (context.mounted) {
      showNotice(
          context,
          signedIn
              ? 'Your account has been deleted.'
              : 'Your preview profile has been cleared.');
    }
  } catch (_) {
    if (context.mounted) {
      showNotice(context, 'Couldn’t delete your account. Try again.');
    }
  }
}

/// The member's own voice prompt with a way to record or re-record it, or
/// an invitation to add one.
class _MyVoicePrompt extends StatelessWidget {
  const _MyVoicePrompt({required this.store});
  final PreviewStore store;
  @override
  Widget build(BuildContext context) {
    final canRecord = store.settings.voicePrompts;
    if (!store.hasVoice) {
      if (!canRecord) return const SizedBox.shrink();
      return OutlinedButton.icon(
          onPressed: () => recordVoicePrompt(context, store),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          icon: const Icon(Icons.mic_none_rounded),
          label: const Text('Add a voice prompt'));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      VoicePrompt(
          // A new recording gets a fresh player.
          key: ValueKey(store.myVoice ?? store.myVoiceUrl),
          id: 'me',
          label: store.myVoiceLabel,
          seconds: store.myVoiceSeconds,
          bytes: store.myVoice,
          url: store.myVoiceUrl),
      if (canRecord)
        TextButton.icon(
            onPressed: () => recordVoicePrompt(context, store),
            icon: const Icon(Icons.mic_none_rounded, size: 18),
            label: const Text('Record again')),
    ]);
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "9:05 PM".
String _clock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
}

/// "Today", "Yesterday", "Mon, 26 Oct", or "26 Oct 2025" in another year.
String _dayLabel(DateTime t) {
  final now = DateTime.now();
  if (_sameDay(t, now)) return 'Today';
  if (_sameDay(t, now.subtract(const Duration(days: 1)))) return 'Yesterday';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final date = '${t.day} ${months[t.month - 1]}';
  return t.year == now.year
      ? '${days[t.weekday - 1]}, $date'
      : '$date ${t.year}';
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.store});
  final PreviewStore store;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool picking = false;

  Future<void> pick() async {
    if (!widget.store.canAddPhoto || picking) return;
    setState(() => picking = true);
    try {
      final bytes = await pickPhotoBytes();
      if (bytes != null) widget.store.addPhoto(bytes);
    } catch (_) {
      if (mounted) showNotice(context, 'Couldn’t open your photos. Try again.');
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  Widget _pill(
          {required IconData icon,
          required String label,
          required VoidCallback? onTap,
          Color? color}) =>
      OutlinedButton.icon(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              side: BorderSide(color: EverlaneColors.line)),
          icon: Icon(icon, size: 18, color: color ?? EverlaneColors.lavender),
          label: Text(label));

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final strength = store.profileCompleteness;
    final header = <Widget>[
      if (store.adminWarning.isNotEmpty)
        Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: EverlaneColors.star.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: EverlaneColors.star.withValues(alpha: .5))),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.warning_amber_rounded, color: EverlaneColors.star),
                SizedBox(width: 8),
                Text('A note from our team',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 8),
              Text(store.adminWarning, style: const TextStyle(height: 1.5)),
              const SizedBox(height: 4),
              Text(
                  'Repeated issues can lead to a suspension. Our community guidelines apply to profiles and messages.',
                  style: TextStyle(fontSize: 12, color: EverlaneColors.muted)),
              Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                      onPressed: store.acknowledgeWarning,
                      child: const Text('I understand'))),
            ])),
      Align(
          alignment: Alignment.centerRight,
          child: IconButton(
              tooltip: 'Edit profile',
              onPressed: () => editProfile(context, store),
              style: IconButton.styleFrom(
                  backgroundColor: EverlaneColors.card,
                  side: BorderSide(color: EverlaneColors.line)),
              icon: Icon(Icons.edit_outlined,
                  size: 20, color: EverlaneColors.lavender))),
      // Header: big avatar with a gradient ring and a camera badge.
      Center(
          child: Stack(clipBehavior: Clip.none, children: [
        Container(
            padding: const EdgeInsets.all(3.5),
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: EverlaneColors.premiumGradient,
                boxShadow: [
                  BoxShadow(
                      color: EverlaneColors.deep.withValues(alpha: .45),
                      blurRadius: 28,
                      offset: const Offset(0, 10))
                ]),
            child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: EverlaneColors.paper),
                child: MyAvatar(store: store, size: 122))),
        Positioned(
            right: 0,
            bottom: 4,
            child: DecoratedBox(
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: EverlaneColors.premiumGradient,
                    border: Border.all(color: EverlaneColors.paper, width: 3)),
                child: IconButton(
                    tooltip: 'Add a photo',
                    onPressed: store.canAddPhoto && !picking ? pick : null,
                    icon: picking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.photo_camera_outlined,
                            color: Colors.white, size: 20)))),
      ])),
      const SizedBox(height: 18),
      Center(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
            child: Text.rich(
                EverlaneFonts.nameAge(store.myName, store.myAge,
                    size: 32, color: EverlaneColors.plum),
                textAlign: TextAlign.center)),
        if (store.myVerified) ...[
          const SizedBox(width: 8),
          const Tooltip(
              message: 'Selfie verified',
              child: Icon(Icons.verified_rounded,
                  size: 24, color: Color(0xFF60A5FA))),
        ],
      ])),
      const SizedBox(height: 6),
      Center(
          child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 14,
              runSpacing: 4,
              children: [
            if (store.myJob.isNotEmpty)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.work_outline_rounded,
                    size: 16, color: EverlaneColors.muted),
                const SizedBox(width: 5),
                Text(store.myJob,
                    style:
                        TextStyle(color: EverlaneColors.muted, fontSize: 14)),
              ]),
            if (store.myCity.isNotEmpty)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.location_on_outlined,
                    size: 16, color: EverlaneColors.muted),
                const SizedBox(width: 5),
                Text(store.myCity,
                    style:
                        TextStyle(color: EverlaneColors.muted, fontSize: 14)),
              ]),
          ])),
      const SizedBox(height: 18),
      Center(
          child: SizedBox(
              width: 260,
              child: Column(children: [
                Row(children: [
                  Text('Profile strength',
                      style:
                          TextStyle(fontSize: 13, color: EverlaneColors.muted)),
                  const Spacer(),
                  Text('$strength%',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 8),
                Container(
                    height: 8,
                    decoration: BoxDecoration(
                        color: EverlaneColors.line,
                        borderRadius: BorderRadius.circular(8)),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                        widthFactor: strength / 100,
                        child: Container(
                            decoration: BoxDecoration(
                                gradient: EverlaneColors.premiumGradient,
                                borderRadius: BorderRadius.circular(8))))),
              ]))),
      const SizedBox(height: 18),
      Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            if (store.myVerified || store.settings.selfieVerification)
              _pill(
                  icon: store.myVerified
                      ? Icons.verified_rounded
                      : store.verificationStatus == 'pending'
                          ? Icons.hourglass_top_rounded
                          : Icons.verified_outlined,
                  label: store.myVerified
                      ? 'Verified'
                      : switch (store.verificationStatus) {
                          'pending' => 'Verification pending',
                          'rejected' => 'Verify again',
                          _ => 'Get verified',
                        },
                  color: store.myVerified ? const Color(0xFF60A5FA) : null,
                  onTap:
                      store.myVerified || store.verificationStatus == 'pending'
                          ? null
                          : () => verifyMe(context, store)),
            _pill(
                icon: Icons.visibility_outlined,
                label: 'Preview',
                onTap: () => previewMyProfile(context, store)),
          ]),
      const SizedBox(height: 22),
      Row(children: [
        Expanded(
            child: _StatTile(
                value: '${store.conversations.length}', label: 'Matches')),
        const SizedBox(width: 10),
        Expanded(
            child: _StatTile(
                value: '${store.remaining < 0 ? 0 : store.remaining}',
                label: 'Likes left')),
        const SizedBox(width: 10),
        Expanded(child: _StatTile(value: store.plan.title, label: 'Plan')),
      ]),
      const SizedBox(height: 18),
    ];
    final sections = <Widget>[
      _ProfileSection(
          title: 'Photos',
          subtitle:
              'Add up to ${PreviewStore.maxPhotos} photos. Your first photo is the one people see first.',
          children: [
            LayoutBuilder(builder: (context, c) {
              const gap = 10.0;
              // Four across when there's room, so the slots stay photo-sized.
              final cols = c.maxWidth > 560 ? 4 : 3;
              final w = (c.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(spacing: gap, runSpacing: gap, children: [
                for (var i = 0; i < PreviewStore.maxPhotos; i++)
                  SizedBox(
                      width: w,
                      height: w * 1.28,
                      child: i < store.myPhotos.length
                          ? _PhotoSlot(
                              bytes: store.myPhotos[i],
                              isMain: i == 0,
                              onSetMain:
                                  i == 0 ? null : () => store.setMainPhoto(i),
                              onRemove: () => store.removePhoto(i))
                          : _EmptyPhotoSlot(
                              busy: picking && i == store.myPhotos.length,
                              onTap: pick)),
              ]);
            }),
          ]),
      _ProfileSection(
          title: 'About me',
          trailing: IconButton(
              tooltip: 'Edit about me',
              onPressed: () => editProfile(context, store),
              icon: Icon(Icons.edit_outlined,
                  size: 21, color: EverlaneColors.lavender)),
          children: [
            Text('Bio',
                style: TextStyle(fontSize: 12, color: EverlaneColors.muted)),
            const SizedBox(height: 6),
            Text(
                store.myBio.isEmpty
                    ? 'Add a bio so members know who you are.'
                    : store.myBio,
                style: TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: store.myBio.isEmpty
                        ? EverlaneColors.muted
                        : EverlaneColors.body,
                    fontStyle: store.myBio.isEmpty
                        ? FontStyle.italic
                        : FontStyle.normal)),
            const SizedBox(height: 18),
            Text(store.myPromptLabel,
                style: TextStyle(fontSize: 12, color: EverlaneColors.muted)),
            const SizedBox(height: 6),
            Text(
                store.myPrompt.isEmpty
                    ? 'Add an answer from Edit profile.'
                    : '“${store.myPrompt}”',
                style: GoogleFonts.cormorantGaramond(
                    fontSize: 21,
                    height: 1.35,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w500,
                    color: EverlaneColors.plum)),
            const SizedBox(height: 18),
            _MyVoicePrompt(store: store),
            const SizedBox(height: 18),
            Text('Interests',
                style: TextStyle(fontSize: 12, color: EverlaneColors.muted)),
            const SizedBox(height: 8),
            if (store.myInterests.isEmpty)
              Text('Pick up to 6 from Edit profile.',
                  style: TextStyle(
                      fontSize: 14,
                      color: EverlaneColors.muted,
                      fontStyle: FontStyle.italic))
            else
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final tag in store.myInterests)
                  Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                          color: EverlaneColors.deep,
                          borderRadius: BorderRadius.circular(30)),
                      child: Text(tag,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w500))),
              ]),
            const SizedBox(height: 18),
            Row(children: [
              Icon(Icons.favorite_rounded,
                  size: 16, color: EverlaneColors.like),
              const SizedBox(width: 6),
              Expanded(
                  child: Text('Looking for: ${store.myLookingFor}',
                      style: const TextStyle(fontSize: 13))),
            ]),
            const SizedBox(height: 18),
            GradientButton(
                label: 'Edit profile',
                icon: Icons.edit_outlined,
                onTap: () => editProfile(context, store)),
          ]),
      _MembershipBanner(store: store),
      if (store.settings.quiz) ...[
        const SizedBox(height: 12),
        QuizCard(store: store),
      ],
      if (store.referralsOn && store.signedIn) ...[
        const SizedBox(height: 12),
        InviteCard(store: store),
      ],
      const SizedBox(height: 16),
      _ProfileSection(
          title: 'Privacy & safety',
          icon: Icons.verified_user_outlined,
          iconColor: EverlaneColors.boost,
          subtitle: 'You’re in control of what others see.',
          children: [
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show when I’m online'),
                subtitle: Text(
                    'Others see “Online” or “Recently online” on your card',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                value: store.showOnline,
                onChanged: store.setShowOnline),
            const Divider(height: 1),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Invisible mode'),
                subtitle: Text('Only people you like can see you',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                value: store.invisible,
                onChanged: (value) {
                  store.invisible = value;
                  store.update();
                }),
            const Divider(height: 1),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Take a pause'),
                subtitle: Text('Keep your chats. Take some time.',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                value: store.paused,
                onChanged: (value) {
                  store.paused = value;
                  store.update();
                }),
            const Divider(height: 1),
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('A safer space'),
                subtitle: Text('Tips for meeting safely',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showEverlaneSheet(
                    context,
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Your comfort comes first.',
                              style:
                                  Theme.of(context).textTheme.headlineMedium),
                          const SizedBox(height: 18),
                          const Text(
                              'Meet in a public place. Let someone you trust know your plans. Keep personal and financial information private.\n\nYou can report or block a profile from its menu, or find safety options at the top of a conversation.'),
                          const SizedBox(height: 20)
                        ]))),
          ]),
      _ProfileSection(
          title: 'Account',
          icon: Icons.person_outline_rounded,
          iconColor: EverlaneColors.lavender,
          subtitle:
              store.signedIn ? store.accountEmail : 'Preview · not signed in',
          children: [
            if (store.syncError != null) ...[
              Row(children: [
                const Icon(Icons.cloud_off_rounded,
                    size: 18, color: EverlaneColors.like),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(store.syncError!,
                        style: const TextStyle(
                            fontSize: 13, color: EverlaneColors.like))),
              ]),
              const SizedBox(height: 8),
            ],
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy Policy'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => openPrivacyPolicy(context)),
            const Divider(height: 1),
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined),
                title: const Text('Terms & Conditions'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => openTerms(context)),
            const Divider(height: 1),
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.handshake_outlined),
                title: const Text('Community guidelines'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => openGuidelines(context)),
            const Divider(height: 1),
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.logout_rounded),
                title: const Text('Log out'),
                subtitle: Text(
                    store.signedIn
                        ? 'Your profile stays saved to your account'
                        : 'Leave the preview and go back to the welcome screen',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                onTap: () => store.logOut()),
            const Divider(height: 1),
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_outline_rounded,
                    color: EverlaneColors.like),
                title: const Text('Delete account',
                    style: TextStyle(color: EverlaneColors.like)),
                subtitle: Text(
                    store.signedIn
                        ? 'Permanently remove your profile, photos and chats'
                        : 'Clear your preview profile from this device',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                onTap: () => confirmDeleteAccount(context, store)),
          ]),
      _ProfileSection(
          title: 'Preferences',
          icon: Icons.tune_rounded,
          iconColor: EverlaneColors.lavender,
          children: [
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dating preferences'),
                subtitle: Text('Age, distance and who you see',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showFilters(context, store)),
            const Divider(height: 1),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notifications'),
                subtitle: Text('Preview preference only',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                value: store.notifications,
                onChanged: (value) {
                  store.notifications = value;
                  store.update();
                }),
            const Divider(height: 1),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dark mode'),
                subtitle: Text('Easier on the eyes at night',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                value: store.darkMode,
                onChanged: (value) {
                  store.darkMode = value;
                  store.update();
                }),
            const Divider(height: 1),
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Download my data'),
                subtitle: Text('Get a copy of what we hold about you',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openYourData(context, store)),
            const Divider(height: 1),
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Request account deletion review'),
                subtitle: Text('Our team reviews and removes your data',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openYourData(context, store)),
            const Divider(height: 1),
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Help & support'),
                subtitle: Text('Answers, contact us and your requests',
                    style:
                        TextStyle(fontSize: 12, color: EverlaneColors.muted)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (store.unreadTickets > 0)
                    const Badge(
                        backgroundColor: EverlaneColors.like, smallSize: 8),
                  const Icon(Icons.chevron_right),
                ]),
                onTap: () => openHelp(context, store)),
          ]),
      const SizedBox(height: 12),
      const Center(
          child: Icon(Icons.favorite_rounded,
              size: 24, color: EverlaneColors.like)),
      const SizedBox(height: 8),
      Center(
          child: Text('Made for something real.',
              style: GoogleFonts.cormorantGaramond(
                  fontSize: 20,
                  fontStyle: FontStyle.italic,
                  color: EverlaneColors.muted))),
      const SizedBox(height: 6),
      Center(
          child: Text('Everlane · UI preview 0.1',
              style: TextStyle(fontSize: 10, color: EverlaneColors.muted))),
    ];
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth >= 980) {
        // Computers: who you are on the left, the settings cards on the
        // right, each scrolling on its own.
        final pad = centredPadding(
            c.maxWidth, 1240, const EdgeInsets.symmetric(horizontal: 32));
        return Padding(
            padding: EdgeInsets.only(left: pad.left, right: pad.right),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                  width: 380,
                  child: ListView(
                      padding: const EdgeInsets.only(top: 16, bottom: 40),
                      children: header)),
              const SizedBox(width: 36),
              Expanded(
                  child: ListView(
                      padding: const EdgeInsets.only(top: 28, bottom: 40),
                      children: sections)),
            ]));
      }
      return ListView(
          padding: centredPadding(
              c.maxWidth, 720, const EdgeInsets.fromLTRB(20, 0, 20, 40)),
          children: [...header, ...sections]);
    });
  }
}

/// A rounded card section on the profile page, titled in Playfair Display.
class _ProfileSection extends StatelessWidget {
  const _ProfileSection(
      {required this.title,
      required this.children,
      this.subtitle,
      this.icon,
      this.iconColor,
      this.trailing});
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? trailing;
  final List<Widget> children;
  @override
  // A Material (not a decorated Container) so the ListTiles inside can paint
  // their ink splashes.
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
          color: EverlaneColors.card,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: BorderSide(color: EverlaneColors.line)),
          child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      if (icon != null) ...[
                        Icon(icon,
                            size: 22,
                            color: iconColor ?? EverlaneColors.lavender),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                          child: Text(title,
                              style: EverlaneFonts.playfair(
                                  size: 23,
                                  weight: FontWeight.w600,
                                  color: EverlaneColors.plum))),
                      if (trailing != null) trailing!,
                    ]),
                    if (subtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(subtitle!,
                          style: TextStyle(
                              fontSize: 13.5,
                              height: 1.45,
                              color: EverlaneColors.muted)),
                    ],
                    const SizedBox(height: 14),
                    ...children,
                  ]))));
}

/// A filled slot in the profile photo grid.
class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot(
      {required this.bytes,
      required this.isMain,
      required this.onSetMain,
      required this.onRemove});
  final Uint8List bytes;
  final bool isMain;
  final VoidCallback? onSetMain, onRemove;
  @override
  Widget build(BuildContext context) => ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(fit: StackFit.expand, children: [
        Image.memory(bytes,
            fit: BoxFit.cover,
            errorBuilder: (_, error, stack) => Container(
                color: EverlaneColors.blush,
                alignment: Alignment.center,
                child: const Icon(Icons.broken_image_outlined,
                    color: EverlaneColors.like))),
        if (isMain)
          Positioned(
              left: 7,
              top: 7,
              child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                      gradient: EverlaneColors.premiumGradient,
                      borderRadius: BorderRadius.circular(20)),
                  child: const Text('Main',
                      style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.white,
                          fontWeight: FontWeight.w700))))
        else if (onSetMain != null)
          Positioned(
              left: 6,
              right: 6,
              bottom: 6,
              child: Material(
                  color: Colors.black.withValues(alpha: .6),
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: onSetMain,
                      child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 4),
                          child: Text('Make main',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 10.5,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600)))))),
        Positioned(
            top: 5,
            right: 5,
            child: Material(
                color: Colors.black.withValues(alpha: .55),
                shape: const CircleBorder(),
                child: IconButton(
                    tooltip: 'Remove photo',
                    iconSize: 15,
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(),
                    onPressed: onRemove,
                    icon:
                        const Icon(Icons.close_rounded, color: Colors.white)))),
      ]));
}

/// An empty, dashed-outline slot in the profile photo grid.
class _EmptyPhotoSlot extends StatelessWidget {
  const _EmptyPhotoSlot({required this.busy, required this.onTap});
  final bool busy;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => CustomPaint(
      painter: _DashedRRectPainter(
          color: EverlaneColors.muted.withValues(alpha: .5)),
      child: Material(
          color: EverlaneColors.paper.withValues(alpha: .4),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: busy ? null : onTap,
              child: Center(
                  child: busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(Icons.add_rounded,
                          size: 30, color: EverlaneColors.lavender)))));
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color});
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(.7), const Radius.circular(18)));
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
        d += 11;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter old) => old.color != color;
}

/// The user's own photo if they added one from sign-up or Edit profile,
/// otherwise their initial on a blush circle.
class MyAvatar extends StatelessWidget {
  const MyAvatar({super.key, required this.store, this.size = 70});
  final PreviewStore store;
  final double size;
  @override
  Widget build(BuildContext context) => ClipOval(
      child: store.hasPhoto
          ? Image.memory(store.myPhotos.first,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, error, stack) => _initial(context))
          : _initial(context));

  Widget _initial(BuildContext context) => Container(
      width: size,
      height: size,
      decoration:
          BoxDecoration(shape: BoxShape.circle, color: EverlaneColors.blush),
      alignment: Alignment.center,
      child: Text(store.myName.isEmpty ? 'R' : store.myName[0],
          style: TextStyle(fontSize: size * .46, color: EverlaneColors.like)));
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label});
  final String value, label;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
          color: EverlaneColors.blush.withValues(alpha: .5),
          borderRadius: BorderRadius.circular(14)),
      alignment: Alignment.center,
      child: Column(children: [
        Text(value,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(fontSize: 11, color: EverlaneColors.muted)),
      ]));
}

/// "This is how members see you" — a read-only look at the profile as it
/// would appear to someone browsing Discover.
Future<void> previewMyProfile(BuildContext context, PreviewStore store) =>
    showEverlaneSheet(
        context,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('This is how members see you.',
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 18),
          ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                  aspectRatio: 1,
                  child: store.hasPhoto
                      ? _PhotoCarousel(photos: store.myPhotos)
                      : Container(
                          color: EverlaneColors.blush,
                          alignment: Alignment.center,
                          child: Text(
                              store.myName.isEmpty ? 'R' : store.myName[0],
                              style: const TextStyle(
                                  fontSize: 64, color: EverlaneColors.like))))),
          const SizedBox(height: 14),
          Text('${store.myName}, ${store.myAge}',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 2),
          Text('Member', style: TextStyle(color: EverlaneColors.muted)),
          const SizedBox(height: 8),
          Row(children: [
            if (store.myCity.isNotEmpty) ...[
              Icon(Icons.place_outlined, size: 15, color: EverlaneColors.muted),
              const SizedBox(width: 4),
              Text('${store.myCity} · Nearby',
                  style: TextStyle(fontSize: 12, color: EverlaneColors.muted)),
              const SizedBox(width: 14),
            ],
            const Icon(Icons.favorite_rounded,
                size: 14, color: EverlaneColors.like),
            const SizedBox(width: 4),
            Text(store.myLookingFor, style: const TextStyle(fontSize: 12)),
          ]),
          const SizedBox(height: 14),
          Text(store.myBio.isEmpty ? 'No bio yet.' : store.myBio,
              style: TextStyle(
                  color: store.myBio.isEmpty
                      ? EverlaneColors.muted
                      : EverlaneColors.plum,
                  height: 1.5)),
          const SizedBox(height: 20),
          OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              child: const Text('Close')),
        ]));

/// Swipe through photos, with a bar per photo at the top showing which
/// one is up. Tapping the left or right side also steps back and forward.
class _PhotoCarousel extends StatefulWidget {
  const _PhotoCarousel({required this.photos});
  final List<Uint8List> photos;
  @override
  State<_PhotoCarousel> createState() => _PhotoCarouselState();
}

class _PhotoCarouselState extends State<_PhotoCarousel> {
  final controller = PageController();
  int page = 0;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void step(int by) {
    final to = (page + by).clamp(0, widget.photos.length - 1);
    controller.animateToPage(to,
        duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
      builder: (context, c) => Stack(fit: StackFit.expand, children: [
            GestureDetector(
                onTapUp: (d) =>
                    step(d.localPosition.dx < c.maxWidth / 2 ? -1 : 1),
                child: PageView(
                    controller: controller,
                    onPageChanged: (i) => setState(() => page = i),
                    children: [
                      for (final bytes in widget.photos)
                        Image.memory(bytes, fit: BoxFit.cover)
                    ])),
            if (widget.photos.length > 1)
              Positioned(
                  top: 10,
                  left: 10,
                  right: 10,
                  child: IgnorePointer(
                      child: Row(children: [
                    for (var i = 0; i < widget.photos.length; i++)
                      Expanded(
                          child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              height: 3,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                  color: Colors.white
                                      .withValues(alpha: i == page ? 1 : .4),
                                  borderRadius: BorderRadius.circular(3)))),
                  ]))),
          ]));
}

/// Selfie verification: explains the check, then opens the live camera.
/// The burst goes to the admin panel, which grants the badge.
Future<void> verifyMe(BuildContext context, PreviewStore store) async {
  final start = await showEverlaneSheet<bool>(
      context,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Verify your profile',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 14),
        if (store.verificationStatus == 'rejected') ...[
          Text(
              store.verificationNote.isEmpty
                  ? 'Your last selfie couldn’t be matched to your photos.'
                  : 'Your last selfie wasn’t approved: ${store.verificationNote}',
              style: const TextStyle(color: Color(0xFFF87171), height: 1.5)),
          const SizedBox(height: 10),
        ],
        Text(
            'Take a quick live selfie and blink when we ask. Our team compares it with your profile photos, and once it matches you get the blue badge.',
            style: TextStyle(color: EverlaneColors.muted, height: 1.5)),
        const SizedBox(height: 10),
        Text(
            'Your selfie is only used for this check and is never shown on your profile.',
            style: TextStyle(
                color: EverlaneColors.muted, fontSize: 12, height: 1.5)),
        const SizedBox(height: 20),
        FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: EverlaneColors.like),
            icon: const Icon(Icons.photo_camera_front_rounded),
            label: const Text('Take live selfie')),
        const SizedBox(height: 8),
        Center(
            child: TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Not now'))),
      ]));
  if (start != true || !context.mounted) return;
  final sent = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => SelfieVerificationScreen(store: store)));
  if (sent == true && context.mounted) {
    showNotice(
        context,
        store.myVerified
            ? 'Profile verified in this preview.'
            : 'Selfie sent. We’ll add your badge once it’s reviewed.');
  }
}

Future<void> editProfile(BuildContext context, PreviewStore store) =>
    showEverlaneSheet(context, _EditProfileForm(store: store));

/// Owns its controllers so they outlive the sheet's closing animation.
class _EditProfileForm extends StatefulWidget {
  const _EditProfileForm({required this.store});
  final PreviewStore store;
  @override
  State<_EditProfileForm> createState() => _EditProfileFormState();
}

class _EditProfileFormState extends State<_EditProfileForm> {
  late final name = TextEditingController(text: widget.store.myName);
  late final age = TextEditingController(text: '${widget.store.myAge}');
  late final job = TextEditingController(text: widget.store.myJob);
  late final city = TextEditingController(text: widget.store.myCity);
  late final bio = TextEditingController(text: widget.store.myBio);
  late final promptAnswer = TextEditingController(text: widget.store.myPrompt);
  late final customInterest = TextEditingController();
  late String lookingFor = widget.store.myLookingFor;
  late String promptLabel = widget.store.myPromptLabel;
  late final interests = <String>{...widget.store.myInterests};
  late String drinking = widget.store.myDrinking;
  late String smoking = widget.store.mySmoking;
  late String education = widget.store.myEducation;
  late String familyPlans = widget.store.myFamilyPlans;
  bool picking = false;
  final key = GlobalKey<FormState>();

  @override
  void dispose() {
    name.dispose();
    age.dispose();
    job.dispose();
    city.dispose();
    bio.dispose();
    promptAnswer.dispose();
    customInterest.dispose();
    super.dispose();
  }

  Future<void> pickPhoto() async {
    setState(() => picking = true);
    try {
      final bytes = await pickPhotoBytes();
      if (bytes != null) widget.store.addPhoto(bytes);
    } catch (_) {
      if (mounted) showNotice(context, 'Couldn’t open your photos. Try again.');
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  void toggleInterest(String tag) => setState(() {
        if (interests.contains(tag)) {
          interests.remove(tag);
        } else if (interests.length < 6) {
          interests.add(tag);
        }
      });

  void addCustomInterest(String value) {
    final v = value.trim();
    if (v.isEmpty) return;
    if (interests.length < 6) setState(() => interests.add(v));
    customInterest.clear();
  }

  void save({required bool post}) {
    if (!key.currentState!.validate()) return;
    final store = widget.store;
    final parsedAge = int.tryParse(age.text.trim());
    store.myName = name.text.trim();
    store.myJob = job.text.trim();
    store.myCity = city.text.trim();
    store.myBio = bio.text.trim();
    store.myLookingFor = lookingFor;
    store.myPromptLabel = promptLabel;
    store.myPrompt = promptAnswer.text.trim();
    store.myInterests
      ..clear()
      ..addAll(interests);
    store
      ..myDrinking = drinking
      ..mySmoking = smoking
      ..myEducation = education
      ..myFamilyPlans = familyPlans;
    if (parsedAge != null && parsedAge >= 18) {
      final now = DateTime.now();
      store.myBirthday = DateTime(now.year - parsedAge, now.month, now.day);
    }
    if (post) store.myProfilePosted = true;
    store.update();
    store.saveProfile();
    Navigator.pop(context);
    showNotice(
        context, post ? 'Profile posted in this preview.' : 'Draft saved.');
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Form(
        key: key,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Edit profile',
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 20),
          const Text('Photos', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
              store.myPhotos.length > 1
                  ? 'Tap “Make main” on a photo to lead with it.'
                  : 'Add a few photos — the first one is what people see first.',
              style: TextStyle(fontSize: 12, color: EverlaneColors.muted)),
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (var i = 0; i < store.myPhotos.length; i++)
              PhotoTile(
                  bytes: store.myPhotos[i],
                  isMain: i == 0,
                  onSetMain: store.myPhotos.length > 1 && i != 0
                      ? () => setState(() => store.setMainPhoto(i))
                      : null,
                  onRemove: () => setState(() => store.removePhoto(i))),
            if (store.canAddPhoto)
              AddPhotoTile(busy: picking, onTap: pickPhoto),
          ]),
          const SizedBox(height: 18),
          TextFormField(
              controller: name,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Add your first name' : null),
          const SizedBox(height: 12),
          TextFormField(
              controller: age,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Age'),
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                return n == null || n < 18
                    ? 'Enter an age of 18 or over'
                    : null;
              }),
          const SizedBox(height: 12),
          TextFormField(
              controller: job,
              maxLength: 80,
              decoration: const InputDecoration(
                  labelText: 'Profession',
                  hintText: 'For example, Product designer')),
          const SizedBox(height: 12),
          CityField(controller: city, labelText: 'City'),
          const SizedBox(height: 12),
          TextFormField(
              controller: bio,
              maxLength: 200,
              maxLines: 3,
              decoration: const InputDecoration(
                  labelText: 'About you',
                  hintText: 'Share what makes you, you')),
          const SizedBox(height: 18),
          const Text('Looking for',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final option in PreviewStore.lookingForOptions)
              ChoiceChip(
                  label: Text(option),
                  selected: lookingFor == option,
                  showCheckmark: false,
                  selectedColor: EverlaneColors.deep,
                  backgroundColor: EverlaneColors.card,
                  side: BorderSide(
                      color: lookingFor == option
                          ? EverlaneColors.deep
                          : EverlaneColors.line),
                  labelStyle: TextStyle(
                      color: lookingFor == option
                          ? Colors.white
                          : EverlaneColors.plum),
                  onSelected: (_) => setState(() => lookingFor = option)),
          ]),
          for (final (title, options, value, set) in [
            (
              'Drinking',
              Lifestyle.drinking,
              drinking,
              (String v) => drinking = v
            ),
            ('Smoking', Lifestyle.smoking, smoking, (String v) => smoking = v),
            (
              'Education',
              Lifestyle.education,
              education,
              (String v) => education = v
            ),
            (
              'Family plans',
              Lifestyle.familyPlans,
              familyPlans,
              (String v) => familyPlans = v
            ),
          ]) ...[
            const SizedBox(height: 18),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (option, label) in [
                ...options,
                ('', 'Prefer not to say')
              ])
                ChoiceChip(
                    label: Text(label),
                    selected: value == option,
                    showCheckmark: false,
                    selectedColor: EverlaneColors.deep,
                    backgroundColor: EverlaneColors.card,
                    side: BorderSide(
                        color: value == option
                            ? EverlaneColors.deep
                            : EverlaneColors.line),
                    labelStyle: TextStyle(
                        color: value == option
                            ? Colors.white
                            : EverlaneColors.plum),
                    onSelected: (_) => setState(() => set(option))),
            ]),
          ],
          const SizedBox(height: 18),
          const Text('Interests (choose up to 6)',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final tag in {...PreviewStore.interestOptions, ...interests})
              FilterChip(
                  label: Text(tag),
                  selected: interests.contains(tag),
                  showCheckmark: false,
                  selectedColor: EverlaneColors.deep,
                  backgroundColor: EverlaneColors.card,
                  side: BorderSide(
                      color: interests.contains(tag)
                          ? EverlaneColors.deep
                          : EverlaneColors.line),
                  labelStyle: TextStyle(
                      color: interests.contains(tag)
                          ? Colors.white
                          : EverlaneColors.plum),
                  onSelected: (_) => toggleInterest(tag)),
          ]),
          const SizedBox(height: 10),
          TextField(
              controller: customInterest,
              decoration: const InputDecoration(
                  labelText: 'Add your own, then press Enter'),
              onSubmitted: addCustomInterest),
          const SizedBox(height: 18),
          const Text('Prompt', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
              initialValue: promptLabel,
              isExpanded: true,
              decoration: const InputDecoration(),
              items: [
                // The member's current prompt stays selectable even if an
                // admin has since retired it.
                for (final option in {
                  ...PreviewStore.promptOptions,
                  promptLabel
                })
                  DropdownMenuItem(value: option, child: Text(option)),
              ],
              onChanged: (v) => setState(() => promptLabel = v ?? promptLabel)),
          const SizedBox(height: 10),
          TextFormField(
              controller: promptAnswer,
              maxLength: 250,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Your answer'),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Tell us a little about this'
                  : null),
          if (store.settings.voicePrompts || store.hasVoice) ...[
            const SizedBox(height: 8),
            const Text('Voice prompt',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            ListenableBuilder(
                listenable: store,
                builder: (context, _) => _MyVoicePrompt(store: store)),
          ],
          const SizedBox(height: 18),
          Row(children: [
            Expanded(
                child: OutlinedButton(
                    onPressed: () => save(post: false),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52)),
                    child: const Text('Save draft'))),
            const SizedBox(width: 12),
            Expanded(
                child: GradientButton(
                    label: 'Post profile', onTap: () => save(post: true))),
          ]),
        ]));
  }
}

Future<void> showSafety(BuildContext context, PreviewStore store, Person person,
    {Conversation? chat}) async {
  final action = await showEverlaneSheet<String>(
      context,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Your space. Your choice.',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        Text('Manage your connection with ${person.name}.',
            style: TextStyle(color: EverlaneColors.muted)),
        const SizedBox(height: 20),
        ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.flag_outlined),
            title: const Text('Report profile'),
            onTap: () => Navigator.pop(context, 'report')),
        ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.block_outlined),
            title: const Text('Block profile'),
            onTap: () => Navigator.pop(context, 'block')),
        if (chat != null)
          ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_remove_outlined),
              title: const Text('Unmatch'),
              onTap: () => Navigator.pop(context, 'unmatch')),
      ]));
  if (action == null || !context.mounted) return;
  String? reason;
  if (action == 'report') {
    reason = await showEverlaneSheet<String>(
        context,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('What happened?',
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 12),
          Text(person.remote && store.signedIn
              ? 'Our moderation team will review your report. ${person.name} won’t know who reported them, and you won’t see each other again.'
              : 'This preview hides the profile locally. It does not submit a report to a moderation team.'),
          for (final r in [
            'Fake or misleading profile',
            'Inappropriate content',
            'Harassment or unsafe behaviour',
            'Under 18 or child safety concern',
            'Something else'
          ])
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(r),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(context, r))
        ]));
    if (reason == null || !context.mounted) return;
  }
  if (action != 'report') {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(action == 'unmatch'
                    ? 'End this connection?'
                    : 'Block ${person.name}?'),
                content: const Text(
                    'This will remove the profile and any conversation from this preview.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Keep connection')),
                  TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Remove'))
                ]));
    if (confirmed != true || !context.mounted) return;
  }
  final reported = action == 'report' && person.remote && store.signedIn;
  if (reported) await store.report(person, reason!);
  if (!context.mounted) return;
  store.forgetRemotely(person);
  store.passed.add(person.id);
  store.incoming.removeWhere((p) => p.id == person.id);
  store.conversations.removeWhere((c) => c.person.id == person.id);
  store.update();
  if (chat != null) Navigator.pop(context);
  showNotice(
      context,
      reported
          ? 'Thanks for telling us. We’ll review your report.'
          : action == 'report'
              ? 'Profile hidden in preview. No report was submitted.'
              : 'Connection removed from this preview.');
}

/// Clears the plan-change snackbar on the way out, so it can't cover the
/// screen underneath (a chat's send button, say).
Future<void> openMembership(BuildContext context, PreviewStore store) {
  final messenger = ScaffoldMessenger.of(context);
  return Navigator.push(
          context,
          MaterialPageRoute<void>(
              builder: (_) => MembershipScreen(store: store)))
      .then((_) => messenger.hideCurrentSnackBar());
}

/// Shown when a free member taps a paid feature.
Future<void> showUpgrade(BuildContext context, PreviewStore store,
        {required String title, required String detail}) =>
    showEverlaneSheet(
        context,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                  color: EverlaneColors.star,
                  borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.workspace_premium_rounded,
                  color: Colors.white, size: 28)),
          const SizedBox(height: 20),
          Text(title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 10),
          Text(detail,
              style: TextStyle(color: EverlaneColors.muted, height: 1.6)),
          const SizedBox(height: 24),
          FilledButton(
              onPressed: () {
                Navigator.pop(context);
                openMembership(context, store);
              },
              child: const Text('See membership')),
          const SizedBox(height: 8),
          Center(
              child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Not now'))),
        ]));

class _MembershipBanner extends StatelessWidget {
  const _MembershipBanner({required this.store});
  final PreviewStore store;
  @override
  Widget build(BuildContext context) {
    final free = store.plan == Plan.free;
    return Material(
        color: free ? EverlaneColors.deep : EverlaneColors.card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => openMembership(context, store),
            child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: free
                        ? null
                        : Border.all(color: EverlaneColors.star, width: 1.5)),
                child: Row(children: [
                  const Icon(Icons.workspace_premium_rounded,
                      color: EverlaneColors.star, size: 28),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(
                            free
                                ? 'Explore membership'
                                : '${store.plan.title} member',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color:
                                    free ? Colors.white : EverlaneColors.plum)),
                        const SizedBox(height: 3),
                        Text(
                            free
                                ? 'Plus, Gold and Platinum'
                                : 'Manage your membership',
                            style: TextStyle(
                                fontSize: 12,
                                color: free
                                    ? Colors.white.withValues(alpha: .75)
                                    : EverlaneColors.muted)),
                      ])),
                  Icon(Icons.chevron_right_rounded,
                      color: free ? Colors.white : EverlaneColors.muted),
                ]))));
  }
}

class MembershipScreen extends StatefulWidget {
  const MembershipScreen({super.key, required this.store});
  final PreviewStore store;
  @override
  State<MembershipScreen> createState() => _MembershipScreenState();
}

/// Google Play only allows digital subscriptions through Play Billing, so
/// the Play Store build (`--dart-define=PLAY_STORE=true`) doesn't sell plans
/// (no UPI, no preview switch). Plans bought on the website still apply.
bool purchasesOff = const bool.fromEnvironment('PLAY_STORE');

class _MembershipScreenState extends State<MembershipScreen> {
  /// A paying member sees just their plan until they ask to change it.
  bool browsing = false;

  PreviewStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    store.loadUpiPayments();
  }

  /// Paid plans are paid for by UPI when it's set up; otherwise (and for
  /// Free) the plan switches here, as in the preview.
  Future<void> choose(BuildContext context, Plan plan) async {
    if (plan != Plan.free && purchasesOff) return;
    if (plan != Plan.free && store.upiCheckout) {
      payWithUpi(context, store, plan);
      return;
    }
    // Dropping to Free is one tap too easy to undo by accident, and with
    // UPI live a paid plan has to be paid for again.
    if (plan == Plan.free && store.plan != Plan.free) {
      final current = store.plan;
      final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                  title: Text('Switch to Free?'),
                  content: Text(store.upiCheckout
                      ? 'You’ll lose your ${current.title} perks right away. To get ${current.title} back you’ll need to pay ${current.displayPrice} by UPI.'
                      : 'You’ll lose your ${current.title} perks right away.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text('Keep ${current.title}')),
                    TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Switch to Free')),
                  ]));
      if (ok != true || !context.mounted) return;
    }
    store.choosePlan(plan);
    setState(() => browsing = false);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    showNotice(context, 'Welcome to ${plan.title}');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: store,
      builder: (context, _) => Scaffold(
          appBar: AppBar(
              title: const Text('Membership', style: TextStyle(fontSize: 17)),
              actions: [
                Container(
                    margin: const EdgeInsets.only(right: 20),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: EverlaneColors.star)),
                    child: Text('${store.plan.title} member',
                        style: TextStyle(
                            fontSize: 12, color: EverlaneColors.plum))),
              ]),
          body: store.plan != Plan.free && !browsing
              ? _currentPlan(context)
              : _allPlans(context)));

  Widget _currentPlan(BuildContext context) =>
      ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 32), children: [
        Text('Your membership',
            style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 10),
        Text('Here’s what your ${store.plan.title} plan includes.',
            style: TextStyle(color: EverlaneColors.muted, height: 1.5)),
        const SizedBox(height: 24),
        _PlanCard(plan: store.plan, current: true, onChoose: () {}),
        const SizedBox(height: 8),
        Center(
            child: TextButton(
                onPressed: () => setState(() => browsing = true),
                child: const Text('Change plan'))),
        const SizedBox(height: 16),
        UpiPaymentsSection(payments: store.upiPayments),
      ]);

  Widget _allPlans(BuildContext context) =>
      ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 32), children: [
        Text('Find your person, faster.',
            style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 10),
        Text(
            'Blocking, reporting, privacy controls and account deletion are free on every plan. Paid plans add convenience and discovery; none can promise a match.',
            style: TextStyle(color: EverlaneColors.muted, height: 1.5)),
        const SizedBox(height: 24),
        UpiPaymentsSection(payments: store.upiPayments),
        for (final plan in Plan.values)
          Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _PlanCard(
                  plan: plan,
                  current: store.plan == plan,
                  // A paid plan runs until it ends.
                  lockedNote: store.planPaid && !plan.atLeast(store.plan)
                      ? (store.planUntil == null
                          ? 'Your ${store.plan.title} plan is active'
                          : 'Your ${store.plan.title} plan runs until ${shortDate(store.planUntil)}')
                      : plan != Plan.free && purchasesOff
                          ? 'Not available in the app'
                          : null,
                  onChoose: () => choose(context, plan))),
        if (purchasesOff)
          const SizedBox.shrink()
        else if (store.upiCheckout) ...[
          const Center(child: Eyebrow('Pay with any UPI app')),
          const SizedBox(height: 8),
          Text(
              'We verify every payment by hand, usually within a few hours. Your plan turns on once it’s verified.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: EverlaneColors.muted)),
        ] else ...[
          const Center(child: Eyebrow('Preview · no payment is taken')),
          const SizedBox(height: 8),
          Text(
              'Prices are test prices for launch. Before purchase you’ll see the renewal period, total charge and how to cancel.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: EverlaneColors.muted)),
        ],
      ]);
}

class _PlanCard extends StatelessWidget {
  const _PlanCard(
      {required this.plan,
      required this.current,
      required this.onChoose,
      this.lockedNote});
  final Plan plan;
  final bool current;

  /// Shown instead of the Choose button when this plan can't be picked.
  final String? lockedNote;
  final VoidCallback onChoose;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
          color: EverlaneColors.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
              color: current ? EverlaneColors.star : EverlaneColors.line,
              width: current ? 1.5 : 1)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(plan.title,
                  style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.6))),
          if (plan.highlight.isNotEmpty)
            Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: EverlaneColors.blush,
                    borderRadius: BorderRadius.circular(20)),
                child: Text(plan.highlight,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: EverlaneColors.like))),
        ]),
        const SizedBox(height: 4),
        Text.rich(TextSpan(children: [
          TextSpan(
              text: plan.displayPrice,
              style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: EverlaneColors.star)),
          TextSpan(
              text: plan == Plan.free ? '  forever free' : '  per month',
              style: TextStyle(fontSize: 13, color: EverlaneColors.muted)),
        ])),
        const SizedBox(height: 4),
        Text(plan.tagline,
            style: TextStyle(fontSize: 13, color: EverlaneColors.muted)),
        const SizedBox(height: 14),
        for (final perk in plan.perks)
          Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(
                    padding: EdgeInsets.only(top: 3),
                    child: Icon(Icons.auto_awesome,
                        size: 12, color: EverlaneColors.star)),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(perk,
                        style: TextStyle(
                            fontSize: 14, color: EverlaneColors.muted))),
              ])),
        const SizedBox(height: 10),
        current
            ? OutlinedButton(
                onPressed: null,
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16))),
                child: const Text('Current plan'))
            : lockedNote != null
                ? OutlinedButton(
                    onPressed: null,
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16))),
                    child: Text(lockedNote!, textAlign: TextAlign.center))
                : FilledButton(
                    onPressed: onChoose,
                    style: plan == Plan.free
                        ? null
                        : FilledButton.styleFrom(
                            backgroundColor: EverlaneColors.like),
                    child: Text('Choose ${plan.title}')),
        if (plan != Plan.free) ...[
          const SizedBox(height: 8),
          Text(
              'Renews monthly at ${plan.displayPrice} until you cancel. Cancel anytime.',
              style: TextStyle(fontSize: 11, color: EverlaneColors.muted)),
        ],
      ]));
}

/// Pass and Like, pinned to the bottom of a profile's details.
class _DetailActions extends StatelessWidget {
  const _DetailActions({required this.store, required this.person});
  final PreviewStore store;
  final Person person;
  @override
  Widget build(BuildContext context) => Container(
      decoration: BoxDecoration(
          color: EverlaneColors.paper,
          border: Border(top: BorderSide(color: EverlaneColors.line))),
      child: SafeArea(
          top: false,
          child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              // heightFactor: a bare Center would fill the whole screen here.
              child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Row(children: [
                        Expanded(
                            child: OutlinedButton.icon(
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  store.skip(person);
                                  Navigator.pop(context);
                                },
                                style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 52),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(16))),
                                icon: const Icon(Icons.close_rounded),
                                label: const Text('Pass'))),
                        const SizedBox(width: 12),
                        Expanded(
                            flex: 2,
                            child: GradientButton(
                                label: 'Like ${person.name.split(' ').first}',
                                icon: Icons.favorite_rounded,
                                onTap: () => showLikeComposer(
                                    context, store, person, 'photo',
                                    onLiked: () => Navigator.of(context).pop()))),
                      ]))))));
}

/// "Online", "New here" or "Recently online" on a Discover card.
class PresenceBadge extends StatelessWidget {
  const PresenceBadge(this.presence, {super.key});
  final Presence presence;
  @override
  Widget build(BuildContext context) => Semantics(
      label: presence.label,
      child: _GlassPill(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
        presence == Presence.newHere
            ? Icon(Icons.auto_awesome_rounded, size: 13, color: presence.color)
            : Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                    color: presence.color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Flexible(
            child: Text(presence.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600))),
      ])));
}

/// The pink count of unread messages on a chat in the Messages list.
class UnreadBadge extends StatelessWidget {
  const UnreadBadge(this.count, {super.key});
  final int count;
  @override
  Widget build(BuildContext context) => Semantics(
      label: '$count unread',
      // Sized to its number: a round dot for 1–9, a short pill for more.
      child: Container(
          constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
              gradient: EverlaneColors.premiumGradient,
              borderRadius: BorderRadius.circular(11)),
          child: Text(count > 99 ? '99+' : '$count',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: FontWeight.w700))));
}

/// Moves its child at a slower rate than the page scrolls.
class _Parallax extends StatelessWidget {
  const _Parallax({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null) return child;
    return AnimatedBuilder(
        animation: position,
        builder: (context, child) => Transform.translate(
            offset: Offset(0, position.pixels * .35),
            child: Transform.scale(scale: 1.08, child: child)),
        child: child);
  }
}

/// Free members see that likes are waiting, softly blurred, with one calm
/// invitation rather than a pop-up.
class _HiddenLikes extends StatelessWidget {
  const _HiddenLikes({required this.store});
  final PreviewStore store;
  @override
  Widget build(BuildContext context) {
    final shown = store.incoming.take(3).toList();
    final count = store.incoming.length;
    final mid = (shown.length - 1) / 2;
    return Column(children: [
      SizedBox(
          height: 250,
          child: Stack(alignment: Alignment.center, children: [
            for (var i = shown.length - 1; i >= 0; i--)
              Transform.translate(
                  offset: Offset((i - mid) * 70, i * 6.0),
                  child: Transform.rotate(
                      angle: (i - mid) * .08,
                      child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: ImageFiltered(
                              imageFilter:
                                  ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                              child: Portrait(shown[i],
                                  height: 220, width: 160, radius: 20))))),
          ])),
      const SizedBox(height: 24),
      Text(count == 1 ? 'Someone likes you.' : '$count people like you.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 10),
      Text('See who they are and what caught their eye.',
          textAlign: TextAlign.center,
          style: TextStyle(color: EverlaneColors.muted, height: 1.5)),
      const SizedBox(height: 22),
      OutlinedButton(
          onPressed: () => openMembership(context, store),
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              side: BorderSide(color: EverlaneColors.plum),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16))),
          child: Text('Explore incoming connections',
              style: TextStyle(color: EverlaneColors.plum))),
      const SizedBox(height: 24),
    ]);
  }
}

void showOutOfLikes(BuildContext context, PreviewStore store) {
  final next =
      store.plan == Plan.platinum ? null : Plan.values[store.plan.index + 1];
  showUpgrade(context, store,
      title: 'You’ve used today’s ${store.plan.dailyLikes} likes.',
      detail: next == null
          ? 'Your likes refresh tomorrow. Take a breather; the right people will still be here.'
          : 'Your likes refresh tomorrow, or ${next.title} gives you ${next.dailyLikes} a day.');
}

/// A timed boost from the monthly allowance (Gold and Platinum), with the
/// start, end and what it can't promise stated plainly.
void showBoost(BuildContext context, PreviewStore store) {
  if (store.plan.monthlyBoosts == 0) {
    showUpgrade(context, store,
        title: 'Be seen by more people nearby.',
        detail:
            'A boost shows your profile to more people for ${PreviewStore.boostLength.inMinutes} minutes. Gold includes 2 a month and Platinum 5.');
    return;
  }
  showEverlaneSheet(
      context,
      ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final ends = store.boostEndsAt;
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                          color: EverlaneColors.boost,
                          borderRadius: BorderRadius.circular(16)),
                      child: const Icon(Icons.bolt_rounded,
                          color: Colors.white, size: 28)),
                  const SizedBox(height: 20),
                  Text(
                      store.boosting
                          ? 'You’re boosted until ${TimeOfDay.fromDateTime(ends!).format(context)}.'
                          : 'Boost your profile',
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 10),
                  Text(
                      'More people nearby see you for ${PreviewStore.boostLength.inMinutes} minutes. More visibility doesn’t guarantee likes or matches.',
                      style:
                          TextStyle(color: EverlaneColors.muted, height: 1.6)),
                  const SizedBox(height: 14),
                  Text(
                      '${store.boostsLeft} of ${store.plan.monthlyBoosts} boosts left this month',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 22),
                  FilledButton(
                      onPressed: store.boosting || store.boostsLeft <= 0
                          ? null
                          : store.startBoost,
                      style: FilledButton.styleFrom(
                          backgroundColor: EverlaneColors.boost),
                      child: Text(store.boosting
                          ? 'Boost active'
                          : store.boostsLeft <= 0
                              ? 'No boosts left this month'
                              : 'Start a ${PreviewStore.boostLength.inMinutes}-minute boost')),
                  const SizedBox(height: 8),
                ]);
          }));
}

/// A Spark: a like from a small weekly allowance that lands at the top of
/// their Likes, highlighted. It doesn't use up a daily like.
void showSpark(BuildContext context, PreviewStore store, Person person) {
  const sparkBlue = Color(0xFF38BDF8);
  if (store.sparksLeft <= 0) {
    showUpgrade(context, store,
        title: 'You’ve used this week’s Spark.',
        detail:
            'Sparks put you at the top of someone’s Likes. Free and Plus include 1 a week, Gold 2 and Platinum 3.');
    return;
  }
  final comment = TextEditingController();
  showEverlaneSheet(
      context,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
                color: sparkBlue, borderRadius: BorderRadius.circular(16)),
            child:
                const Icon(Icons.star_rounded, color: Colors.white, size: 28)),
        const SizedBox(height: 20),
        Text('Send ${person.name} a Spark',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 10),
        Text(
            'You’ll show up first in ${person.name}’s Likes, highlighted, so you’re hard to miss. It doesn’t use one of your daily likes.',
            style: TextStyle(color: EverlaneColors.muted, height: 1.6)),
        const SizedBox(height: 14),
        Text(
            '${store.sparksLeft} of ${store.plan.weeklySparks} ${store.plan.weeklySparks == 1 ? 'Spark' : 'Sparks'} left this week',
            style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 16),
        TextField(
            controller: comment,
            maxLength: 150,
            decoration:
                const InputDecoration(hintText: 'Add a note (optional)')),
        const SizedBox(height: 12),
        Builder(
            builder: (sheet) => FilledButton(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  store.spark(person, comment: comment.text);
                  Navigator.pop(sheet);
                  showNotice(context, 'You sent ${person.name} a Spark');
                },
                child: const Text('Send Spark'))),
        const SizedBox(height: 8),
      ]));
}

/// Two ticks on every message you send: white once sent, blue once read.
/// A reply from them after a message means they've read it.
class _ReadTicks extends StatelessWidget {
  const _ReadTicks({required this.read});
  final bool read;

  @override
  Widget build(BuildContext context) => Semantics(
      label: read ? 'Read' : 'Sent',
      child: Icon(Icons.done_all_rounded,
          size: 16,
          color: read
              ? const Color(0xFF38BDF8)
              : Colors.white.withValues(alpha: .7)));
}

/// "Liked your photo" / "Liked your answer to …" for an incoming like.
String _likedWhat(SentLike? note) => switch (note?.target) {
      null => 'Liked your answer to “My ideal Sunday”',
      'photo' || 'profile' => 'Liked your photo',
      'soundtrack' => 'Liked your soundtrack',
      'message' => 'Sent you a message',
      final t => 'Liked your answer to “$t”',
    };

/// The comment a real member sent with their like, or the demo line.
String? _likeQuote(PreviewStore store, Person p) {
  final note = store.likeNotes[p.id];
  if (note != null) return note.comment.isEmpty ? null : note.comment;
  return p.remote
      ? null
      : 'I know just the place. Coffee and a bookstore sounds like a pretty perfect start.';
}

/// The "Sample profile" label on admin-made bot profiles (hidden in UI).
class SampleBadge extends StatelessWidget {
  const SampleBadge({super.key, this.onPhoto = false});

  /// Over a photo it's a dark glass pill; elsewhere a tinted chip.
  final bool onPhoto;
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Explains a sample profile at the top of its details page (hidden in UI).
class SampleNotice extends StatelessWidget {
  const SampleNotice({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
