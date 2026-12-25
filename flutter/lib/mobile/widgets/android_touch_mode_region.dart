import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/violet/widgets/violet_floating_mouse_buttons.dart';

/// 触屏直控模式输入抽象，便于单元测试验证真实多指手势序列。
abstract class TouchModeInputSink {
  bool get canvasLocked;

  bool get multiTouchEnabled => true;

  bool get isPeerMobile;

  bool get relativeMouseMode;

  Future<void> tapLeftAt(Offset localPosition);

  Future<void> doubleTapLeftAt(Offset localPosition);

  Future<void> tapRightAt(Offset localPosition);

  Future<bool> beginDragAt(Offset localPosition);

  Future<void> updateDrag(Offset delta, Offset localPosition);

  Future<void> endDrag();

  Future<void> scrollBy(int dx, int dy);

  Future<void> zoomBy(double scaleDelta, Offset focalPoint);

  Future<void> panBy(Offset delta);
}

enum TouchModeHapticEvent {
  rightClick,
}

void defaultTouchModeHaptic(TouchModeHapticEvent event) {
  switch (event) {
    case TouchModeHapticEvent.rightClick:
      HapticFeedback.selectionClick();
      break;
  }
}

enum _TouchTwoFingerMode { none, pending, scrolling, pinching }

/// Android 触屏直控模式专用多指手势区域：
/// - 单指：轻拍左键、双击左键、长按右键、滑动拖拽
/// - 双指（画布锁定时）：任何滑动均强制路由为自然方向远端滚轮 + 惯性，绝不吞掉滚动
/// - 双指（画布未锁定时）：食指+中指斜向平行滑动优先走自然滚轮 + 惯性；
///   仅两指明确反向张合时才触发画面缩放与平移；双指轻拍发右键
/// - 三指及以上：规避安卓三指截屏冲突，仅安全释放左键并取消当前手势
class AndroidTouchModeRegion extends StatefulWidget {
  const AndroidTouchModeRegion({
    super.key,
    required this.sink,
    required this.child,
    this.moveSlop = 10,
    this.scrollSlop = 12,
    this.pinchSlop = 20,
    this.pinchDominanceRatio = 1.2,
    this.pinchMinFingerMove = 6,
    this.pinchMaxCosAngle = -0.25,
    this.longPressDuration = const Duration(milliseconds: 450),
    this.doubleTapTimeout = const Duration(milliseconds: 300),
    this.doubleTapSlop = 38,
    this.twoFingerTapTimeout = const Duration(milliseconds: 320),
    this.naturalScrolling = true,
    this.scrollStep = 18,
    this.scrollMomentumMinVelocity = 120,
    this.scrollMomentumMaxVelocity = 4500,
    this.scrollMomentumStopVelocity = 35,
    this.scrollMomentumDecayTau = 0.24,
    this.scrollMomentumLiftWindow = const Duration(milliseconds: 80),
    this.onHaptic,
  });

  final TouchModeInputSink sink;
  final Widget child;
  final double moveSlop;
  final double scrollSlop;
  final double pinchSlop;
  final double pinchDominanceRatio;
  final double pinchMinFingerMove;
  final double pinchMaxCosAngle;
  final Duration longPressDuration;
  final Duration doubleTapTimeout;
  final double doubleTapSlop;
  final Duration twoFingerTapTimeout;
  final bool naturalScrolling;
  final double scrollStep;
  final double scrollMomentumMinVelocity;
  final double scrollMomentumMaxVelocity;
  final double scrollMomentumStopVelocity;
  final double scrollMomentumDecayTau;
  final Duration scrollMomentumLiftWindow;
  final void Function(TouchModeHapticEvent event)? onHaptic;

  @override
  State<AndroidTouchModeRegion> createState() => _AndroidTouchModeRegionState();
}

