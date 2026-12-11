import 'package:flutter/material.dart';

/// Android-style floating bubble: drag freely, release near an edge to dock
/// half off-screen (peek), then drag or tap the visible half to pull it out.
class PeekableFab extends StatefulWidget {
  const PeekableFab({
    super.key,
    required this.onPressed,
    required this.child,
    this.backgroundColor,
    this.size = 56,
    /// How much of the bubble stays on-screen when peeked (~half looks best).
    this.peekFraction = 0.48,
    this.margin = 12,
    /// Distance from screen edge that triggers peek-dock on release.
    this.edgeSnapDistance = 72,
  });

  final VoidCallback onPressed;
  final Widget child;
  final Color? backgroundColor;
  final double size;
  final double peekFraction;
  final double margin;
  final double edgeSnapDistance;

  @override
  State<PeekableFab> createState() => _PeekableFabState();
}

class _PeekableFabState extends State<PeekableFab>
    with SingleTickerProviderStateMixin {
  Offset? _offset;
  bool _peeked = false;
  bool _dragging = false;
  late final AnimationController _anim;

  double get _peekVisible => widget.size * widget.peekFraction;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Size _screen(BuildContext context) => MediaQuery.sizeOf(context);

  EdgeInsets _pad(BuildContext context) => MediaQuery.paddingOf(context);

  Offset _defaultOffset(BuildContext context) {
    final size = _screen(context);
    final pad = _pad(context);
    return Offset(
      size.width - widget.size - widget.margin - pad.right,
      size.height - widget.size - widget.margin - pad.bottom - 72,
    );
  }

  Offset get _pos => _offset ?? _defaultOffset(context);

  bool get _dockLeft {
    final size = _screen(context);
    return _pos.dx + widget.size / 2 < size.width / 2;
  }

  double _minY(BuildContext context) => _pad(context).top + widget.margin;

  double _maxY(BuildContext context) =>
      _screen(context).height -
      widget.size -
      _pad(context).bottom -
      widget.margin;

  Offset _fullDock(bool left, double y, BuildContext context) {
    final size = _screen(context);
    final pad = _pad(context);
    final clampedY = y.clamp(_minY(context), _maxY(context));
    if (left) {
      return Offset(pad.left + widget.margin, clampedY);
    }
    return Offset(
      size.width - widget.size - pad.right - widget.margin,
      clampedY,
    );
  }

  /// Half the bubble hangs off the edge (like the circled icons in the screenshot).
  Offset _peekDock(bool left, double y, BuildContext context) {
    final size = _screen(context);
    final clampedY = y.clamp(_minY(context), _maxY(context));
    if (left) {
      return Offset(-(widget.size - _peekVisible), clampedY);
    }
    return Offset(size.width - _peekVisible, clampedY);
  }

  Future<void> _animateTo(Offset target) async {
    final start = _pos;
    _anim.reset();
    void tick() {
      if (!mounted) return;
      setState(() {
        _offset = Offset.lerp(
          start,
          target,
          Curves.easeOutCubic.transform(_anim.value),
        );
      });
    }

    _anim.addListener(tick);
    await _anim.forward();
    _anim.removeListener(tick);
    if (mounted) setState(() => _offset = target);
  }

  void _onPanStart(DragStartDetails _) {
    setState(() {
      _dragging = true;
      // While dragging, treat as fully revealed for smoother feel.
      _peeked = false;
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      final next = (_offset ?? _defaultOffset(context)) + details.delta;
      final size = _screen(context);
      final pad = _pad(context);
      _offset = Offset(
        next.dx.clamp(-(widget.size - 8), size.width - 8),
        next.dy.clamp(pad.top, size.height - widget.size - pad.bottom),
      );
    });
  }

  Future<void> _onPanEnd(DragEndDetails details) async {
    setState(() => _dragging = false);
    final size = _screen(context);
    final current = _pos;
    final centerX = current.dx + widget.size / 2;
    final left = centerX < size.width / 2;
    final vx = details.velocity.pixelsPerSecond.dx;

    final nearLeft = current.dx <= widget.edgeSnapDistance;
    final nearRight = current.dx >= size.width - widget.size - widget.edgeSnapDistance;
    final flungLeft = vx < -400;
    final flungRight = vx > 400;
    final mostlyOff = left
        ? current.dx < widget.size * 0.25
        : current.dx > size.width - widget.size * 0.75;

    final shouldPeek =
        nearLeft || nearRight || flungLeft || flungRight || mostlyOff;

    if (shouldPeek) {
      final peekLeft = flungLeft
          ? true
          : flungRight
              ? false
              : left;
      setState(() => _peeked = true);
      await _animateTo(_peekDock(peekLeft, current.dy, context));
      return;
    }

    // Released mid-screen → snap fully visible to nearest side.
    setState(() => _peeked = false);
    await _animateTo(_fullDock(left, current.dy, context));
  }

  Future<void> _onTap() async {
    if (_peeked) {
      // Pull bubble fully onto the screen first.
      final left = _dockLeft;
      setState(() => _peeked = false);
      await _animateTo(_fullDock(left, _pos.dy, context));
      return;
    }
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final pos = _pos;
    final left = _dockLeft;
    final color = widget.backgroundColor ??
        Theme.of(context).colorScheme.primary;

    // Soft translucent pill when peeked (matches edge-bubble look).
    final bg = _peeked ? color.withValues(alpha: 0.88) : color;

    final shape = _peeked
        ? RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
              topLeft: left ? Radius.zero : const Radius.circular(18),
              bottomLeft: left ? Radius.zero : const Radius.circular(18),
              topRight: left ? const Radius.circular(18) : Radius.zero,
              bottomRight: left ? const Radius.circular(18) : Radius.zero,
            ),
          )
        : const CircleBorder();

    return Positioned(
      left: pos.dx,
      top: pos.dy,
      child: GestureDetector(
        onPanStart: _onPanStart,
        onPanUpdate: _onPanUpdate,
        onPanEnd: _onPanEnd,
        onTap: _onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: Duration(milliseconds: _dragging ? 0 : 180),
          curve: Curves.easeOut,
          width: widget.size,
          height: widget.size,
          decoration: ShapeDecoration(
            color: bg,
            shape: shape,
            shadows: [
              BoxShadow(
                color: Colors.black.withValues(alpha: _peeked ? 0.25 : 0.35),
                blurRadius: _peeked ? 8 : 12,
                offset: Offset(_peeked ? (left ? 2 : -2) : 0, 3),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Center(
            child: IconTheme(
              data: const IconThemeData(color: Colors.white, size: 26),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
