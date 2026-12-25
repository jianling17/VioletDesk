import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';

/// 本地开关：触控板指针是否启用动态加速（默认关闭，即采用固定线性速度）。
const String kKeyTrackpadAcceleration = 'violet-trackpad-acceleration';

abstract class TrackpadInputSink {
  double get speedScale;

  /// `false`（默认）为固定线性速度；`true` 为 S 型动态加速曲线。
  bool get accelerationEnabled;

  /// 画布锁定后禁止捏合缩放/平移，双指滑动全部回退为自然方向远端滚轮。
  bool get canvasLocked => false;

  Future<void> moveBy(Offset delta);

  Future<void> tapLeft();

  /// Emitted on the second tap of a quick pair to complete a double-click
  /// without delaying the initial [tapLeft].
  Future<void> doubleTapLeft();

  Future<void> tapRight();

  Future<void> leftDown();

  Future<void> leftUp();

  Future<void> scrollBy(int dx, int dy);

  /// Pinch-to-zoom the remote canvas around [focalPoint] (UU Remote style).
  Future<void> zoomBy(double scaleDelta, Offset focalPoint);

  /// Pan the remote canvas while zooming (UU Remote style).
  Future<void> panBy(Offset delta);

  Future<void> altTab({bool reverse = false});
}

/// Logistic S-curve acceleration matching macOS / UU Remote trackpad feel:
/// - low speeds attenuate below 1.0 for precise button targeting
/// - mid speeds ramp smoothly through an inflection point
/// - high speeds accelerate sharply and saturate softly for wide screens
class TrackpadMotionCurve {
  TrackpadMotionCurve({
    double minGain = 0.55,
    double maxGain = 3.6,
    double midpointVelocity = 700,
    double steepness = 0.0055,
    double velocitySmoothing = 0.035,
  })  : _minGain = minGain,
        _maxGain = maxGain,
        _midpointVelocity = midpointVelocity,
        _steepness = steepness,
        _velocitySmoothing = velocitySmoothing;

  final double _minGain;
  final double _maxGain;
  final double _midpointVelocity;
  final double _steepness;
  final double _velocitySmoothing;

  Offset _velocity = Offset.zero;
  double _lastGain = 1;

  double get lastGain => _lastGain;

  double _gainForSpeed(double speed) {
    final s0 = 1 / (1 + math.exp(_steepness * _midpointVelocity));
    final s = 1 / (1 + math.exp(-_steepness * (speed - _midpointVelocity)));
    final normalized = ((s - s0) / (1 - s0)).clamp(0.0, 1.0).toDouble();
    return _minGain + (_maxGain - _minGain) * normalized;
  }

  Offset mapDelta(
    Offset delta,
    Duration elapsed, {
    double speedScale = 1,
    bool accelerationEnabled = false,
  }) {
    if (delta == Offset.zero) return Offset.zero;

    final clampedScale = speedScale.clamp(0.1, 10.0).toDouble();
    if (!accelerationEnabled) {
      _velocity = Offset.zero;
      _lastGain = clampedScale;
      return delta * _lastGain;
    }

    final seconds = (elapsed.inMicroseconds / Duration.microsecondsPerSecond)
        .clamp(0.008, 0.05)
        .toDouble();
    final instantVelocity = delta / seconds;
    final blend = 1 - math.exp(-seconds / _velocitySmoothing);
    _velocity = _velocity * (1 - blend) + instantVelocity * blend;

    _lastGain = _gainForSpeed(_velocity.distance) * clampedScale;
    return delta * _lastGain;
  }

  void reset() {
    _velocity = Offset.zero;
    _lastGain = _minGain;
  }
}

enum TrackpadHapticEvent {
  dragStart,
  rightClick,
  windowSwitch,
}

void defaultTrackpadHaptic(TrackpadHapticEvent event) {
  switch (event) {
    case TrackpadHapticEvent.rightClick:
      HapticFeedback.selectionClick();
      break;
    case TrackpadHapticEvent.dragStart:
    case TrackpadHapticEvent.windowSwitch:
      HapticFeedback.lightImpact();
      break;
  }
}

enum _TwoFingerMode { none, pending, scrolling, pinching }

enum _ThreeFingerMode { none, pending, dragging, swipeFired }

