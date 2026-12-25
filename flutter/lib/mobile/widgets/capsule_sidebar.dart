import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum CapsuleSidebarEdge { left, right }

@immutable
class CapsuleSidebarAction {
  const CapsuleSidebarAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.foregroundColor,
    this.caption,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color? foregroundColor;
  final String? caption;
  final bool selected;
}

class CapsuleEdgeSidebar extends StatelessWidget {
  const CapsuleEdgeSidebar({
    super.key,
    required this.edge,
    required this.expanded,
    required this.actions,
    required this.onToggle,
    this.dragging = false,
    this.maxHeight,
    this.longPressDuration = const Duration(milliseconds: 200),
    this.onActionTapOrigin,
    this.onLongPressStart,
    this.onLongPressMoveUpdate,
    this.onLongPressEnd,
    this.backgroundColor = const Color(0xE626262C),
    this.accentColor = const Color(0xFF7C5CFF),
    this.handleColor = const Color(0xCC9EA0A8),
    this.expandLabel = 'Show toolbar',
    this.collapseLabel = 'Hide toolbar',
  });

  /// 展开态与收起态统一宽度，避免点开时横向突兀跳宽
  static const double collapsedWidth = 54;
  static const double expandedWidth = 54;
  static const double collapsedHeight = 32;
  static const double gripHeight = 30;
  static const double actionHeight = 52;
  static const double expandedBottomPadding = 6;

  final CapsuleSidebarEdge edge;
  final bool expanded;
  final bool dragging;
  final double? maxHeight;
  final Duration longPressDuration;
  final List<CapsuleSidebarAction> actions;
  final VoidCallback onToggle;
  final ValueChanged<Offset>? onActionTapOrigin;
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureLongPressMoveUpdateCallback? onLongPressMoveUpdate;
  final GestureLongPressEndCallback? onLongPressEnd;
  final Color backgroundColor;
  final Color accentColor;
  final Color handleColor;
  final String expandLabel;
  final String collapseLabel;

  double get rawExpandedHeight =>
      gripHeight + actions.length * actionHeight + expandedBottomPadding + 2.0;

  double get effectiveExpandedHeight {
    final cap = maxHeight;
    if (cap == null || !cap.isFinite) return rawExpandedHeight;
    return rawExpandedHeight.clamp(collapsedHeight, cap).toDouble();
  }

  Key get _rootKey => ValueKey('capsule-sidebar-${edge.name}');

  Key get _handleKey => ValueKey('capsule-sidebar-${edge.name}-handle');

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    final targetHeight =
        expanded ? effectiveExpandedHeight : collapsedHeight;

