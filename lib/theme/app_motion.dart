import 'package:flutter/material.dart';

/// Motion tokens and the handful of primitives every animated part of the app
/// is built from.
///
/// The app is one Navigator route driven by a flat `state.screen` switch, so
/// none of Flutter's built-in route transitions apply — every piece of motion
/// here is explicit. Keeping the durations and curves in one place is what
/// stops thirty screens from each inventing their own timing.
class AppDurations {
  AppDurations._();

  /// Press feedback. Short enough to read as a response, not an animation.
  static const press = Duration(milliseconds: 90);

  /// Small in-place swaps: a label changing, a spinner appearing.
  static const fast = Duration(milliseconds: 160);

  /// The default for state changes on an element already on screen.
  static const base = Duration(milliseconds: 220);

  /// Screen-to-screen. The outgoing half runs at [base] so a back press feels
  /// quicker than the push that preceded it, which is what makes navigation
  /// read as a stack rather than a slideshow.
  static const screen = Duration(milliseconds: 280);

  /// Sheets travel further than anything else, so they take longer.
  static const sheet = Duration(milliseconds: 280);

  /// Content entering for the first time (list rows, cards, banners).
  static const entrance = Duration(milliseconds: 320);

  /// Gap between consecutive items in a staggered list.
  static const stagger = Duration(milliseconds: 38);

  /// Past this many items the stagger stops accumulating — an eleventh row
  /// waiting half a second to appear reads as lag, not choreography.
  static const maxStaggerSteps = 10;
}

class AppCurves {
  AppCurves._();

  /// Things arriving: fast out of the gate, settling gently.
  static const enter = Curves.easeOutCubic;

  /// Things leaving: they should get out of the way quickly.
  static const exit = Curves.easeInCubic;

  /// Symmetric changes on an element that stays put (colour, size, position).
  static const standard = Curves.easeInOutCubic;
}

/// Total time [EntranceIn] takes for the item at [index], stagger included.
Duration staggeredDelay(int index) =>
    AppDurations.stagger * index.clamp(0, AppDurations.maxStaggerSteps);

/// Fade-and-rise entrance, played once when the widget is first built.
///
/// The delay is folded into the animation as an [Interval] rather than run off
/// a [Timer], so a widget test that pumps a fixed number of frames never trips
/// over a pending timer at teardown.
class EntranceIn extends StatefulWidget {
  const EntranceIn({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 14,
    this.duration = AppDurations.entrance,
    this.enabled = true,
  });

  final Widget child;

  /// Position in a list — drives the stagger. Leave at 0 for a lone element.
  final int index;

  /// How far below its resting place the child starts, in logical pixels.
  final double offset;

  final Duration duration;

  /// Set false to opt an item out without changing the widget tree shape.
  final bool enabled;

  @override
  State<EntranceIn> createState() => _EntranceInState();
}

class _EntranceInState extends State<EntranceIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _t;

  @override
  void initState() {
    super.initState();
    final delay = staggeredDelay(widget.index);
    final total = widget.duration + delay;
    _controller = AnimationController(vsync: this, duration: total);
    // The delay lives inside the curve: the first slice of the timeline is
    // held at zero, then the real easing plays out over the rest.
    final start = total.inMicroseconds == 0
        ? 0.0
        : delay.inMicroseconds / total.inMicroseconds;
    _t = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, 1, curve: AppCurves.enter),
    );
    if (widget.enabled) {
      _controller.forward();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _t.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return AnimatedBuilder(
      animation: _t,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, widget.offset * (1 - _t.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Wraps [children] so each one rises into place a beat after the one above it.
List<Widget> staggered(List<Widget> children, {int from = 0}) => [
  for (final (i, child) in children.indexed)
    EntranceIn(index: from + i, child: child),
];

/// Scales its child down slightly while a finger is on it.
///
/// Uses a [Listener] rather than a [GestureDetector] on purpose: these wrap
/// widgets that already have their own `InkWell`, and a second tap recognizer
/// would lose the gesture arena to the inner one and immediately cancel —
/// which shows up as a flicker on every press. A raw pointer listener has no
/// arena to lose.
class TapScale extends StatefulWidget {
  const TapScale({
    super.key,
    required this.child,
    this.scale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final double scale;
  final bool enabled;

  @override
  State<TapScale> createState() => _TapScaleState();
}

class _TapScaleState extends State<TapScale> {
  bool _down = false;
  Offset _origin = Offset.zero;

  void _release() {
    if (_down) setState(() => _down = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      behavior: HitTestBehavior.deferToChild,
      onPointerDown: (e) {
        _origin = e.position;
        setState(() => _down = true);
      },
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      // A press that turns into a scroll should let go of the button, the same
      // way the ink splash does.
      onPointerMove: (e) {
        if (_down && (e.position - _origin).distance > 12) _release();
      },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: AppDurations.press,
        curve: AppCurves.standard,
        child: widget.child,
      ),
    );
  }
}

/// Animates a child in when it appears and out when it goes away.
///
/// [AnimatedSwitcher] cannot do this on its own: it needs both children in the
/// tree, and the things this replaces (a sheet, a toast) are built from state
/// that is already null by the time they should be leaving. This keeps the
/// last child alive for exactly as long as the exit takes.
class AnimatedPresence extends StatefulWidget {
  const AnimatedPresence({
    super.key,
    required this.child,
    required this.transitionBuilder,
    this.duration = AppDurations.base,
    this.reverseDuration,
  });

  /// The thing to show, or null to play it out.
  final Widget? child;

  /// Given an animation running 0 → 1 on entry and 1 → 0 on exit.
  final Widget Function(
    BuildContext context,
    Animation<double> animation,
    Widget child,
  )
  transitionBuilder;

  final Duration duration;
  final Duration? reverseDuration;

  @override
  State<AnimatedPresence> createState() => _AnimatedPresenceState();
}

class _AnimatedPresenceState extends State<AnimatedPresence>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  /// Held so the outgoing child still has something to render.
  Widget? _outgoing;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      reverseDuration: widget.reverseDuration ?? widget.duration,
      // Something visible on the very first build was already there as far as
      // the user is concerned — restored session, restored screen — so it
      // should not slide in.
      value: widget.child != null ? 1 : 0,
    );
    _outgoing = widget.child;
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && mounted) {
        setState(() => _outgoing = null);
      }
    });
  }

  @override
  void didUpdateWidget(AnimatedPresence oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.child != null) {
      _outgoing = widget.child;
      _controller.forward();
    } else if (oldWidget.child != null) {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child ?? _outgoing;
    if (child == null) return const SizedBox.shrink();
    return widget.transitionBuilder(context, _controller, child);
  }
}

