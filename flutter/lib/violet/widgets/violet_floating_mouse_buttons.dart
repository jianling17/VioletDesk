import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';

/// 本地开关：触屏直控模式下是否启用多点触控（双指滚轮/缩放/右键），默认开启。
const String kKeyVioletTouchMultiTouch = 'violet-touch-multitouch';

/// 本地开关：鼠标指针模式下是否显示悬浮鼠标按键（左键/右键/中键/滚轮条），默认关闭。
const String kKeyVioletShowMouseButtons = 'violet-show-mouse-buttons';

/// 本地持久化键：4 个悬浮鼠标按键的归一化相对位置（横竖屏各自独立记忆，v2 为双手拇指弧区布局）。
const String kKeyVioletMouseButtonsLayout = 'violet-mouse-buttons-layout-v2';

enum VioletMouseButtonId { left, right, middle, wheel }

/// 归一化位置布局（双手拇指舒适弧区默认分布）：
/// - 左键 / 右键：左下弧区（便于左手按住左键、右手滑触控板协作拖拽）
/// - 中键 / 滚轮条：右侧偏中区域（便于右手拇指滚屏与点击中键）
@immutable
class VioletMouseButtonsLayout {
  const VioletMouseButtonsLayout({
    required this.positions,
  });

  factory VioletMouseButtonsLayout.defaults() {
    return const VioletMouseButtonsLayout(
      positions: {
        VioletMouseButtonId.left: Offset(0.14, 0.78),
        VioletMouseButtonId.right: Offset(0.24, 0.66),
        VioletMouseButtonId.middle: Offset(0.79, 0.66),
        VioletMouseButtonId.wheel: Offset(0.87, 0.50),
      },
    );
  }

  final Map<VioletMouseButtonId, Offset> positions;

  Offset positionOf(VioletMouseButtonId id) {
    return positions[id] ?? VioletMouseButtonsLayout.defaults().positions[id]!;
  }

  VioletMouseButtonsLayout withPosition(VioletMouseButtonId id, Offset pos) {
    final next = Map<VioletMouseButtonId, Offset>.from(positions);
    next[id] = Offset(
      pos.dx.clamp(0.05, 0.95).toDouble(),
      pos.dy.clamp(0.06, 0.94).toDouble(),
    );
    return VioletMouseButtonsLayout(positions: Map.unmodifiable(next));
  }

  Map<String, dynamic> toJson() => {
        for (final entry in positions.entries)
          entry.key.name: [entry.value.dx, entry.value.dy],
      };

  String encode() => jsonEncode(toJson());

  static VioletMouseButtonsLayout decode(String? raw) {
    final fallback = VioletMouseButtonsLayout.defaults();
    if (raw == null || raw.trim().isEmpty) return fallback;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return fallback;
      final out = Map<VioletMouseButtonId, Offset>.from(fallback.positions);
      for (final id in VioletMouseButtonId.values) {
        final pair = map[id.name];
        if (pair is List &&
            pair.length == 2 &&
            pair[0] is num &&
            pair[1] is num) {
          final dx = (pair[0] as num).toDouble();
          final dy = (pair[1] as num).toDouble();
          if (dx.isFinite && dy.isFinite) {
            out[id] = Offset(
              dx.clamp(0.05, 0.95).toDouble(),
              dy.clamp(0.06, 0.94).toDouble(),
            );
          }
        }
      }
      return VioletMouseButtonsLayout(positions: Map.unmodifiable(out));
    } catch (_) {
      return fallback;
    }
  }
}

class VioletMouseButtonsStore {
  static String _keyFor(Orientation orientation) {
    final suffix = orientation == Orientation.landscape ? 'landscape' : 'portrait';
    return '$kKeyVioletMouseButtonsLayout-$suffix';
  }

  static VioletMouseButtonsLayout load(Orientation orientation) {
    try {
      return VioletMouseButtonsLayout.decode(
        bind.mainGetLocalOption(key: _keyFor(orientation)),
      );
    } catch (_) {
      return VioletMouseButtonsLayout.defaults();
    }
  }

  static Future<void> save(
    Orientation orientation,
    VioletMouseButtonsLayout layout,
  ) async {
    try {
      await bind.mainSetLocalOption(
        key: _keyFor(orientation),
        value: layout.encode(),
      );
    } catch (error) {
      debugPrint('save mouse buttons layout failed: $error');
    }
  }
}

abstract class MouseButtonsInputSink {
  Future<void> buttonDown(MouseButtons button);
  Future<void> buttonUp(MouseButtons button);
  Future<void> scrollBy(int dx, int dy);
}