class AndroidTrackpadRegion extends StatefulWidget {
  const AndroidTrackpadRegion({
    super.key,
    required this.sink,
    required this.child,
    this.moveSlop = 10,
    this.scrollSlop = 12,
    this.pinchSlop = 20,
    this.pinchDominanceRatio = 1.2,
    this.pinchMinFingerMove = 6,
    this.pinchMaxCosAngle = -0.25,
    this.dragHoldDelay = const Duration(milliseconds: 180),
    this.doubleTapTimeout = const Duration(milliseconds: 300),
    this.doubleTapSlop = 36,
    this.twoFingerTapTimeout = const Duration(milliseconds: 350),
    this.naturalScrolling = true,
    this.scrollStep = 18,
    this.scrollMomentumMinVelocity = 120,
    this.scrollMomentumMaxVelocity = 4500,
    this.scrollMomentumStopVelocity = 35,
    this.scrollMomentumDecayTau = 0.24,
    this.scrollMomentumLiftWindow = const Duration(milliseconds: 80),
    this.threeFingerSwipeDistance = 64,
    this.threeFingerSwipeVelocity = 420,
    this.threeFingerSwipeHorizontalRatio = 1.5,
    this.threeFingerSwipeDecisionWindow = const Duration(milliseconds: 120),
    this.threeFingerSwipeMaxDuration = const Duration(milliseconds: 320),
    this.onHaptic,
  });

  final TrackpadInputSink sink;
  final Widget child;
  final double moveSlop;
  final double scrollSlop;
  final double pinchSlop;
  final double pinchDominanceRatio;
  final double pinchMinFingerMove;
  final double pinchMaxCosAngle;
  final Duration dragHoldDelay;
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
  final double threeFingerSwipeDistance;
  final double threeFingerSwipeVelocity;
  final double threeFingerSwipeHorizontalRatio;
  final Duration threeFingerSwipeDecisionWindow;
  final Duration threeFingerSwipeMaxDuration;
  final void Function(TrackpadHapticEvent event)? onHaptic;

  @override
  State<AndroidTrackpadRegion> createState() => _AndroidTrackpadRegionState();
}

