import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/model.dart';

abstract class TrackpadInputSink {
  double get speedScale;

  Future<void> moveBy(Offset delta);

  Future<void> tapLeft();

  Future<void> tapRight();

  Future<void> leftDown();

  Future<void> leftUp();

  Future<void> scrollBy(int dx, int dy);
}

class TrackpadMotionCurve {
  TrackpadMotionCurve({
    double baseSensitivity = 1.15,
    double accelerationGain = 0.9,
    double accelerationVelocity = 1100,
    double velocitySmoothing = 0.04,
  })  : _baseSensitivity = baseSensitivity,
        _accelerationGain = accelerationGain,
        _accelerationVelocity = accelerationVelocity,
        _velocitySmoothing = velocitySmoothing;

  final double _baseSensitivity;
  final double _accelerationGain;
  final double _accelerationVelocity;
  final double _velocitySmoothing;

  Offset _velocity = Offset.zero;
  double _lastGain = 1;

  double get lastGain => _lastGain;

  Offset mapDelta(
    Offset delta,
    Duration elapsed, {
    double speedScale = 1,
  }) {
    if (delta == Offset.zero) return Offset.zero;

    final seconds = (elapsed.inMicroseconds / Duration.microsecondsPerSecond)
        .clamp(0.008, 0.05)
        .toDouble();
    final instantVelocity = delta / seconds;
    final blend = 1 - math.exp(-seconds / _velocitySmoothing);
    _velocity = _velocity * (1 - blend) + instantVelocity * blend;

    final acceleration =
        1 - math.exp(-_velocity.distance / _accelerationVelocity);
    _lastGain = (_baseSensitivity + _accelerationGain * acceleration) *
        speedScale.clamp(0.1, 10.0).toDouble();
    return delta * _lastGain;
  }

  void reset() {
    _velocity = Offset.zero;
    _lastGain = 1;
  }
}

class AndroidTrackpadRegion extends StatefulWidget {
  const AndroidTrackpadRegion({
    super.key,
    required this.sink,
    required this.child,
    this.moveSlop = 10,
    this.scrollSlop = 12,
    this.dragHoldDelay = const Duration(milliseconds: 180),
    this.twoFingerTapTimeout = const Duration(milliseconds: 350),
    this.scrollStep = 18,
  });

  final TrackpadInputSink sink;
  final Widget child;
  final double moveSlop;
  final double scrollSlop;
  final Duration dragHoldDelay;
  final Duration twoFingerTapTimeout;
  final double scrollStep;

  @override
  State<AndroidTrackpadRegion> createState() => _AndroidTrackpadRegionState();
}

class _AndroidTrackpadRegionState extends State<AndroidTrackpadRegion> {
  final Map<int, Offset> _positions = {};
  final Map<int, Duration> _downTimes = {};
  final TrackpadMotionCurve _motion = TrackpadMotionCurve();

  int? _primaryPointer;
  Offset _primaryDown = Offset.zero;
  Offset _primaryLast = Offset.zero;
  Duration _primaryDownTime = Duration.zero;
  Duration _primaryLastTime = Duration.zero;
  bool _primaryMoved = false;
  bool _dragActive = false;

  bool _multiTouch = false;
  bool _twoFingerMoved = false;
  bool _twoFingerTapCandidate = false;
  Offset _twoFingerStartCentroid = Offset.zero;
  Offset _twoFingerLastCentroid = Offset.zero;
  Duration _multiTouchStartTime = Duration.zero;
  Offset _scrollRemainder = Offset.zero;

  Future<void> _pending = Future<void>.value();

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

  void _onPointerDown(PointerDownEvent event) {
    if (!_isSupportedPointer(event.kind) ||
        event.buttons & kPrimaryMouseButton == 0) {
      return;
    }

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
      _twoFingerMoved = false;
      _twoFingerTapCandidate = false;
      _scrollRemainder = Offset.zero;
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
      _twoFingerMoved = false;
      _twoFingerStartCentroid = _centroid();
      _twoFingerLastCentroid = _twoFingerStartCentroid;
      _scrollRemainder = Offset.zero;
      _motion.reset();
      return;
    }

    _multiTouch = true;
    _twoFingerTapCandidate = false;
    _twoFingerMoved = true;
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_positions.containsKey(event.pointer)) return;
    _positions[event.pointer] = event.localPosition;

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
        _enqueue(widget.sink.leftDown);
      }
      _motion.reset();
      final mapped = _motion.mapDelta(
        totalDelta,
        elapsed,
        speedScale: widget.sink.speedScale,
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
    );
    if (mapped != Offset.zero) {
      _enqueue(() => widget.sink.moveBy(mapped));
    }
  }

  void _handleTwoFingerMove(PointerMoveEvent event) {
    if (_positions.length != 2) return;
    final centroid = _centroid();
    final delta = centroid - _twoFingerLastCentroid;
    _twoFingerLastCentroid = centroid;
    if (delta == Offset.zero) return;

    if (!_twoFingerMoved) {
      final totalDelta = centroid - _twoFingerStartCentroid;
      if (totalDelta.distance < widget.scrollSlop) return;
      _twoFingerMoved = true;
      _twoFingerTapCandidate = false;
      _applyScroll(totalDelta);
      return;
    }
    _applyScroll(delta);
  }

  void _applyScroll(Offset delta) {
    _scrollRemainder += delta;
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

    if (_multiTouch) {
      if (_positions.isEmpty) {
        final elapsed = event.timeStamp - _multiTouchStartTime;
        final shouldTapRight = _twoFingerTapCandidate &&
            !_twoFingerMoved &&
            elapsed <= widget.twoFingerTapTimeout;
        _resetSequence(clearPointers: true);
        if (shouldTapRight) {
          _enqueue(widget.sink.tapRight);
        }
      } else if (_positions.length == 2) {
        _twoFingerTapCandidate = false;
        _twoFingerMoved = true;
        _twoFingerLastCentroid = _centroid();
      }
      return;
    }

    final wasDragging = _dragActive;
    final wasMoved = _primaryMoved;
    _resetSequence(clearPointers: true);
    if (wasDragging) {
      _enqueue(widget.sink.leftUp);
    } else if (!wasMoved) {
      _enqueue(widget.sink.tapLeft);
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (!_positions.containsKey(event.pointer)) return;
    final wasDragging = _dragActive;
    _resetSequence(clearPointers: true);
    if (wasDragging) {
      _enqueue(widget.sink.leftUp);
    }
  }

  void _resetSequence({required bool clearPointers}) {
    if (clearPointers) {
      _positions.clear();
      _downTimes.clear();
    }
    _primaryPointer = null;
    _primaryMoved = false;
    _dragActive = false;
    _multiTouch = false;
    _twoFingerMoved = false;
    _twoFingerTapCandidate = false;
    _scrollRemainder = Offset.zero;
    _motion.reset();
  }

  @override
  void dispose() {
    if (_dragActive) {
      _dragActive = false;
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
  double get speedScale =>
      (ffi.inputModel.trackpadSpeed / 100.0).clamp(0.1, 10.0).toDouble();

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
}