class FfiMouseButtonsInputSink implements MouseButtonsInputSink {
  FfiMouseButtonsInputSink(this.ffi);

  final FFI ffi;

  bool get _blocked => ffi.ffiModel.viewOnly || !ffi.inputModel.keyboardPerm;

  @override
  Future<void> buttonDown(MouseButtons button) async {
    if (_blocked) return;
    await ffi.cursorModel.syncCursorPosition();
    await ffi.inputModel.tapDown(button);
  }

  @override
  Future<void> buttonUp(MouseButtons button) async {
    if (_blocked) return;
    await ffi.inputModel.tapUp(button);
  }

  @override
  Future<void> scrollBy(int dx, int dy) async {
    if (_blocked || (dx == 0 && dy == 0)) return;
    await ffi.inputModel.scroll(dy, x: dx);
  }
}

/// 悬浮鼠标按键层（左键 / 右键 / 中键 / 垂直滑动滚轮条）：
/// - 单指按下按键即触发对应远端鼠标按键，松开释放（支持一手按住左键、一手滑触控板拖窗）
/// - 单指在按键上原地长按不动 450ms（无其他手指协助时）震动解锁拖动位置并自动记忆
/// - 编辑布局模式下可直接零延迟拖动 4 个控件，顶部提供「重置 / 完成」快捷条
class VioletFloatingMouseButtonsLayer extends StatefulWidget {
  const VioletFloatingMouseButtonsLayer({
    super.key,
    required this.visible,
    required this.sink,
    required this.layout,
    required this.onLayoutChanged,
    this.editMode = false,
    this.onResetLayout,
    this.onExitEditMode,
    this.longPressDragDelay = const Duration(milliseconds: 450),
    this.wheelStepPx = 12,
    this.accentColor = const Color(0xFF7C5CFF),
  });

  final bool visible;
  final MouseButtonsInputSink sink;
  final VioletMouseButtonsLayout layout;
  final ValueChanged<VioletMouseButtonsLayout> onLayoutChanged;
  final bool editMode;
  final VoidCallback? onResetLayout;
  final VoidCallback? onExitEditMode;
  final Duration longPressDragDelay;
  final double wheelStepPx;
  final Color accentColor;

  @override
  State<VioletFloatingMouseButtonsLayer> createState() =>
      _VioletFloatingMouseButtonsLayerState();
}