class _AndroidTrackpadRegionState extends State<AndroidTrackpadRegion>
    with SingleTickerProviderStateMixin {
  final Map<int, Offset> _positions = {};
  final Map<int, Offset> _twoFingerStartPositions = {};
  final Map<int, Duration> _downTimes = {};
  final TrackpadMotionCurve _motion = TrackpadMotionCurve();

  late final Ticker _momentumTicker;
  Duration? _lastMomentumTick;
  Offset _momentumVelocity = Offset.zero;

  int? _primaryPointer;
  Offset _primaryDown = Offset.zero;
  Offset _primaryLast = Offset.zero;
  Duration _primaryDownTime = Duration.zero;
  Duration _primaryLastTime = Duration.zero;
  bool _primaryMoved = false;
  bool _dragActive = false;

  Duration? _lastTapUpTime;
  Offset? _lastTapUpPosition;

  bool _multiTouch = false;
  _TwoFingerMode _twoFingerMode = _TwoFingerMode.none;
  bool _twoFingerTapCandidate = false;
  Offset _twoFingerStartCentroid = Offset.zero;
  Offset _twoFingerLastCentroid = Offset.zero;
  double _twoFingerStartSpan = 0;
  double _twoFingerLastSpan = 0;
  Duration _twoFingerLastMoveTime = Duration.zero;
  Duration _multiTouchStartTime = Duration.zero;
  Offset _scrollRemainder = Offset.zero;
  Offset _scrollVelocity = Offset.zero;

  bool _threeFingerActive = false;
  _ThreeFingerMode _threeFingerMode = _ThreeFingerMode.none;
  Offset _threeFingerStartCentroid = Offset.zero;
  Offset _threeFingerLastCentroid = Offset.zero;
  Duration _threeFingerStartTime = Duration.zero;
  Duration _threeFingerLastTime = Duration.zero;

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
        debugPrint('Android trackpad input failed: $error');
      }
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
    final step = _momentumVelocity * dt;
    _applyScroll(step);

    final decay = math.exp(-dt / widget.scrollMomentumDecayTau);
    _momentumVelocity *= decay;
    if (_momentumVelocity.distance < widget.scrollMomentumStopVelocity) {
      _stopMomentum();
      _scrollRemainder = Offset.zero;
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
      _primaryDownTime = event.timeStamp;
      _primaryLastTime = event.timeStamp;
      _primaryMoved = false;
      _dragActive = false;
      _multiTouch = false;
      _twoFingerMode = _TwoFingerMode.none;
      _twoFingerTapCandidate = false;
      _threeFingerActive = false;
      _threeFingerMode = _ThreeFingerMode.none;
      _scrollRemainder = Offset.zero;
      _scrollVelocity = Offset.zero;
      _motion.reset();
      return;
    }

    final wasDragging = _dragActive;
    if (wasDragging) {
      _dragActive = false;
      _enqueue(widget.sink.leftUp);
    }

    if (_positions.length == 2) {
      _multiTouch = true;
      _multiTouchStartTime = _downTimes.values.reduce(
        (earliest, value) => earliest <= value ? earliest : value,
      );
      _twoFingerTapCandidate = !_primaryMoved && !wasDragging;
      _twoFingerMode = _TwoFingerMode.pending;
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
      _motion.reset();
      return;
    }

    if (_positions.length == 3) {
      _multiTouch = true;
      _twoFingerTapCandidate = false;
      _twoFingerMode = _TwoFingerMode.none;
      _scrollRemainder = Offset.zero;
      _scrollVelocity = Offset.zero;
      if (!_threeFingerActive) {
        _threeFingerActive = true;
        _threeFingerMode = _ThreeFingerMode.pending;
        _threeFingerStartCentroid = _centroid();
        _threeFingerLastCentroid = _threeFingerStartCentroid;
        _threeFingerStartTime = event.timeStamp;
        _threeFingerLastTime = event.timeStamp;
        _motion.reset();
      }
      return;
    }

    _multiTouch = true;
    _twoFingerTapCandidate = false;
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_positions.containsKey(event.pointer)) return;
    _positions[event.pointer] = event.localPosition;

    if (_threeFingerActive) {
      _handleThreeFingerMove(event);
      return;
    }
    if (_positions.length >= 2) {
      _handleTwoFingerMove(event);
      return;
    }
    if (_multiTouch || event.pointer != _primaryPointer) return;

    final delta = event.localPosition - _primaryLast;
    final elapsed = event.timeStamp - _primaryLastTime;
    _primaryLast = event.localPosition;
    _primaryLastTime = event.timeStamp;
    if (delta == Offset.zero) return;

    if (!_primaryMoved) {
      final totalDelta = event.localPosition - _primaryDown;
      if (totalDelta.distance < widget.moveSlop) return;

      _primaryMoved = true;
      final heldFor = event.timeStamp - _primaryDownTime;
      if (heldFor >= widget.dragHoldDelay) {
        _dragActive = true;
        widget.onHaptic?.call(TrackpadHapticEvent.dragStart);
        _enqueue(widget.sink.leftDown);
      }
      _motion.reset();
      final mapped = _motion.mapDelta(
        totalDelta,
        elapsed,
        speedScale: widget.sink.speedScale,
        accelerationEnabled: widget.sink.accelerationEnabled,
      );
      if (mapped != Offset.zero) {
        _enqueue(() => widget.sink.moveBy(mapped));
      }
      return;
    }

    final mapped = _motion.mapDelta(
      delta,
      elapsed,
      speedScale: widget.sink.speedScale,
      accelerationEnabled: widget.sink.accelerationEnabled,
    );
    if (mapped != Offset.zero) {
      _enqueue(() => widget.sink.moveBy(mapped));
    }
  }

  void _handleThreeFingerMove(PointerMoveEvent event) {
    if (_threeFingerMode == _ThreeFingerMode.swipeFired ||
        _positions.length < 3) {
      return;
    }

    final centroid = _centroid();
    final delta = centroid - _threeFingerLastCentroid;
    final elapsed = event.timeStamp - _threeFingerLastTime;
    _threeFingerLastCentroid = centroid;
    _threeFingerLastTime = event.timeStamp;
    if (delta == Offset.zero) return;

    if (_threeFingerMode == _ThreeFingerMode.pending) {
      final totalDelta = centroid - _threeFingerStartCentroid;
      if (totalDelta.distance < widget.moveSlop) return;

      final totalElapsed = event.timeStamp - _threeFingerStartTime;
      final seconds = math.max(
        totalElapsed.inMicroseconds / Duration.microsecondsPerSecond,
        0.008,
      );
      final speedX = totalDelta.dx.abs() / seconds;
      final isMostlyHorizontal = totalDelta.dx.abs() >=
          totalDelta.dy.abs() * widget.threeFingerSwipeHorizontalRatio;

      final shouldStartDrag = !isMostlyHorizontal ||
          totalElapsed >= widget.threeFingerSwipeMaxDuration ||
          (totalElapsed >= widget.threeFingerSwipeDecisionWindow &&
              speedX < widget.threeFingerSwipeVelocity);

      if (!shouldStartDrag) {
        return;
      }

      _threeFingerMode = _ThreeFingerMode.dragging;
      widget.onHaptic?.call(TrackpadHapticEvent.dragStart);
      _enqueue(widget.sink.leftDown);
      _motion.reset();
      final mapped = _motion.mapDelta(
        totalDelta,
        elapsed > Duration.zero ? elapsed : const Duration(milliseconds: 16),
        speedScale: widget.sink.speedScale,
        accelerationEnabled: widget.sink.accelerationEnabled,
      );
      if (mapped != Offset.zero) {
        _enqueue(() => widget.sink.moveBy(mapped));
      }
      return;
    }

    if (_threeFingerMode == _ThreeFingerMode.dragging) {
      final mapped = _motion.mapDelta(
        delta,
        elapsed,
        speedScale: widget.sink.speedScale,
        accelerationEnabled: widget.sink.accelerationEnabled,
      );
      if (mapped != Offset.zero) {
        _enqueue(() => widget.sink.moveBy(mapped));
      }
    }
  }

  bool _qualifiesThreeFingerSwipe(Offset totalDelta, Duration totalElapsed) {
    if (totalElapsed > widget.threeFingerSwipeMaxDuration) return false;
    if (totalDelta.dx.abs() < widget.threeFingerSwipeDistance) return false;
    if (totalDelta.dx.abs() <
        totalDelta.dy.abs() * widget.threeFingerSwipeHorizontalRatio) {
      return false;
    }
    final seconds = math.max(
      totalElapsed.inMicroseconds / Duration.microsecondsPerSecond,
      0.008,
    );
    final speedX = totalDelta.dx.abs() / seconds;
    return speedX >= widget.threeFingerSwipeVelocity;
  }

  void _handleTwoFingerMove(PointerMoveEvent event) {
    if (_positions.length != 2) return;
    final centroid = _centroid();
    final span = _twoFingerSpan();
    final centroidDelta = centroid - _twoFingerLastCentroid;
    final previousSpan = _twoFingerLastSpan;
    final elapsed = event.timeStamp - _twoFingerLastMoveTime;
    _twoFingerLastCentroid = centroid;
    _twoFingerLastSpan = span;
    _twoFingerLastMoveTime = event.timeStamp;

    if (_twoFingerMode == _TwoFingerMode.pending) {
      final totalCentroid = centroid - _twoFingerStartCentroid;
      final totalSpanDelta = (span - _twoFingerStartSpan).abs();

      if (widget.sink.canvasLocked) {
        if (totalCentroid.distance < widget.scrollSlop) return;
        _twoFingerMode = _TwoFingerMode.scrolling;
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
        // 两指同向移动（夹角 < 90°）直接进入自然滚动，哪怕食指中指带倾角或轻微张合也不误缩放。
        if (cosAngle > 0.0 && totalCentroid.distance >= widget.scrollSlop) {
          _twoFingerMode = _TwoFingerMode.scrolling;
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
          _twoFingerMode = _TwoFingerMode.pinching;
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
        // 单指刚先上报事件时先短暂等待另一指到位，防止误触发捏合
        return;
      }

      if (totalCentroid.distance < widget.scrollSlop) return;
      _twoFingerMode = _TwoFingerMode.scrolling;
      _twoFingerTapCandidate = false;
      _updateScrollVelocity(totalCentroid, elapsed);
      _applyScroll(totalCentroid);
      return;
    }

    if (_twoFingerMode == _TwoFingerMode.pinching) {
      if (widget.sink.canvasLocked) {
        _twoFingerMode = _TwoFingerMode.scrolling;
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

    if (_twoFingerMode == _TwoFingerMode.scrolling) {
      if (centroidDelta == Offset.zero) return;
      _updateScrollVelocity(centroidDelta, elapsed);
      _applyScroll(centroidDelta);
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
    // RustDesk's wheel protocol maps negative y/x on Windows to content moving
    // up/left, so same-sign finger deltas produce macOS natural scrolling.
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

  void _onPointerUp(PointerUpEvent event) {
    if (!_positions.containsKey(event.pointer)) return;
    _positions.remove(event.pointer);
    _downTimes.remove(event.pointer);

    if (_threeFingerActive) {
      if (_threeFingerMode == _ThreeFingerMode.pending) {
        final totalDelta = _threeFingerLastCentroid - _threeFingerStartCentroid;
        final totalElapsed = event.timeStamp - _threeFingerStartTime;
        if (_qualifiesThreeFingerSwipe(totalDelta, totalElapsed)) {
          _threeFingerMode = _ThreeFingerMode.swipeFired;
          final reverse = totalDelta.dx < 0;
          widget.onHaptic?.call(TrackpadHapticEvent.windowSwitch);
          _enqueue(() => widget.sink.altTab(reverse: reverse));
        }
      }
      if (_positions.isEmpty) {
        final wasDragging = _threeFingerMode == _ThreeFingerMode.dragging;
        _resetSequence(clearPointers: true);
        if (wasDragging) {
          _enqueue(widget.sink.leftUp);
        }
      }
      return;
    }

    if (_multiTouch) {
      if (_positions.isEmpty) {
        final elapsed = event.timeStamp - _multiTouchStartTime;
        final didMove = _twoFingerMode == _TwoFingerMode.scrolling ||
            _twoFingerMode == _TwoFingerMode.pinching;
        final shouldTapRight = _twoFingerTapCandidate &&
            !didMove &&
            elapsed <= widget.twoFingerTapTimeout;
        final shouldMomentum = _twoFingerMode == _TwoFingerMode.scrolling &&
            (event.timeStamp - _twoFingerLastMoveTime) <=
                widget.scrollMomentumLiftWindow &&
            _scrollVelocity.distance >= widget.scrollMomentumMinVelocity;
        final launchVelocity = shouldMomentum ? _scrollVelocity : Offset.zero;
        final keepRemainder = shouldMomentum ? _scrollRemainder : Offset.zero;
        _resetSequence(clearPointers: true);
        if (shouldTapRight) {
          _lastTapUpTime = null;
          _lastTapUpPosition = null;
          widget.onHaptic?.call(TrackpadHapticEvent.rightClick);
          _enqueue(widget.sink.tapRight);
        } else if (shouldMomentum) {
          _scrollRemainder = keepRemainder;
          _startMomentum(launchVelocity);
        }
      } else if (_positions.length == 2) {
        _twoFingerTapCandidate = false;
        _twoFingerMode = _TwoFingerMode.scrolling;
        _twoFingerLastCentroid = _centroid();
        _twoFingerLastSpan = _twoFingerSpan();
        _twoFingerLastMoveTime = event.timeStamp;
      }
      return;
    }

    final wasDragging = _dragActive;
    final wasMoved = _primaryMoved;
    final upPosition = _primaryLast;
    final upTime = event.timeStamp;
    _resetSequence(clearPointers: true);
    if (wasDragging) {
      _lastTapUpTime = null;
      _lastTapUpPosition = null;
      _enqueue(widget.sink.leftUp);
    } else if (!wasMoved) {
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
        _enqueue(widget.sink.doubleTapLeft);
      } else {
        _lastTapUpTime = upTime;
        _lastTapUpPosition = upPosition;
        _enqueue(widget.sink.tapLeft);
      }
    } else {
      _lastTapUpTime = null;
      _lastTapUpPosition = null;
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (!_positions.containsKey(event.pointer)) return;
    _stopMomentum();
    final wasDragging =
        _dragActive || _threeFingerMode == _ThreeFingerMode.dragging;
    _resetSequence(clearPointers: true);
    if (wasDragging) {
      _enqueue(widget.sink.leftUp);
    }
  }

  void _resetSequence({required bool clearPointers}) {
    if (clearPointers) {
      _positions.clear();
      _twoFingerStartPositions.clear();
      _downTimes.clear();
    }
    _primaryPointer = null;
    _primaryMoved = false;
    _dragActive = false;
    _multiTouch = false;
    _twoFingerMode = _TwoFingerMode.none;
    _twoFingerTapCandidate = false;
    _threeFingerActive = false;
    _threeFingerMode = _ThreeFingerMode.none;
    _scrollRemainder = Offset.zero;
    _scrollVelocity = Offset.zero;
    _motion.reset();
  }

  @override
  void dispose() {
    _stopMomentum();
    _momentumTicker.dispose();
    if (_dragActive || _threeFingerMode == _ThreeFingerMode.dragging) {
      _dragActive = false;
      _threeFingerMode = _ThreeFingerMode.none;
      _enqueue(widget.sink.leftUp);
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

class FfiTrackpadInputSink implements TrackpadInputSink {
  FfiTrackpadInputSink(this.ffi);

  final FFI ffi;

  bool get _blocked => ffi.ffiModel.viewOnly || !ffi.inputModel.keyboardPerm;

  @override
  double get speedScale {
    final saved = int.tryParse(
      bind.mainGetLocalOption(key: kKeyTrackpadSpeed),
    );
    final raw = (saved != null &&
            saved >= kMinTrackpadSpeed &&
            saved <= kMaxTrackpadSpeed)
        ? saved
        : ffi.inputModel.trackpadSpeed;
    return (raw / 100.0).clamp(0.1, 10.0).toDouble();
  }

  @override
  bool get accelerationEnabled =>
      bind.mainGetLocalOption(key: kKeyTrackpadAcceleration) == 'Y';

  @override
  bool get canvasLocked => ffi.canvasModel.locked;

  @override
  Future<void> moveBy(Offset delta) async {
    if (_blocked) return;
    final scale = ffi.canvasModel.scale;
    if (!scale.isFinite || scale <= 0) return;
    await ffi.cursorModel.moveRelative(delta / scale);
  }

  @override
  Future<void> tapLeft() async {
    if (_blocked) return;
    await ffi.cursorModel.moveRelative(Offset.zero);
    await ffi.inputModel.tap(MouseButtons.left);
  }

  @override
  Future<void> doubleTapLeft() async {
    await tapLeft();
  }

  @override
  Future<void> tapRight() async {
    if (_blocked) return;
    await ffi.cursorModel.moveRelative(Offset.zero);
    await ffi.inputModel.tap(MouseButtons.right);
  }

  @override
  Future<void> leftDown() async {
    if (_blocked) return;
    await ffi.cursorModel.moveRelative(Offset.zero);
    await ffi.inputModel.tapDown(MouseButtons.left);
  }

  @override
  Future<void> leftUp() async {
    if (_blocked) return;
    await ffi.inputModel.tapUp(MouseButtons.left);
  }

  @override
  Future<void> scrollBy(int dx, int dy) async {
    if (_blocked || (dx == 0 && dy == 0)) return;
    await ffi.inputModel.scroll(dy, x: dx);
  }

  @override
  Future<void> zoomBy(double scaleDelta, Offset focalPoint) async {
    if (ffi.canvasModel.locked) return;
    ffi.canvasModel.updateScale(scaleDelta, focalPoint);
  }

  @override
  Future<void> panBy(Offset delta) async {
    if (ffi.canvasModel.locked) return;
    if (delta.dx != 0) ffi.canvasModel.panX(delta.dx);
    if (delta.dy != 0) ffi.canvasModel.panY(delta.dy);
  }

  @override
  Future<void> altTab({bool reverse = false}) async {
    if (_blocked) return;
    await bind.sessionInputKey(
      sessionId: ffi.sessionId,
      name: 'VK_TAB',
      down: false,
      press: true,
      alt: true,
      ctrl: false,
      shift: reverse,
      command: false,
    );
  }
}