/// Scrim + slide-up presentation for the app's bottom sheets.
class BottomSheetPresence extends StatelessWidget {
  const BottomSheetPresence({
    super.key,
    required this.child,
    required this.onDismiss,
    this.dismissible = true,
  });

  /// The sheet panel, or null when nothing is open.
  final Widget? child;
  final VoidCallback onDismiss;

  /// False while the sheet is mid-write — tapping the scrim then would throw
  /// away a save that is already in flight.
  final bool dismissible;

  @override
  Widget build(BuildContext context) {
    return AnimatedPresence(
      duration: AppDurations.sheet,
      reverseDuration: AppDurations.base,
      transitionBuilder: (context, animation, panel) {
        final eased = animation.drive(CurveTween(curve: AppCurves.standard));
        return Stack(
          children: [
            Positioned.fill(
              child: FadeTransition(
                opacity: eased,
                child: GestureDetector(
                  onTap: dismissible ? onDismiss : null,
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.42),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SlideTransition(
                position: eased.drive(
                  Tween(begin: const Offset(0, 1), end: Offset.zero),
                ),
                child: panel,
              ),
            ),
          ],
        );
      },
      child: child,
    );
  }
}

/// Direction the app is travelling, which is what decides how a screen enters.
enum NavDirection {
  /// Deeper into a flow — the new screen comes in from the trailing edge.
  forward,

  /// Back out of one — the reverse.
  backward,

  /// A tab hop or a root swap. Siblings, not a stack, so they fade through
  /// each other rather than sliding.
  lateral;

  static NavDirection fromSign(int sign) => switch (sign) {
    > 0 => NavDirection.forward,
    < 0 => NavDirection.backward,
    _ => NavDirection.lateral,
  };
}

/// Cross-fades and slides between whole screens as `state.screen` changes.
class ScreenTransition extends StatelessWidget {
  const ScreenTransition({
    super.key,
    required this.screenId,
    required this.direction,
    required this.child,
  });

  /// Changing this is what triggers the transition.
  final String screenId;
  final NavDirection direction;
  final Widget child;

  /// How far the incoming screen travels, as a fraction of its own width.
  static const _slideIn = 0.07;

  /// The outgoing one moves less: it is being covered, not thrown out.
  static const _slideOut = 0.045;

  @override
  Widget build(BuildContext context) {
    final dir = switch (direction) {
      NavDirection.forward => 1.0,
      NavDirection.backward => -1.0,
      NavDirection.lateral => 0.0,
    };
    final lateral = direction == NavDirection.lateral;

    return AnimatedSwitcher(
      duration: AppDurations.screen,
      reverseDuration: AppDurations.base,
      // The curves are applied per-half inside the builders below, so the
      // switcher itself must hand over an unshaped animation.
      switchInCurve: Curves.linear,
      switchOutCurve: Curves.linear,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      transitionBuilder: (child, animation) => DualTransitionBuilder(
        animation: animation,
        forwardBuilder: (context, anim, child) {
          final eased = anim.drive(CurveTween(curve: AppCurves.enter));
          return FadeTransition(
            opacity: eased,
            child: SlideTransition(
              position: eased.drive(
                Tween(begin: Offset(_slideIn * dir, 0), end: Offset.zero),
              ),
              child: lateral
                  ? ScaleTransition(
                      scale: eased.drive(Tween(begin: 0.98, end: 1.0)),
                      child: child,
                    )
                  : child,
            ),
          );
        },
        reverseBuilder: (context, anim, child) {
          final eased = anim.drive(CurveTween(curve: AppCurves.exit));
          return FadeTransition(
            opacity: eased.drive(Tween(begin: 1.0, end: 0.0)),
            child: SlideTransition(
              position: eased.drive(
                Tween(begin: Offset.zero, end: Offset(-_slideOut * dir, 0)),
              ),
              child: child,
            ),
          );
        },
        child: child,
      ),
      child: KeyedSubtree(key: ValueKey(screenId), child: child),
    );
  }
}