class _VioletFloatingMouseButtonsLayerState
    extends State<VioletFloatingMouseButtonsLayer> {
  static const double _circleSize = 52;
  static const double _middleSize = 50;
  static const double _wheelWidth = 38;
  static const double _wheelHeight = 96;

  final Set<int> _activePointers = {};
  final Set<VioletMouseButtonId> _pressedButtons = {};
  final Set<VioletMouseButtonId> _draggingButtons = {};
  late VioletMouseButtonsLayout _draftLayout;

  /// 当屏幕上同时有 >= 2 指时（例如一手按左键、另一手滑动触控板拖窗），取消长按拖位置检测。
  final ValueNotifier<int> _pointerCount = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _draftLayout = widget.layout;
  }

  @override
  void didUpdateWidget(covariant VioletFloatingMouseButtonsLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_draggingButtons.isEmpty && oldWidget.layout != widget.layout) {
      _draftLayout = widget.layout;
    }
    if (!widget.visible) {
      _pressedButtons.clear();
      _draggingButtons.clear();
    }
  }

  @override
  void dispose() {
    _pointerCount.dispose();
    super.dispose();
  }

  Size _sizeOf(VioletMouseButtonId id) {
    switch (id) {
      case VioletMouseButtonId.left:
      case VioletMouseButtonId.right:
        return const Size(_circleSize, _circleSize);
      case VioletMouseButtonId.middle:
        return const Size(_middleSize, _middleSize);
      case VioletMouseButtonId.wheel:
        return const Size(_wheelWidth, _wheelHeight);
    }
  }

  Offset _centerToTopLeft(
    VioletMouseButtonId id,
    Offset frac,
    Size area,
  ) {
    final sz = _sizeOf(id);
    final rawLeft = frac.dx * area.width - sz.width / 2;
    final rawTop = frac.dy * area.height - sz.height / 2;
    return Offset(
      rawLeft.clamp(6.0, (area.width - sz.width - 6.0).clamp(6.0, double.infinity)),
      rawTop.clamp(6.0, (area.height - sz.height - 6.0).clamp(6.0, double.infinity)),
    );
  }

  void _moveButton(VioletMouseButtonId id, Offset delta, Size area) {
    if (area.width <= 0 || area.height <= 0) return;
    final cur = _draftLayout.positionOf(id);
    final nextFrac = Offset(
      (cur.dx + delta.dx / area.width).clamp(0.05, 0.95).toDouble(),
      (cur.dy + delta.dy / area.height).clamp(0.06, 0.94).toDouble(),
    );
    setState(() {
      _draftLayout = _draftLayout.withPosition(id, nextFrac);
    });
  }

  void _commitLayout() {
    widget.onLayoutChanged(_draftLayout);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) {
        _activePointers.add(e.pointer);
        _pointerCount.value = _activePointers.length;
      },
      onPointerUp: (e) {
        _activePointers.remove(e.pointer);
        _pointerCount.value = _activePointers.length;
      },
      onPointerCancel: (e) {
        _activePointers.remove(e.pointer);
        _pointerCount.value = _activePointers.length;
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final area = Size(constraints.maxWidth, constraints.maxHeight);
          return SizedBox.expand(
            child: Stack(
              key: const ValueKey('violet-floating-mouse-layer'),
              children: [
                if (widget.editMode)
                  Positioned(
                    top: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        key: const ValueKey('violet-mouse-edit-banner'),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xEB171621),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: widget.accentColor.withOpacity(0.75),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.35),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.open_with_rounded,
                                size: 15, color: widget.accentColor),
                            const SizedBox(width: 6),
                            const Text(
                              '拖动鼠标按键到合适位置',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (widget.onResetLayout != null) ...[
                              const SizedBox(width: 10),
                              InkWell(
                                key: const ValueKey('violet-mouse-edit-reset'),
                                onTap: widget.onResetLayout,
                                child: Text(
                                  '重置',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.8),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                            if (widget.onExitEditMode != null) ...[
                              const SizedBox(width: 10),
                              InkWell(
                                key: const ValueKey('violet-mouse-edit-done'),
                                onTap: widget.onExitEditMode,
                                child: Text(
                                  '完成',
                                  style: TextStyle(
                                    color: widget.accentColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                for (final id in const [
                  VioletMouseButtonId.left,
                  VioletMouseButtonId.right,
                  VioletMouseButtonId.middle,
                ])
                  _buildMouseButton(id, area),
                _buildWheelStrip(area),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMouseButton(VioletMouseButtonId id, Size area) {
    final sz = _sizeOf(id);
    final pos = _centerToTopLeft(id, _draftLayout.positionOf(id), area);
    final mouseBtn = id == VioletMouseButtonId.left
        ? MouseButtons.left
        : (id == VioletMouseButtonId.right
            ? MouseButtons.right
            : MouseButtons.wheel);

    return Positioned(
      left: pos.dx,
      top: pos.dy,
      child: _DraggableMouseButton(
        key: ValueKey('violet-mouse-btn-${id.name}'),
        id: id,
        size: sz.width,
        editMode: widget.editMode,
        accentColor: widget.accentColor,
        longPressDragDelay: widget.longPressDragDelay,
        pointerCount: _pointerCount,
        onPressedChanged: (down) {
          setState(() {
            if (down) {
              _pressedButtons.add(id);
            } else {
              _pressedButtons.remove(id);
            }
          });
          if (down) {
            unawaited(widget.sink.buttonDown(mouseBtn));
          } else {
            unawaited(widget.sink.buttonUp(mouseBtn));
          }
        },
        onDragStateChanged: (dragging) {
          setState(() {
            if (dragging) {
              _draggingButtons.add(id);
            } else {
              _draggingButtons.remove(id);
            }
          });
          if (!dragging) _commitLayout();
        },
        onDragDelta: (delta) => _moveButton(id, delta, area),
      ),
    );
  }

  Widget _buildWheelStrip(Size area) {
    final sz = _sizeOf(VioletMouseButtonId.wheel);
    final pos = _centerToTopLeft(
      VioletMouseButtonId.wheel,
      _draftLayout.positionOf(VioletMouseButtonId.wheel),
      area,
    );
    return Positioned(
      left: pos.dx,
      top: pos.dy,
      child: _DraggableWheelStrip(
        key: const ValueKey('violet-mouse-btn-wheel'),
        width: sz.width,
        height: sz.height,
        editMode: widget.editMode,
        accentColor: widget.accentColor,
        wheelStepPx: widget.wheelStepPx,
        longPressDragDelay: widget.longPressDragDelay,
        pointerCount: _pointerCount,
        onScrollStep: (dy) => unawaited(widget.sink.scrollBy(0, dy)),
        onDragStateChanged: (dragging) {
          setState(() {
            if (dragging) {
              _draggingButtons.add(VioletMouseButtonId.wheel);
            } else {
              _draggingButtons.remove(VioletMouseButtonId.wheel);
            }
          });
          if (!dragging) _commitLayout();
        },
        onDragDelta: (delta) =>
            _moveButton(VioletMouseButtonId.wheel, delta, area),
      ),
    );
  }
}

class _DraggableMouseButton extends StatefulWidget {
  const _DraggableMouseButton({
    super.key,
    required this.id,
    required this.size,
    required this.editMode,
    required this.accentColor,
    required this.longPressDragDelay,
    required this.pointerCount,
    required this.onPressedChanged,
    required this.onDragStateChanged,
    required this.onDragDelta,
  });

  final VioletMouseButtonId id;
  final double size;
  final bool editMode;
  final Color accentColor;
  final Duration longPressDragDelay;
  final ValueNotifier<int> pointerCount;
  final ValueChanged<bool> onPressedChanged;
  final ValueChanged<bool> onDragStateChanged;
  final ValueChanged<Offset> onDragDelta;

  @override
  State<_DraggableMouseButton> createState() => _DraggableMouseButtonState();
}

class _DraggableMouseButtonState extends State<_DraggableMouseButton> {
  Timer? _longPressTimer;
  int? _pointer;
  Offset _downPos = Offset.zero;
  bool _isPressed = false;
  bool _isDragging = false;
  bool _sentDown = false;

  @override
  void initState() {
    super.initState();
    widget.pointerCount.addListener(_onPointerCountChanged);
  }

  void _onPointerCountChanged() {
    // 屏幕上出现第二根手指时（如一手按左键、另一手滑触控板拖窗），取消位置拖动定时器。
    if (widget.pointerCount.value >= 2 && !_isDragging) {
      _cancelTimer();
    }
  }

  void _cancelTimer() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
  }

  @override
  void dispose() {
    widget.pointerCount.removeListener(_onPointerCountChanged);
    _cancelTimer();
    if (_sentDown) {
      _sentDown = false;
      widget.onPressedChanged(false);
    }
    super.dispose();
  }

  void _onDown(PointerDownEvent e) {
    if (_pointer != null) return;
    _pointer = e.pointer;
    _downPos = e.position;
    _isDragging = false;
    _isPressed = true;

    if (widget.editMode) {
      _isDragging = true;
      HapticFeedback.selectionClick();
      widget.onDragStateChanged(true);
      setState(() {});
      return;
    }

    _sentDown = true;
    widget.onPressedChanged(true);
    _cancelTimer();
    _longPressTimer = Timer(widget.longPressDragDelay, () {
      if (!mounted || _pointer == null || widget.pointerCount.value >= 2) {
        return;
      }
      if (_sentDown) {
        _sentDown = false;
        widget.onPressedChanged(false);
      }
      _isDragging = true;
      HapticFeedback.mediumImpact();
      widget.onDragStateChanged(true);
      setState(() {});
    });
    setState(() {});
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    if (_isDragging) {
      widget.onDragDelta(e.delta);
      return;
    }
    if ((e.position - _downPos).distance > 8) {
      _cancelTimer();
    }
  }

  void _finish(int pointer) {
    if (pointer != _pointer) return;
    _cancelTimer();
    _pointer = null;
    final wasDragging = _isDragging;
    final wasDown = _sentDown;
    _isPressed = false;
    _isDragging = false;
    _sentDown = false;
    if (wasDown) {
      widget.onPressedChanged(false);
    }
    if (wasDragging) {
      widget.onDragStateChanged(false);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final active = _isPressed || _isDragging || widget.editMode;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onDown,
      onPointerMove: _onMove,
      onPointerUp: (e) => _finish(e.pointer),
      onPointerCancel: (e) => _finish(e.pointer),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _isDragging
              ? widget.accentColor.withOpacity(0.32)
              : (_isPressed
                  ? const Color(0xCC2C2940)
                  : const Color(0x9E1E1D28)),
          border: Border.all(
            color: active
                ? widget.accentColor.withOpacity(_isDragging ? 0.95 : 0.72)
                : Colors.white.withOpacity(0.22),
            width: _isDragging || widget.editMode ? 1.8 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.34),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: CustomPaint(
            size: Size(widget.size * 0.42, widget.size * 0.56),
            painter: _MouseGlyphPainter(
              buttonId: widget.id,
              accentColor: widget.accentColor,
              pressed: _isPressed,
            ),
          ),
        ),
      ),
    );
  }
}

class _DraggableWheelStrip extends StatefulWidget {
  const _DraggableWheelStrip({
    super.key,
    required this.width,
    required this.height,
    required this.editMode,
    required this.accentColor,
    required this.wheelStepPx,
    required this.longPressDragDelay,
    required this.pointerCount,
    required this.onScrollStep,
    required this.onDragStateChanged,
    required this.onDragDelta,
  });

  final double width;
  final double height;
  final bool editMode;
  final Color accentColor;
  final double wheelStepPx;
  final Duration longPressDragDelay;
  final ValueNotifier<int> pointerCount;
  final ValueChanged<int> onScrollStep;
  final ValueChanged<bool> onDragStateChanged;
  final ValueChanged<Offset> onDragDelta;

  @override
  State<_DraggableWheelStrip> createState() => _DraggableWheelStripState();
}

class _DraggableWheelStripState extends State<_DraggableWheelStrip>
    with SingleTickerProviderStateMixin {
  Timer? _longPressTimer;
  late final AnimationController _returnController;
  double _returnStartOffset = 0;
  int? _pointer;
  Offset _downPos = Offset.zero;
  double _remainderY = 0;
  double _thumbOffsetY = 0;
  bool _isActive = false;
  bool _isDraggingPos = false;
  bool _scrolled = false;

  static const double _maxThumbOffset = 18.0;

  @override
  void initState() {
    super.initState();
    _returnController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    )..addListener(() {
        final t = Curves.easeOutCubic.transform(_returnController.value);
        if (mounted) {
          setState(() {
            _thumbOffsetY = _returnStartOffset * (1.0 - t);
          });
        }
      });
    widget.pointerCount.addListener(_onPointerCountChanged);
  }

  void _onPointerCountChanged() {
    if (widget.pointerCount.value >= 2 && !_isDraggingPos) {
      _cancelTimer();
    }
  }

  void _cancelTimer() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
  }

  @override
  void dispose() {
    widget.pointerCount.removeListener(_onPointerCountChanged);
    _returnController.dispose();
    _cancelTimer();
    super.dispose();
  }

  void _onDown(PointerDownEvent e) {
    if (_pointer != null) return;
    _returnController.stop();
    _pointer = e.pointer;
    _downPos = e.position;
    _remainderY = 0;
    _thumbOffsetY = 0;
    _scrolled = false;
    _isActive = true;
    _isDraggingPos = false;

    if (widget.editMode) {
      _isDraggingPos = true;
      HapticFeedback.selectionClick();
      widget.onDragStateChanged(true);
      setState(() {});
      return;
    }

    _cancelTimer();
    _longPressTimer = Timer(widget.longPressDragDelay, () {
      if (!mounted ||
          _pointer == null ||
          _scrolled ||
          widget.pointerCount.value >= 2) {
        return;
      }
      _isDraggingPos = true;
      HapticFeedback.mediumImpact();
      widget.onDragStateChanged(true);
      setState(() {});
    });
    setState(() {});
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    if (_isDraggingPos) {
      widget.onDragDelta(e.delta);
      return;
    }
    if ((e.position - _downPos).distance > 6) {
      _scrolled = true;
      _cancelTimer();
    }
    if (!_scrolled) return;
    setState(() {
      _thumbOffsetY = (_thumbOffsetY + e.delta.dy)
          .clamp(-_maxThumbOffset, _maxThumbOffset)
          .toDouble();
    });
    _remainderY += e.delta.dy;
    // 物理鼠标滚轮方向（与触控板自然滚动相反）：
    // 手指把滑块向上拨（delta.dy < 0）-> 发送正值 +y（滚轮向上滚，内容回到上方）；
    // 手指把滑块向下拨（delta.dy > 0）-> 发送负值 -y（滚轮向下滚，内容向下翻）。
    final steps = (-_remainderY / widget.wheelStepPx).truncate();
    if (steps != 0) {
      _remainderY += steps * widget.wheelStepPx;
      widget.onScrollStep(steps);
    }
  }

  void _finish(int pointer) {
    if (pointer != _pointer) return;
    _cancelTimer();
    _pointer = null;
    final wasDragging = _isDraggingPos;
    _isActive = false;
    _isDraggingPos = false;
    _remainderY = 0;
    _scrolled = false;
    if (_thumbOffsetY.abs() > 0.1) {
      _returnStartOffset = _thumbOffsetY;
      _returnController.forward(from: 0);
    } else {
      _thumbOffsetY = 0;
    }
    if (wasDragging) {
      widget.onDragStateChanged(false);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final highlight = _isActive || _isDraggingPos || widget.editMode;
    final scrollingUp = _thumbOffsetY < -3.0;
    final scrollingDown = _thumbOffsetY > 3.0;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onDown,
      onPointerMove: _onMove,
      onPointerUp: (e) => _finish(e.pointer),
      onPointerCancel: (e) => _finish(e.pointer),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: const Color(0x9E1E1D28),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highlight
                ? widget.accentColor.withOpacity(_isDraggingPos ? 0.95 : 0.72)
                : Colors.white.withOpacity(0.22),
            width: _isDraggingPos || widget.editMode ? 1.8 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.34),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: Transform.translate(
            offset: Offset(0, _thumbOffsetY),
            child: Container(
              key: const ValueKey('violet-mouse-wheel-thumb'),
              width: widget.width - 10,
              height: 44,
              decoration: BoxDecoration(
                color: _isDraggingPos || _scrolled
                    ? widget.accentColor
                    : widget.accentColor.withOpacity(0.88),
                borderRadius: BorderRadius.circular(9),
                boxShadow: _scrolled
                    ? [
                        BoxShadow(
                          color: widget.accentColor.withOpacity(0.55),
                          blurRadius: 10,
                        ),
                      ]
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.arrow_drop_up_rounded,
                    size: scrollingUp ? 17 : 15,
                    color: scrollingUp
                        ? Colors.white
                        : Colors.white.withOpacity(0.82),
                  ),
                  const SizedBox(
                    height: 6,
                    child: Icon(Icons.circle, size: 5, color: Colors.white),
                  ),
                  Icon(
                    Icons.arrow_drop_down_rounded,
                    size: scrollingDown ? 17 : 15,
                    color: scrollingDown
                        ? Colors.white
                        : Colors.white.withOpacity(0.82),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 原创线框风鼠键图标（紫罗兰高亮分区 + L / R / M 标识）。
class _MouseGlyphPainter extends CustomPainter {
  const _MouseGlyphPainter({
    required this.buttonId,
    required this.accentColor,
    required this.pressed,
  });

  final VioletMouseButtonId buttonId;
  final Color accentColor;
  final bool pressed;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.8, 0.8, w - 1.6, h - 1.6),
      Radius.circular(w * 0.44),
    );

    final strokePaint = Paint()
      ..color = Colors.white.withOpacity(pressed ? 0.96 : 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final fillPaint = Paint()
      ..color = pressed
          ? accentColor.withOpacity(0.95)
          : accentColor.withOpacity(0.42)
      ..style = PaintingStyle.fill;

    canvas.save();
    canvas.clipRRect(rrect);
    if (buttonId == VioletMouseButtonId.left) {
      canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.5, h * 0.42), fillPaint);
    } else if (buttonId == VioletMouseButtonId.right) {
      canvas.drawRect(Rect.fromLTWH(w * 0.5, 0, w * 0.5, h * 0.42), fillPaint);
    } else if (buttonId == VioletMouseButtonId.middle) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(w * 0.5, h * 0.24),
            width: w * 0.28,
            height: h * 0.26,
          ),
          Radius.circular(w * 0.14),
        ),
        fillPaint,
      );
    }
    canvas.restore();

    canvas.drawRRect(rrect, strokePaint);
    canvas.drawLine(Offset(w * 0.5, 1), Offset(w * 0.5, h * 0.42), strokePaint);
    canvas.drawLine(
        Offset(1, h * 0.42), Offset(w - 1, h * 0.42), strokePaint);

    final glyphText = buttonId == VioletMouseButtonId.left
        ? 'L'
        : (buttonId == VioletMouseButtonId.right ? 'R' : 'M');
    final textPainter = TextPainter(
      text: TextSpan(
        text: glyphText,
        style: TextStyle(
          color: Colors.white.withOpacity(pressed ? 1.0 : 0.92),
          fontSize: w * 0.40,
          fontWeight: FontWeight.w800,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(
        (w - textPainter.width) / 2,
        h * 0.48 + (h * 0.44 - textPainter.height) / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _MouseGlyphPainter oldDelegate) {
    return oldDelegate.buttonId != buttonId ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.pressed != pressed;
  }
}
