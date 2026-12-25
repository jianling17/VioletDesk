import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/widgets/android_touch_mode_region.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTouchSink implements TouchModeInputSink {
  @override
  bool canvasLocked = false;

  @override
  bool multiTouchEnabled = true;

  @override
  bool isPeerMobile = false;

  @override
  bool relativeMouseMode = false;

  final List<Offset> leftTaps = [];
  final List<Offset> doubleTaps = [];
  final List<Offset> rightTaps = [];
  final List<Offset> dragStarts = [];
  final List<Offset> dragDeltas = [];
  int dragEnds = 0;
  final List<Offset> scrolls = [];
  final List<double> zooms = [];
  final List<Offset> pans = [];

  @override
  Future<void> tapLeftAt(Offset localPosition) async {
    leftTaps.add(localPosition);
  }

  @override
  Future<void> doubleTapLeftAt(Offset localPosition) async {
    doubleTaps.add(localPosition);
  }

  @override
  Future<void> tapRightAt(Offset localPosition) async {
    rightTaps.add(localPosition);
  }

  @override
  Future<bool> beginDragAt(Offset localPosition) async {
    dragStarts.add(localPosition);
    return true;
  }

  @override
  Future<void> updateDrag(Offset delta, Offset localPosition) async {
    dragDeltas.add(delta);
  }

  @override
  Future<void> endDrag() async {
    dragEnds++;
  }

  @override
  Future<void> scrollBy(int dx, int dy) async {
    scrolls.add(Offset(dx.toDouble(), dy.toDouble()));
  }

  @override
  Future<void> zoomBy(double scaleDelta, Offset focalPoint) async {
    zooms.add(scaleDelta);
  }

  @override
  Future<void> panBy(Offset delta) async {
    pans.add(delta);
  }
}

Future<void> _flush(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
}

Future<TestGesture> _down(
  WidgetTester tester,
  Offset position, {
  int? pointer,
  Duration timeStamp = Duration.zero,
}) async {
  final gesture = await tester.createGesture(
    pointer: pointer,
    kind: PointerDeviceKind.touch,
  );
  await gesture.down(position, timeStamp: timeStamp);
  return gesture;
}

Widget _host(
  _FakeTouchSink sink, {
  void Function(TouchModeHapticEvent event)? onHaptic,
}) {
  return MaterialApp(
    home: Scaffold(
      body: AndroidTouchModeRegion(
        sink: sink,
        onHaptic: onHaptic,
        child: Container(color: Colors.black),
      ),
    ),
  );
}