class _AndroidTouchModeRegionState extends State<AndroidTouchModeRegion>
    with SingleTickerProviderStateMixin {
  final Map<int, Offset> _positions = {};
  final Map<int, Offset> _twoFingerStartPositions = {};
  final Map<int, Duration> _downTimes = {};

  late final Ticker _momentumTicker;
  Duration? _lastMomentumTick;
  Offset _momentumVelocity = Offset.zero;

  Timer? _longPressTimer;
  bool _longPressFired = false;

  int? _primaryPointer;
  Offset _primaryDown = Offset.zero;
  Offset _primaryLast = Offset.zero;
  bool _primaryMoved = false;
  bool _dragActive = false;

  Duration? _lastTapUpTime;
  Offset? _lastTapUpPosition;

  bool _multiTouch = false;
  bool _threeOrMoreCancelled = false;
  _TouchTwoFingerMode _twoFingerMode = _TouchTwoFingerMode.none;
  bool _twoFingerTapCandidate = false;
  Offset _twoFingerStartCentroid = Offset.zero;
  Offset _twoFingerLastCentroid = Offset.zero;
  double _twoFingerStartSpan = 0;
  double _twoFingerLastSpan = 0;
  Duration _twoFingerLastMoveTime = Duration.zero;
  Duration _multiTouchStartTime = Duration.zero;
  Offset _scrollRemainder = Offset.zero;
  Offset _scrollVelocity = Offset.zero;

  Future<void> _pending = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _momentumTicker = createTicker(_onMomentumTick);
  }

  bool _isSupportedPointer(PointerDeviceKind kind) =>
      kind == PointerDeviceKind.touch ||
      kind == PointerDeviceKind.stylus ||
      kind == PointerDeviceKind.invertedStylus;

  void _enqueue(Future<void> Function() action) {
    _pending = _pending.then((_) async {
      try {
        await action();
      } catch (error) {
        debugPrint('Android touch mode input failed: $error');
      }
    });
  }

  void _cancelLongPress() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
  }

  void _startLongPressTimer(Offset position) {
    _cancelLongPress();
    _longPressFired = false;
    _longPressTimer = Timer(widget.longPressDuration, () {
      _longPressTimer = null;
      if (!mounted ||
          _positions.length != 1 ||
          _multiTouch ||
          _primaryMoved ||
          _dragActive) {
        return;
      }
      _longPressFired = true;
      _lastTapUpTime = null;
      _lastTapUpPosition = null;
      widget.onHaptic?.call(TouchModeHapticEvent.rightClick);
      _enqueue(() => widget.sink.tapRightAt(position));
    });
  }

  Offset _centroid() {
    if (_positions.isEmpty) return Offset.zero;
    var sum = Offset.zero;
    for (final position in _positions.values) {
      sum += position;
    }
    return sum / _positions.length.toDouble();
  }

  double _twoFingerSpan() {
    if (_positions.length != 2) return 0;
    final iter = _positions.values.iterator;
    iter.moveNext();
    final p1 = iter.current;
    iter.moveNext();
    final p2 = iter.current;
    return (p1 - p2).distance;
  }

  void _startMomentum(Offset velocity) {
    _stopMomentum();
    _momentumVelocity = velocity;
    _lastMomentumTick = null;
    _momentumTicker.start();
  }

  void _stopMomentum() {
    if (_momentumTicker.isActive) {
      _momentumTicker.stop();
    }
    _lastMomentumTick = null;
    _momentumVelocity = Offset.zero;
  }

  void _onMomentumTick(Duration elapsed) {
    final previous = _lastMomentumTick;
    _lastMomentumTick = elapsed;
    if (previous == null) return;

    final dt = ((elapsed - previous).inMicroseconds /
            Duration.microsecondsPerSecond)
        .clamp(0.001, 0.05)
        .toDouble();
    _applyScroll(_momentumVelocity * dt);

    final decay = math.exp(-dt / widget.scrollMomentumDecayTau);
    _momentumVelocity *= decay;
    if (_momentumVelocity.distance < widget.scrollMomentumStopVelocity) {
      _stopMomentum();
      _scrollRemainder = Offset.zero;
    }
  }

  void _updateScrollVelocity(Offset delta, Duration elapsed) {
    final seconds = (elapsed.inMicroseconds / Duration.microsecondsPerSecond)
        .clamp(0.008, 0.05)
        .toDouble();
    final instantVelocity = delta / seconds;
    final blend = 1 - math.exp(-seconds / 0.04);
    _scrollVelocity = _scrollVelocity * (1 - blend) + instantVelocity * blend;
    if (_scrollVelocity.distance > widget.scrollMomentumMaxVelocity) {
      _scrollVelocity = _scrollVelocity /
          _scrollVelocity.distance *
          widget.scrollMomentumMaxVelocity;
    }
  }

  void _applyScroll(Offset delta) {
    // Windows 协议中负的 y/x 代表内容上滚/左移，与手指同向产生自然滚动。
    final directed = widget.naturalScrolling ? delta : -delta;
    _scrollRemainder += directed;
    final rawX = (_scrollRemainder.dx / widget.scrollStep).truncate();
    final rawY = (_scrollRemainder.dy / widget.scrollStep).truncate();
    if (rawX == 0 && rawY == 0) return;

    _scrollRemainder -= Offset(
      rawX * widget.scrollStep,
      rawY * widget.scrollStep,
    );
    _enqueue(() => widget.sink.scrollBy(rawX, rawY));
  }

  void _releaseActiveDragIfNeeded() {
    if (_dragActive) {
      _dragActive = false;
      _enqueue(widget.sink.endDrag);
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    if (!_isSupportedPointer(event.kind) ||
        event.buttons & kPrimaryMouseButton == 0) {
      return;
    }

    _stopMomentum();
    _positions[event.pointer] = event.localPosition;
    _downTimes[event.pointer] = event.timeStamp;

    if (_positions.length == 1) {
      _primaryPointer = event.pointer;
      _primaryDown = event.localPosition;
      _primaryLast = event.localPosition;
      _primaryMoved = false;
      _dragActive = false;
      _multiTouch = false;
      _threeOrMoreCancelled = false;
      _twoFingerMode = _TouchTwoFingerMode.none;
      _twoFingerTapCandidate = false;
      _scrollRemainder = Offset.zero;
      _scrollVelocity = Offset.zero;
      _startLongPressTimer(event.localPosition);
      return;
    }

    _cancelLongPress();
    final wasDragging = _dragActive;
    _releaseActiveDragIfNeeded();

    if (_positions.length == 2) {
      if (!widget.sink.multiTouchEnabled) {
        _multiTouch = true;
        _threeOrMoreCancelled = true;
        _twoFingerTapCandidate = false;
        _twoFingerMode = _TouchTwoFingerMode.none;
        return;
      }
      _multiTouch = true;
      _threeOrMoreCancelled = false;
      _multiTouchStartTime = _downTimes.values.reduce(
        (earliest, value) => earliest <= value ? earliest : value,
      );
      _twoFingerTapCandidate = !_primaryMoved && !_longPressFired && !wasDragging;
      _twoFingerMode = _TouchTwoFingerMode.pending;
      _twoFingerStartCentroid = _centroid();
      _twoFingerLastCentroid = _twoFingerStartCentroid;
      _twoFingerStartPositions
        ..clear()
        ..addAll(_positions);
      _twoFingerStartSpan = _twoFingerSpan();
      _twoFingerLastSpan = _twoFingerStartSpan;
      _twoFingerLastMoveTime = event.timeStamp;
      _scrollRemainder = Offset.zero;
      _scrollVelocity = Offset.zero;
      return;
    }

    // 三指及以上可能触发安卓系统截屏，避免挂起任何滚动或缩放状态。
    _multiTouch = true;
    _threeOrMoreCancelled = true;
    _twoFingerTapCandidate = false;
    _twoFingerMode = _TouchTwoFingerMode.none;
    _scrollRemainder = Offset.zero;
    _scrollVelocity = Offset.zero;
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_positions.containsKey(event.pointer)) return;
    _positions[event.pointer] = event.localPosition;

    if (_threeOrMoreCancelled || _positions.length >= 3) {
      return;
    }
    if (_positions.length == 2) {
      _handleTwoFingerMove(event);
      return;
    }
    if (_multiTouch || _longPressFired || event.pointer != _primaryPointer) {
      return;
    }

    final delta = event.localPosition - _primaryLast;
    _primaryLast = event.localPosition;
    if (delta == Offset.zero) return;

    if (!_primaryMoved) {
      final totalDelta = event.localPosition - _primaryDown;
      if (totalDelta.distance < widget.moveSlop) return;
      _primaryMoved = true;
      _cancelLongPress();
      _dragActive = true;
      final startPos = _primaryDown;
      final movePos = event.localPosition;
      _enqueue(() async {
        final started = await widget.sink.beginDragAt(startPos);
        if (started) {
          await widget.sink.updateDrag(totalDelta, movePos);
        }
      });
      return;
    }

    if (_dragActive) {
      final movePos = event.localPosition;
      _enqueue(() => widget.sink.updateDrag(delta, movePos));
    }
  }

  void _handleTwoFingerMove(PointerMoveEvent event) {
    final centroid = _centroid();
    final span = _twoFingerSpan();
    final centroidDelta = centroid - _twoFingerLastCentroid;
    final previousSpan = _twoFingerLastSpan;
    final elapsed = event.timeStamp - _twoFingerLastMoveTime;
    _twoFingerLastCentroid = centroid;
    _twoFingerLastSpan = span;
    _twoFingerLastMoveTime = event.timeStamp;

    final locked = widget.sink.canvasLocked;

    if (_twoFingerMode == _TouchTwoFingerMode.pending) {
      final totalCentroid = centroid - _twoFingerStartCentroid;
      final totalSpanDelta = (span - _twoFingerStartSpan).abs();

      // 锁定画布后不再触发捏合缩放，双指任何方向滑动均直接走自然滚轮滚动。
      if (locked) {
        if (totalCentroid.distance < widget.scrollSlop) return;
        _twoFingerMode = _TouchTwoFingerMode.scrolling;
        _twoFingerTapCandidate = false;
        _updateScrollVelocity(totalCentroid, elapsed);
        _applyScroll(totalCentroid);
        return;
      }

      final ids = _positions.keys.toList(growable: false);
      final d1 = _positions[ids[0]]! -
          (_twoFingerStartPositions[ids[0]] ?? _positions[ids[0]]!);
      final d2 = _positions[ids[1]]! -
          (_twoFingerStartPositions[ids[1]] ?? _positions[ids[1]]!);
      final m1 = d1.distance;
      final m2 = d2.distance;
      final bothMoved =
          m1 >= widget.pinchMinFingerMove && m2 >= widget.pinchMinFingerMove;

      if (bothMoved) {
        final cosAngle = (d1.dx * d2.dx + d1.dy * d2.dy) / (m1 * m2);

        // 两指同向移动（夹角 < 90°）直接进入自然滚动，哪怕带倾角或轻微张合也不误缩放。
        if (cosAngle > 0.0 && totalCentroid.distance >= widget.scrollSlop) {
          _twoFingerMode = _TouchTwoFingerMode.scrolling;
          _twoFingerTapCandidate = false;
          _updateScrollVelocity(totalCentroid, elapsed);
          _applyScroll(totalCentroid);
          return;
        }

        // 两指朝相反方向张合时触发放大缩小与画布平移。
        final isPinchIntent = _twoFingerStartSpan > 1 &&
            totalSpanDelta >= widget.pinchSlop &&
            (cosAngle <= widget.pinchMaxCosAngle ||
                totalSpanDelta >
                    totalCentroid.distance * widget.pinchDominanceRatio);

        if (isPinchIntent) {
          _twoFingerMode = _TouchTwoFingerMode.pinching;
          _twoFingerTapCandidate = false;
          _scrollVelocity = Offset.zero;
          final factor =
              (span / _twoFingerStartSpan).clamp(0.5, 2.0).toDouble();
          if ((factor - 1.0).abs() > 0.001) {
            _enqueue(() => widget.sink.zoomBy(factor, centroid));
          }
          if (totalCentroid != Offset.zero) {
            _enqueue(() => widget.sink.panBy(totalCentroid));
          }
          return;
        }
      } else if (totalCentroid.distance < widget.scrollSlop * 1.35) {
        // 先等待第二指位移上报，避免单指抢跑误判捏合。
        return;
      }

      if (totalCentroid.distance < widget.scrollSlop) return;
      _twoFingerMode = _TouchTwoFingerMode.scrolling;
      _twoFingerTapCandidate = false;
      _updateScrollVelocity(totalCentroid, elapsed);
      _applyScroll(totalCentroid);
      return;
    }

    if (_twoFingerMode == _TouchTwoFingerMode.pinching) {
      if (locked) {
        _twoFingerMode = _TouchTwoFingerMode.scrolling;
        _scrollVelocity = Offset.zero;
        if (centroidDelta != Offset.zero) {
          _updateScrollVelocity(centroidDelta, elapsed);
          _applyScroll(centroidDelta);
        }
        return;
      }
      if (previousSpan > 1 && span > 1) {
        final factor = (span / previousSpan).clamp(0.5, 2.0).toDouble();
        if ((factor - 1.0).abs() > 0.001) {
          _enqueue(() => widget.sink.zoomBy(factor, centroid));
        }
      }
      if (centroidDelta != Offset.zero) {
        _enqueue(() => widget.sink.panBy(centroidDelta));
      }
      return;
    }

    if (_twoFingerMode == _TouchTwoFingerMode.scrolling) {
      if (centroidDelta == Offset.zero) return;
      _updateScrollVelocity(centroidDelta, elapsed);
      _applyScroll(centroidDelta);
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    if (!_positions.containsKey(event.pointer)) return;
    _positions.remove(event.pointer);
    _downTimes.remove(event.pointer);

    if (_threeOrMoreCancelled) {
      if (_positions.isEmpty) {
        _resetSequence(clearPointers: true);
      }
      return;
    }

    if (_multiTouch) {
      if (_positions.isEmpty) {
        final elapsed = event.timeStamp - _multiTouchStartTime;
        final didMove = _twoFingerMode == _TouchTwoFingerMode.scrolling ||
            _twoFingerMode == _TouchTwoFingerMode.pinching;
        final shouldTapRight = _twoFingerTapCandidate &&
            !didMove &&
            elapsed <= widget.twoFingerTapTimeout;
        final rightTapPos = _twoFingerStartCentroid;
        final shouldMomentum = _twoFingerMode == _TouchTwoFingerMode.scrolling &&
            (event.timeStamp - _twoFingerLastMoveTime) <=
                widget.scrollMomentumLiftWindow &&
            _scrollVelocity.distance >= widget.scrollMomentumMinVelocity;
        final launchVelocity = shouldMomentum ? _scrollVelocity : Offset.zero;
        final keepRemainder = shouldMomentum ? _scrollRemainder : Offset.zero;
        _resetSequence(clearPointers: true);
        if (shouldTapRight) {
          _lastTapUpTime = null;
          _lastTapUpPosition = null;
          widget.onHaptic?.call(TouchModeHapticEvent.rightClick);
          _enqueue(() => widget.sink.tapRightAt(rightTapPos));
        } else if (shouldMomentum) {
          _scrollRemainder = keepRemainder;
          _startMomentum(launchVelocity);
        }
      } else if (_positions.length == 2) {
        _twoFingerTapCandidate = false;
        _twoFingerLastCentroid = _centroid();
        _twoFingerLastSpan = _twoFingerSpan();
        _twoFingerLastMoveTime = event.timeStamp;
      }
      return;
    }

    _cancelLongPress();
    final wasDragging = _dragActive;
    final wasMoved = _primaryMoved;
    final wasLongPressed = _longPressFired;
    final upPosition = _primaryLast;
    final upTime = event.timeStamp;
    _resetSequence(clearPointers: true);

    if (wasDragging) {
      _lastTapUpTime = null;
      _lastTapUpPosition = null;
      _enqueue(widget.sink.endDrag);
      return;
    }
    if (wasLongPressed || wasMoved) {
      _lastTapUpTime = null;
      _lastTapUpPosition = null;
      return;
    }

    final lastTime = _lastTapUpTime;
    final lastPosition = _lastTapUpPosition;
    final isDoubleTap = lastTime != null &&
        lastPosition != null &&
        (upTime - lastTime) >= Duration.zero &&
        (upTime - lastTime) <= widget.doubleTapTimeout &&
        (upPosition - lastPosition).distance <= widget.doubleTapSlop;
    if (isDoubleTap) {
      _lastTapUpTime = null;
      _lastTapUpPosition = null;
      _enqueue(() => widget.sink.doubleTapLeftAt(upPosition));
    } else {
      _lastTapUpTime = upTime;
      _lastTapUpPosition = upPosition;
      _enqueue(() => widget.sink.tapLeftAt(upPosition));
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (!_positions.containsKey(event.pointer)) return;
    _cancelLongPress();
    _stopMomentum();
    final wasDragging = _dragActive;
    _resetSequence(clearPointers: true);
    if (wasDragging) {
      _enqueue(widget.sink.endDrag);
    }
  }

  void _resetSequence({required bool clearPointers}) {
    _cancelLongPress();
    if (clearPointers) {
      _positions.clear();
      _twoFingerStartPositions.clear();
      _downTimes.clear();
    }
    _primaryPointer = null;
    _primaryMoved = false;
    _dragActive = false;
    _longPressFired = false;
    _multiTouch = false;
    _threeOrMoreCancelled = false;
    _twoFingerMode = _TouchTwoFingerMode.none;
    _twoFingerTapCandidate = false;
    _scrollRemainder = Offset.zero;
    _scrollVelocity = Offset.zero;
  }

  @override
  void dispose() {
    _cancelLongPress();
    _stopMomentum();
    _momentumTicker.dispose();
    if (_dragActive) {
      _dragActive = false;
      _enqueue(widget.sink.endDrag);
    }
    _resetSequence(clearPointers: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerCancel,
      child: widget.child,
    );
  }
}

class FfiTouchModeInputSink implements TouchModeInputSink {
  FfiTouchModeInputSink(this.ffi);

  final FFI ffi;
  bool _dragLeftDownSent = false;

  bool get _blocked => ffi.ffiModel.viewOnly || !ffi.inputModel.keyboardPerm;

  @override
  bool get canvasLocked => ffi.canvasModel.locked;

  @override
  bool get multiTouchEnabled =>
      bind.mainGetLocalOption(key: kKeyVioletTouchMultiTouch) != 'N';

  @override
  bool get isPeerMobile => ffi.ffiModel.isPeerMobile;

  @override
  bool get relativeMouseMode => ffi.inputModel.relativeMouseMode.value;

  @override
  Future<void> tapLeftAt(Offset localPosition) async {
    if (_blocked) return;
    final moved = await ffi.cursorModel.move(localPosition.dx, localPosition.dy);
    if (!moved) return;
    await ffi.inputModel.tap(MouseButtons.left);
  }

  @override
  Future<void> doubleTapLeftAt(Offset localPosition) async {
    await tapLeftAt(localPosition);
  }

  @override
  Future<void> tapRightAt(Offset localPosition) async {
    if (_blocked) return;
    final moved = await ffi.cursorModel.move(localPosition.dx, localPosition.dy);
    if (!moved) return;
    await ffi.inputModel.tap(MouseButtons.right);
  }

  @override
  Future<bool> beginDragAt(Offset localPosition) async {
    _dragLeftDownSent = false;
    if (_blocked) return false;
    if (ffi.cursorModel.shouldBlock(localPosition.dx, localPosition.dy)) {
      return false;
    }
    if (!ffi.cursorModel.isInRemoteRect(localPosition)) {
      return false;
    }
    await ffi.cursorModel.move(localPosition.dx, localPosition.dy);
    if (!relativeMouseMode) {
      await ffi.inputModel.sendMouse('down', MouseButtons.left);
      _dragLeftDownSent = true;
    }
    return true;
  }

  @override
  Future<void> updateDrag(Offset delta, Offset localPosition) async {
    if (_blocked) return;
    if (ffi.cursorModel.shouldBlock(localPosition.dx, localPosition.dy)) {
      return;
    }
    if (relativeMouseMode) {
      await ffi.inputModel.sendMobileRelativeMouseMove(delta.dx, delta.dy);
    } else {
      await ffi.cursorModel.updatePan(delta, localPosition, true);
    }
  }

  @override
  Future<void> endDrag() async {
    if (_dragLeftDownSent) {
      _dragLeftDownSent = false;
      await ffi.inputModel.sendMouse('up', MouseButtons.left);
    }
  }

  @override
  Future<void> scrollBy(int dx, int dy) async {
    if (_blocked || (dx == 0 && dy == 0)) return;
    await ffi.inputModel.scroll(dy, x: dx);
  }

  @override
  Future<void> zoomBy(double scaleDelta, Offset focalPoint) async {
    if (canvasLocked) return;
    ffi.canvasModel.updateScale(scaleDelta, focalPoint);
  }

  @override
  Future<void> panBy(Offset delta) async {
    if (canvasLocked) return;
    if (delta.dx != 0) ffi.canvasModel.panX(delta.dx);
    if (delta.dy != 0) ffi.canvasModel.panY(delta.dy);
  }
}
