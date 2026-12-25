import 'package:flutter/material.dart';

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
    this.backgroundColor = const Color(0xE61B1922),
    this.accentColor = const Color(0xFF7C5CFF),
    this.expandLabel = 'Show toolbar',
    this.collapseLabel = 'Hide toolbar',
  });

  static const double collapsedWidth = 48;
  static const double collapsedHeight = 30;
  static const double expandedWidth = 60;
  static const double gripHeight = 30;
  static const double actionHeight = 52;
  static const double expandedBottomPadding = 6;

  final CapsuleSidebarEdge edge;
  final bool expanded;
  final List<CapsuleSidebarAction> actions;
  final VoidCallback onToggle;
  final Color backgroundColor;
  final Color accentColor;
  final String expandLabel;
  final String collapseLabel;

  double get _expandedHeight =>
      gripHeight + actions.length * actionHeight + expandedBottomPadding;

  Key get _rootKey => ValueKey('capsule-sidebar-${edge.name}');

  Key get _handleKey => ValueKey('capsule-sidebar-${edge.name}-handle');

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(expandedWidth / 2);
    return AnimatedContainer(
      key: _rootKey,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: expanded ? expandedWidth : collapsedWidth,
      height: expanded ? _expandedHeight : collapsedHeight,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: radius,
        border: Border.all(
          color: Colors.white.withOpacity(0.14),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.32),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 140),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: expanded
                ? OverflowBox(
                    key: ValueKey('capsule-sidebar-${edge.name}-expanded'),
                    alignment: Alignment.topCenter,
                    minHeight: _expandedHeight,
                    maxHeight: _expandedHeight,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildHandle(expanded: true),
                        for (final action in actions)
                          Builder(
                            builder: (context) {
                              final captionText =
                                  (action.caption ?? action.label).trim();
                              return SizedBox(
                                width: expandedWidth,
                                height: actionHeight,
                                child: IconButton(
                                  tooltip: action.label,
                                  onPressed: action.onPressed,
                                  padding: EdgeInsets.zero,
                                  iconSize: 20,
                                  color: action.foregroundColor ?? Colors.white,
                                  splashRadius: 26,
                                  icon: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    width: 50,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: action.selected
                                          ? accentColor.withOpacity(0.26)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(14),
                                      border: action.selected
                                          ? Border.all(
                                              color:
                                                  accentColor.withOpacity(0.85),
                                            )
                                          : null,
                                    ),
                                    child: Center(
                                      child: captionText.isEmpty
                                          ? Icon(action.icon)
                                          : Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(action.icon, size: 19),
                                                const SizedBox(height: 2),
                                                SizedBox(
                                                  width: 44,
                                                  height: 12,
                                                  child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Text(
                                                      captionText,
                                                      maxLines: 1,
                                                      style: TextStyle(
                                                        fontSize: 9.5,
                                                        height: 1.05,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: action
                                                                .foregroundColor ??
                                                            Colors.white
                                                                .withOpacity(
                                                                    0.92),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  )
                : _buildHandle(expanded: false),
          ),
        ),
      ),
    );
  }

  Widget _buildHandle({required bool expanded}) {
    return Semantics(
      button: true,
      label: expanded ? collapseLabel : expandLabel,
      child: InkWell(
        key: _handleKey,
        onTap: onToggle,
        borderRadius: BorderRadius.circular(expandedWidth / 2),
        child: SizedBox(
          width: expanded ? expandedWidth : collapsedWidth,
          height: gripHeight,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: expanded ? 18 : 20,
              height: 3,
              decoration: BoxDecoration(
                color: expanded ? accentColor : Colors.white.withOpacity(0.92),
                borderRadius: BorderRadius.circular(2),
              ),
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
    this.expandLabel = 'Show toolbar',
    this.collapseLabel = 'Hide toolbar',
    this.backgroundColor = const Color(0xE61B1922),
    this.accentColor = const Color(0xFF7C5CFF),
  });

  final bool visible;
  final List<CapsuleSidebarAction> leftActions;
  final List<CapsuleSidebarAction> rightActions;
  final String expandLabel;
  final String collapseLabel;
  final Color backgroundColor;
  final Color accentColor;

  @override
  State<CapsuleSidebarLayer> createState() => _CapsuleSidebarLayerState();
}

class _CapsuleSidebarLayerState extends State<CapsuleSidebarLayer> {
  CapsuleSidebarEdge? _openEdge;

  @override
  void didUpdateWidget(covariant CapsuleSidebarLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.visible) {
      _openEdge = null;
    }
  }

  void _toggle(CapsuleSidebarEdge edge) {
    setState(() {
      _openEdge = _openEdge == edge ? null : edge;
    });
  }

  void _close() {
    if (_openEdge == null) return;
    setState(() => _openEdge = null);
  }

  void _runAction(VoidCallback action) {
    _close();
    action();
  }

  List<CapsuleSidebarAction> _withAutoClose(
      List<CapsuleSidebarAction> actions) {
    return [
      for (final action in actions)
        CapsuleSidebarAction(
          icon: action.icon,
          label: action.label,
          foregroundColor: action.foregroundColor,
          caption: action.caption,
          selected: action.selected,
          onPressed: () => _runAction(action.onPressed),
        ),
    ];
  }

  Widget _buildSidebar(CapsuleSidebarEdge edge) {
    return CapsuleEdgeSidebar(
      edge: edge,
      expanded: _openEdge == edge,
      actions: _withAutoClose(
        edge == CapsuleSidebarEdge.left
            ? widget.leftActions
            : widget.rightActions,
      ),
      onToggle: () => _toggle(edge),
      backgroundColor: widget.backgroundColor,
      accentColor: widget.accentColor,
      expandLabel: widget.expandLabel,
      collapseLabel: widget.collapseLabel,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();
    return Stack(
      key: const ValueKey('capsule-sidebar-layer'),
      children: [
        if (_openEdge != null)
          Positioned.fill(
            child: Listener(
              key: const ValueKey('capsule-sidebar-dismiss-layer'),
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) => _close(),
            ),
          ),
        Positioned(
          left: 6,
          top: 0,
          bottom: 0,
          child: Center(child: _buildSidebar(CapsuleSidebarEdge.left)),
        ),
        Positioned(
          right: 6,
          top: 0,
          bottom: 0,
          child: Center(child: _buildSidebar(CapsuleSidebarEdge.right)),
        ),
      ],
    );
  }
}