void main() {
  testWidgets('same-direction two-finger swipe scrolls without pinching',
      (tester) async {
    final sink = _FakeTouchSink();
    await tester.pumpWidget(_host(sink));

    // 斜向食指+中指略带轻微外扩，但总体同向向上滑动
    final f1 = await _down(
      tester,
      const Offset(240, 260),
      pointer: 1,
      timeStamp: const Duration(milliseconds: 0),
    );
    final f2 = await _down(
      tester,
      const Offset(295, 230),
      pointer: 2,
      timeStamp: const Duration(milliseconds: 0),
    );
    await f1.moveBy(const Offset(-8, -32),
        timeStamp: const Duration(milliseconds: 16));
    await f2.moveBy(const Offset(10, -28),
        timeStamp: const Duration(milliseconds: 20));
    await f1.moveBy(const Offset(-4, -30),
        timeStamp: const Duration(milliseconds: 36));
    await f2.moveBy(const Offset(4, -30),
        timeStamp: const Duration(milliseconds: 40));
    await f1.up(timeStamp: const Duration(milliseconds: 50));
    await f2.up(timeStamp: const Duration(milliseconds: 50));
    await _flush(tester);

    expect(sink.scrolls, isNotEmpty);
    expect(sink.scrolls.any((s) => s.dy < 0), isTrue);
    expect(sink.zooms, isEmpty);
    expect(sink.dragStarts, isEmpty);
    expect(sink.leftTaps, isEmpty);
  });

  testWidgets('opposite-direction two-finger pinch zooms without scrolling',
      (tester) async {
    final sink = _FakeTouchSink();
    await tester.pumpWidget(_host(sink));

    final f1 = await _down(
      tester,
      const Offset(240, 280),
      pointer: 3,
      timeStamp: const Duration(milliseconds: 0),
    );
    final f2 = await _down(
      tester,
      const Offset(340, 280),
      pointer: 4,
      timeStamp: const Duration(milliseconds: 0),
    );
    await f1.moveBy(const Offset(-20, 4),
        timeStamp: const Duration(milliseconds: 16));
    await f2.moveBy(const Offset(22, -4),
        timeStamp: const Duration(milliseconds: 16));
    await f1.moveBy(const Offset(-16, 2),
        timeStamp: const Duration(milliseconds: 32));
    await f2.moveBy(const Offset(16, -2),
        timeStamp: const Duration(milliseconds: 32));
    await f1.up(timeStamp: const Duration(milliseconds: 48));
    await f2.up(timeStamp: const Duration(milliseconds: 48));
    await _flush(tester);

    expect(sink.zooms, isNotEmpty);
    expect(sink.zooms.every((z) => z > 1.0), isTrue);
    expect(sink.scrolls, isEmpty);
  });

  testWidgets(
      'locked canvas forces two-finger swipe to scroll even with opposing drift',
      (tester) async {
    final sink = _FakeTouchSink()..canvasLocked = true;
    await tester.pumpWidget(_host(sink));

    final f1 = await _down(
      tester,
      const Offset(240, 280),
      pointer: 5,
      timeStamp: const Duration(milliseconds: 0),
    );
    final f2 = await _down(
      tester,
      const Offset(340, 280),
      pointer: 6,
      timeStamp: const Duration(milliseconds: 0),
    );
    await f1.moveBy(const Offset(-18, 36),
        timeStamp: const Duration(milliseconds: 16));
    await f2.moveBy(const Offset(18, 36),
        timeStamp: const Duration(milliseconds: 16));
    await f1.up(timeStamp: const Duration(milliseconds: 40));
    await f2.up(timeStamp: const Duration(milliseconds: 40));
    await _flush(tester);

    expect(sink.zooms, isEmpty);
    expect(sink.pans, isEmpty);
    expect(sink.scrolls, isNotEmpty);
    expect(sink.scrolls.any((s) => s.dy > 0), isTrue);
  });

  testWidgets('single tap, double tap, long press right click, and two-finger tap',
      (tester) async {
    final sink = _FakeTouchSink();
    final haptics = <TouchModeHapticEvent>[];
    await tester.pumpWidget(_host(sink, onHaptic: haptics.add));

    final t1 = await _down(
      tester,
      const Offset(100, 120),
      pointer: 10,
      timeStamp: const Duration(milliseconds: 0),
    );
    await t1.up(timeStamp: const Duration(milliseconds: 30));
    await _flush(tester);
    expect(sink.leftTaps, [const Offset(100, 120)]);

    final t2 = await _down(
      tester,
      const Offset(104, 122),
      pointer: 11,
      timeStamp: const Duration(milliseconds: 140),
    );
    await t2.up(timeStamp: const Duration(milliseconds: 170));
    await _flush(tester);
    expect(sink.doubleTaps, [const Offset(104, 122)]);

    final lp = await _down(
      tester,
      const Offset(200, 220),
      pointer: 12,
      timeStamp: const Duration(milliseconds: 400),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await lp.up(timeStamp: const Duration(milliseconds: 900));
    await _flush(tester);
    expect(sink.rightTaps, [const Offset(200, 220)]);
    expect(haptics, [TouchModeHapticEvent.rightClick]);

    final r1 = await _down(
      tester,
      const Offset(250, 250),
      pointer: 13,
      timeStamp: const Duration(milliseconds: 1200),
    );
    final r2 = await _down(
      tester,
      const Offset(320, 250),
      pointer: 14,
      timeStamp: const Duration(milliseconds: 1210),
    );
    await r1.up(timeStamp: const Duration(milliseconds: 1260));
    await r2.up(timeStamp: const Duration(milliseconds: 1270));
    await _flush(tester);
    expect(sink.rightTaps.length, 2);
  });

  testWidgets('three-finger gesture safely releases drag without scrolling',
      (tester) async {
    final sink = _FakeTouchSink();
    await tester.pumpWidget(_host(sink));

    final f1 = await _down(
      tester,
      const Offset(200, 260),
      pointer: 20,
      timeStamp: const Duration(milliseconds: 0),
    );
    await f1.moveBy(const Offset(24, 0),
        timeStamp: const Duration(milliseconds: 16));
    await _flush(tester);
    expect(sink.dragStarts.length, 1);

    final f2 = await _down(
      tester,
      const Offset(260, 260),
      pointer: 21,
      timeStamp: const Duration(milliseconds: 30),
    );
    final f3 = await _down(
      tester,
      const Offset(320, 260),
      pointer: 22,
      timeStamp: const Duration(milliseconds: 36),
    );
    await f1.moveBy(const Offset(0, -60),
        timeStamp: const Duration(milliseconds: 60));
    await f2.moveBy(const Offset(0, -60),
        timeStamp: const Duration(milliseconds: 60));
    await f3.moveBy(const Offset(0, -60),
        timeStamp: const Duration(milliseconds: 60));
    await f1.up(timeStamp: const Duration(milliseconds: 90));
    await f2.up(timeStamp: const Duration(milliseconds: 95));
    await f3.up(timeStamp: const Duration(milliseconds: 100));
    await _flush(tester);

    expect(sink.dragEnds, 1);
    expect(sink.scrolls, isEmpty);
    expect(sink.zooms, isEmpty);
  });

  testWidgets('disabling multi-touch ignores two-finger scroll and pinch',
      (tester) async {
    final sink = _FakeTouchSink()..multiTouchEnabled = false;
    await tester.pumpWidget(_host(sink));

    final f1 = await _down(
      tester,
      const Offset(240, 260),
      pointer: 30,
      timeStamp: const Duration(milliseconds: 0),
    );
    final f2 = await _down(
      tester,
      const Offset(320, 260),
      pointer: 31,
      timeStamp: const Duration(milliseconds: 0),
    );
    await f1.moveBy(const Offset(0, -40),
        timeStamp: const Duration(milliseconds: 16));
    await f2.moveBy(const Offset(0, -40),
        timeStamp: const Duration(milliseconds: 16));
    await f1.up(timeStamp: const Duration(milliseconds: 40));
    await f2.up(timeStamp: const Duration(milliseconds: 40));
    await _flush(tester);

    expect(sink.scrolls, isEmpty);
    expect(sink.zooms, isEmpty);
    expect(sink.rightTaps, isEmpty);
  });
}