    return AnimatedContainer(
      key: _rootKey,
      duration: dragging
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: expandedWidth,
      height: targetHeight,
      decoration: BoxDecoration(
        color: dragging ? const Color(0xF0383842) : backgroundColor,
        borderRadius: radius,
        border: Border.all(
          color: dragging
              ? accentColor.withOpacity(0.9)
              : Colors.white.withOpacity(0.16),
          width: dragging ? 1.3 : 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(dragging ? 0.45 : 0.30),
            blurRadius: dragging ? 14 : 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: Column(
            key: expanded
                ? ValueKey('capsule-sidebar-${edge.name}-expanded')
                : ValueKey('capsule-sidebar-${edge.name}-collapsed'),
            mainAxisSize: MainAxisSize.max,
            children: [
              _buildHandle(expanded: expanded),
              Expanded(
                child: ClipRect(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    opacity: expanded ? 1.0 : 0.0,
                    child: IgnorePointer(
                      ignoring: !expanded,
                      child: SingleChildScrollView(
                        physics: expanded
                            ? const ClampingScrollPhysics()
                            : const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(
                          bottom: expandedBottomPadding,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final action in actions)
                              _buildActionItem(action),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionItem(CapsuleSidebarAction action) {
    final captionText = (action.caption ?? action.label).trim();
    return SizedBox(
      width: expandedWidth,
      height: actionHeight,
      child: Builder(
        builder: (itemContext) => IconButton(
          tooltip: action.label,
          onPressed: () {
            final box = itemContext.findRenderObject() as RenderBox?;
            if (box != null && box.hasSize) {
              final center =
                  box.localToGlobal(box.size.center(Offset.zero));
              onActionTapOrigin?.call(center);
            }
            action.onPressed();
          },
          padding: EdgeInsets.zero,
          iconSize: 20,
          color: action.foregroundColor ?? Colors.white,
          splashRadius: 24,
          icon: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 46,
            height: 45,
            decoration: BoxDecoration(
              color: action.selected
                  ? accentColor.withOpacity(0.26)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
              border: action.selected
                  ? Border.all(
                      color: accentColor.withOpacity(0.85),
                    )
                  : null,
            ),
            child: Center(
              child: captionText.isEmpty
                  ? Icon(action.icon)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(action.icon, size: 19.5),
                        const SizedBox(height: 3),
                        SizedBox(
                          width: 44,
                          height: 13,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              captionText,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 10.2,
                                height: 1.1,
                                fontWeight: FontWeight.w600,
                                color: action.foregroundColor ??
                                    Colors.white.withOpacity(0.95),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHandle({required bool expanded}) {
    final barColor = dragging
        ? Colors.white.withOpacity(0.95)
        : (expanded ? accentColor.withOpacity(0.92) : handleColor);

    final gestures = <Type, GestureRecognizerFactory>{
      TapGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
        () => TapGestureRecognizer(),
        (TapGestureRecognizer instance) {
          instance.onTap = onToggle;
        },
      ),
      if (onLongPressStart != null ||
          onLongPressMoveUpdate != null ||
          onLongPressEnd != null)
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(duration: longPressDuration),
          (LongPressGestureRecognizer instance) {
            instance.onLongPressStart = onLongPressStart;
            instance.onLongPressMoveUpdate = onLongPressMoveUpdate;
            instance.onLongPressEnd = onLongPressEnd;
          },
        ),
    };

    return Semantics(
      button: true,
      label: expanded ? collapseLabel : expandLabel,
      child: RawGestureDetector(
        key: _handleKey,
        behavior: HitTestBehavior.opaque,
        gestures: gestures,
        child: SizedBox(
          width: expandedWidth,
          height: gripHeight - 2,
          child: Center(
            child: Column(
              key: ValueKey('capsule-sidebar-${edge.name}-triple-bars'),
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: expanded ? 20.0 : 18.0,
                    height: 2.1,
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  if (i < 2) const SizedBox(height: 3.4),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CapsuleSidebarLayer extends StatefulWidget {
  const CapsuleSidebarLayer({
    super.key,
    required this.visible,
    required this.leftActions,
    required this.rightActions,
    this.leftYFraction = 0.5,
    this.rightYFraction = 0.5,
    this.longPressDuration = const Duration(milliseconds: 200),
    this.onPositionChanged,
    this.onActionTapOrigin,
    this.onActionTapEdge,
    this.onDirectHandleTap,
    this.expandLabel = 'Show toolbar',
    this.collapseLabel = 'Hide toolbar',
    this.backgroundColor = const Color(0xE626262C),
    this.accentColor = const Color(0xFF7C5CFF),
    this.handleColor = const Color(0xCC9EA0A8),
  });

  final bool visible;
  final List<CapsuleSidebarAction> leftActions;
  final List<CapsuleSidebarAction> rightActions;
  final double leftYFraction;
  final double rightYFraction;
  final Duration longPressDuration;
  final void Function(CapsuleSidebarEdge edge, double yFraction)?
      onPositionChanged;
  final ValueChanged<Offset>? onActionTapOrigin;
  final ValueChanged<CapsuleSidebarEdge>? onActionTapEdge;
  /// 若某侧边栏配置了直达回调（例如右侧轻点三条杠直接滑出控制面板），
  /// 短按把手时直接触发该回调而不先展开二级菜单；长按上下拖动依然照常生效。
  final ValueChanged<CapsuleSidebarEdge>? onDirectHandleTap;
  final String expandLabel;
  final String collapseLabel;
  final Color backgroundColor;
  final Color accentColor;
  final Color handleColor;

  @override
  State<CapsuleSidebarLayer> createState() => _CapsuleSidebarLayerState();
}

class _CapsuleSidebarLayerState extends State<CapsuleSidebarLayer> {
  static const double _verticalPadding = 8.0;

  /// 左右两侧独立展开，允许同时打开
  final Set<CapsuleSidebarEdge> _openEdges = {};
  CapsuleSidebarEdge? _draggingEdge;
  late double _leftYFraction;
  late double _rightYFraction;
  double _dragStartFraction = 0.5;

  @override
  void initState() {
    super.initState();
    _leftYFraction = widget.leftYFraction.clamp(0.0, 1.0).toDouble();
    _rightYFraction = widget.rightYFraction.clamp(0.0, 1.0).toDouble();
  }

  @override
  void didUpdateWidget(covariant CapsuleSidebarLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.visible) {
      _openEdges.clear();
      _draggingEdge = null;
    }
    if (_draggingEdge != CapsuleSidebarEdge.left &&
        oldWidget.leftYFraction != widget.leftYFraction) {
      _leftYFraction = widget.leftYFraction.clamp(0.0, 1.0).toDouble();
    }
    if (_draggingEdge != CapsuleSidebarEdge.right &&
        oldWidget.rightYFraction != widget.rightYFraction) {
      _rightYFraction = widget.rightYFraction.clamp(0.0, 1.0).toDouble();
    }
  }

  double _fractionFor(CapsuleSidebarEdge edge) =>
      edge == CapsuleSidebarEdge.left ? _leftYFraction : _rightYFraction;

  void _setFraction(CapsuleSidebarEdge edge, double fraction) {
    final clamped = fraction.clamp(0.0, 1.0).toDouble();
    if (edge == CapsuleSidebarEdge.left) {
      _leftYFraction = clamped;
    } else {
      _rightYFraction = clamped;
    }
  }

  void _toggle(CapsuleSidebarEdge edge) {
    if (_draggingEdge != null) return;
    if (edge == CapsuleSidebarEdge.right && widget.onDirectHandleTap != null) {
      _closeAll();
      widget.onDirectHandleTap!(edge);
      return;
    }
    setState(() {
      if (!_openEdges.remove(edge)) {
        _openEdges.add(edge);
      }
    });
  }

  void _closeEdge(CapsuleSidebarEdge edge) {
    if (!_openEdges.contains(edge)) return;
    setState(() => _openEdges.remove(edge));
  }

  void _closeAll() {
    if (_openEdges.isEmpty) return;
    setState(() => _openEdges.clear());
  }

  void _runAction(CapsuleSidebarEdge edge, VoidCallback action) {
    _closeEdge(edge);
    action();
  }

  List<CapsuleSidebarAction> _withAutoClose(
    CapsuleSidebarEdge edge,
    List<CapsuleSidebarAction> actions,
  ) {
    return [
      for (final action in actions)
        CapsuleSidebarAction(
          icon: action.icon,
          label: action.label,
          foregroundColor: action.foregroundColor,
          caption: action.caption,
          selected: action.selected,
          onPressed: () => _runAction(edge, action.onPressed),
        ),
    ];
  }

  void _onLongPressStart(CapsuleSidebarEdge edge) {
    HapticFeedback.selectionClick();
    setState(() {
      _openEdges.remove(edge);
      _draggingEdge = edge;
      _dragStartFraction = _fractionFor(edge);
    });
  }

  void _onLongPressMoveUpdate(
    CapsuleSidebarEdge edge,
    LongPressMoveUpdateDetails details,
    double travel,
  ) {
    if (_draggingEdge != edge || travel <= 0) return;
    final nextFraction =
        (_dragStartFraction + details.offsetFromOrigin.dy / travel)
            .clamp(0.0, 1.0)
            .toDouble();
    setState(() => _setFraction(edge, nextFraction));
  }

  void _onLongPressEnd(CapsuleSidebarEdge edge) {
    if (_draggingEdge != edge) return;
    final saved = _fractionFor(edge);
    setState(() => _draggingEdge = null);
    widget.onPositionChanged?.call(edge, saved);
  }

  double _computeTop({
    required double totalHeight,
    required double capsuleHeight,
    required double yFraction,
  }) {
    final maxTop = (totalHeight - _verticalPadding - capsuleHeight)
        .clamp(_verticalPadding, double.infinity)
        .toDouble();
    final minTop = _verticalPadding;
    final rawTop = minTop + (maxTop - minTop) * yFraction;
    return rawTop.clamp(minTop, maxTop).toDouble();
  }

  Widget _buildPositionedSidebar({
    required CapsuleSidebarEdge edge,
    required List<CapsuleSidebarAction> actions,
    required double maxHeight,
  }) {
    final isExpanded = _openEdges.contains(edge);
    final isDragging = _draggingEdge == edge;
    final availableForCapsule =
        (maxHeight - _verticalPadding * 2).clamp(32.0, double.infinity);
    final travel = (availableForCapsule - CapsuleEdgeSidebar.collapsedHeight)
        .clamp(0.0, double.infinity)
        .toDouble();

    final rawExpandedHeight = CapsuleEdgeSidebar.gripHeight +
        actions.length * CapsuleEdgeSidebar.actionHeight +
        CapsuleEdgeSidebar.expandedBottomPadding +
        2.0;
    final effectiveHeight = isExpanded
        ? rawExpandedHeight
            .clamp(CapsuleEdgeSidebar.collapsedHeight, availableForCapsule)
            .toDouble()
        : CapsuleEdgeSidebar.collapsedHeight;

    final top = _computeTop(
      totalHeight: maxHeight,
      capsuleHeight: effectiveHeight,
      yFraction: _fractionFor(edge),
    );

    return AnimatedPositioned(
      duration: isDragging
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      left: edge == CapsuleSidebarEdge.left ? 6 : null,
      right: edge == CapsuleSidebarEdge.right ? 6 : null,
      top: top,
      child: CapsuleEdgeSidebar(
        edge: edge,
        expanded: isExpanded,
        dragging: isDragging,
        maxHeight: availableForCapsule,
        longPressDuration: widget.longPressDuration,
        actions: _withAutoClose(edge, actions),
        onToggle: () => _toggle(edge),
        onActionTapOrigin: (origin) {
          widget.onActionTapEdge?.call(edge);
          widget.onActionTapOrigin?.call(origin);
        },
        onLongPressStart: (_) => _onLongPressStart(edge),
        onLongPressMoveUpdate: (details) =>
            _onLongPressMoveUpdate(edge, details, travel),
        onLongPressEnd: (_) => _onLongPressEnd(edge),
        backgroundColor: widget.backgroundColor,
        accentColor: widget.accentColor,
        handleColor: widget.handleColor,
        expandLabel: widget.expandLabel,
        collapseLabel: widget.collapseLabel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxHeight = constraints.maxHeight;
        return SizedBox.expand(
          child: Stack(
            key: const ValueKey('capsule-sidebar-layer'),
            children: [
              if (_openEdges.isNotEmpty)
                Positioned.fill(
                  child: Listener(
                    key: const ValueKey('capsule-sidebar-dismiss-layer'),
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: (_) => _closeAll(),
                  ),
                ),
              if (widget.leftActions.isNotEmpty)
                _buildPositionedSidebar(
                  edge: CapsuleSidebarEdge.left,
                  actions: widget.leftActions,
                  maxHeight: maxHeight,
                ),
              if (widget.rightActions.isNotEmpty ||
                  widget.onDirectHandleTap != null)
                _buildPositionedSidebar(
                  edge: CapsuleSidebarEdge.right,
                  actions: widget.rightActions,
                  maxHeight: maxHeight,
                ),
            ],
          ),
        );
      },
    );
  }
}
