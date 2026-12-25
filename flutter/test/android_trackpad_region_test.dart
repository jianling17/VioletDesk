import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/widgets/android_trackpad_region.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTrackpadSink implements TrackpadInputSink {
  @override
  double speedScale = 1;

  @override
  bool accelerationEnabled = false;

  @override
  bool canvasLocked = false;

  final List<String> events = [];
  final List<Offset> moves = [];
  final List<Offset> scrolls = [];
  final List<double> zooms = [];
  final List<Offset> pans = [];
  final List<bool> altTabs = [];
  int leftTaps = 0;
  int doubleTaps = 0;
  int rightTaps = 0;
  int leftDowns = 0;
  int leftUps = 0;

  @override
  Future<void> moveBy(Offset delta) async {
    events.add('move');
    moves.add(delta);
  }

  @override
  Future<void> tapLeft() async {
    events.add('tapLeft');
    leftTaps++;
  }

  @override
  Future<void> doubleTapLeft() async {
    events.add('doubleTapLeft');
    doubleTaps++;
  }

  @override
  Future<void> tapRight() async {
    events.add('tapRight');
    rightTaps++;
  }

  @override
  Future<void> leftDown() async {
    events.add('leftDown');
    leftDowns++;
  }

  @override
  Future<void> leftUp() async {
    events.add('leftUp');
    leftUps++;
  }

  @override
  Future<void> scrollBy(int dx, int dy) async {
    events.add('scroll');
    scrolls.add(Offset(dx.toDouble(), dy.toDouble()));
  }

  @override
  Future<void> zoomBy(double scaleDelta, Offset focalPoint) async {
    events.add('zoom');
    zooms.add(scaleDelta);
  }

  @override
  Future<void> panBy(Offset delta) async {
    events.add('pan');
    pans.add(delta);
  }

  @override
  Future<void> altTab({bool reverse = false}) async {
    events.add(reverse ? 'altShiftTab' : 'altTab');
    altTabs.add(reverse);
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
  _FakeTrackpadSink sink, {
  bool naturalScrolling = true,
  void Function(TrackpadHapticEvent event)? onHaptic,
}) {
  return MaterialApp(
    home: Scaffold(
      body: AndroidTrackpadRegion(
        sink: sink,
        naturalScrolling: naturalScrolling,
        onHaptic: onHaptic,
        child: Container(color: Colors.black),
      ),
    ),
  );
}

void main() {
  test('fixed speed is linear by default regardless of finger velocity', () {
    final curve = TrackpadMotionCurve();
    final slow = curve.mapDelta(
      const Offset(2, 0),
      const Duration(milliseconds: 16),
      speedScale: 1.5,
    );
    expect(curve.lastGain, closeTo(1.5, 0.0001));
    expect(slow.dx, closeTo(3.0, 0.0001));

    final fast = curve.mapDelta(
      const Offset(36, 0),
      const Duration(milliseconds: 16),
      speedScale: 1.5,
    );
    expect(curve.lastGain, closeTo(1.5, 0.0001));
    expect(fast.dx, closeTo(54.0, 0.0001));
  });

  test('S-curve dampens micro moves, boosts flicks, and honors speed scale',
      () {
    final slowCurve = TrackpadMotionCurve();
    Offset slowDelta = Offset.zero;
    for (var i = 0; i < 6; i++) {
      slowDelta = slowCurve.mapDelta(
        const Offset(1.5, 0),
        const Duration(milliseconds: 16),
        accelerationEnabled: true,
      );
    }
    expect(slowCurve.lastGain, lessThan(0.85));
    expect(slowDelta.dx, lessThan(1.5));

    final midCurve = TrackpadMotionCurve();
    for (var i = 0; i < 12; i++) {
      midCurve.mapDelta(
        const Offset(11.2, 0),
        const Duration(milliseconds: 16),
        accelerationEnabled: true,
      );
    }
    expect(midCurve.lastGain, greaterThan(1.5));
    expect(midCurve.lastGain, lessThan(2.6));

    final fastCurve = TrackpadMotionCurve();
    Offset fastDelta = Offset.zero;
    for (var i = 0; i < 12; i++) {
      fastDelta = fastCurve.mapDelta(
        const Offset(28, 0),
        const Duration(milliseconds: 16),
        accelerationEnabled: true,
      );
    }
    expect(fastCurve.lastGain, greaterThan(3.0));
    expect(fastDelta.dx, greaterThan(84));

    slowCurve.reset();
    final normal = slowCurve.mapDelta(
      const Offset(12, 0),
      const Duration(milliseconds: 16),
      accelerationEnabled: true,
    );
    slowCurve.reset();
    final doubled = slowCurve.mapDelta(
      const Offset(12, 0),
      const Duration(milliseconds: 16),
      speedScale: 2,
      accelerationEnabled: true,
    );
    expect(doubled.dx, closeTo(normal.dx * 2, 0.001));
  });

  testWidgets('single tap is immediate and quick second tap emits double-tap',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    final tap1 = await _down(
      tester,
      const Offset(300, 300),
      timeStamp: const Duration(milliseconds: 0),
    );
    await tap1.up(timeStamp: const Duration(milliseconds: 40));
    await _flush(tester);
    expect(sink.leftTaps, 1);
    expect(sink.doubleTaps, 0);
    expect(sink.moves, isEmpty);

    final tap2 = await _down(
      tester,
      const Offset(304, 302),
      timeStamp: const Duration(milliseconds: 160),
    );
    await tap2.up(timeStamp: const Duration(milliseconds: 200));
    await _flush(tester);
    expect(sink.leftTaps, 1);
    expect(sink.doubleTaps, 1);

    final tap3 = await _down(
      tester,
      const Offset(304, 302),
      timeStamp: const Duration(milliseconds: 260),
    );
    await tap3.up(timeStamp: const Duration(milliseconds: 290));
    await _flush(tester);
    expect(sink.leftTaps, 2);
    expect(sink.doubleTaps, 1);
    expect(sink.rightTaps, 0);
  });

  testWidgets('one-finger swipe moves relatively without clicking or dragging',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    final gesture = await _down(
      tester,
      const Offset(180, 240),
      timeStamp: const Duration(milliseconds: 0),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(
      const Offset(24, 0),
      timeStamp: const Duration(milliseconds: 16),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(
      const Offset(20, 4),
      timeStamp: const Duration(milliseconds: 32),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up(timeStamp: const Duration(milliseconds: 48));
    await _flush(tester);

    expect(sink.moves, isNotEmpty);
    final total = sink.moves.fold(Offset.zero, (sum, delta) => sum + delta);
    expect(total.dx, greaterThan(0));
    expect(total.dy, greaterThanOrEqualTo(0));
    expect(sink.leftTaps, 0);
    expect(sink.leftDowns, 0);
  });

  testWidgets('short hold then drag holds the left button until release',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    final gesture = await _down(
      tester,
      const Offset(220, 260),
      timeStamp: const Duration(milliseconds: 0),
    );
    await tester.pump(const Duration(milliseconds: 220));
    await gesture.moveBy(
      const Offset(36, 0),
      timeStamp: const Duration(milliseconds: 220),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(
      const Offset(18, 0),
      timeStamp: const Duration(milliseconds: 236),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up(timeStamp: const Duration(milliseconds: 252));
    await _flush(tester);

    expect(sink.leftDowns, 1);
    expect(sink.leftUps, 1);
    expect(sink.leftTaps, 0);
    expect(sink.events.first, 'leftDown');
    expect(sink.events.last, 'leftUp');
    expect(sink.events.where((event) => event == 'move'), isNotEmpty);
  });

  testWidgets('three-finger drag holds left button until all fingers lift',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    final f1 = await _down(
      tester,
      const Offset(200, 260),
      pointer: 10,
      timeStamp: const Duration(milliseconds: 0),
    );
    final f2 = await _down(
      tester,
      const Offset(260, 260),
      pointer: 11,
      timeStamp: const Duration(milliseconds: 0),
    );
    final f3 = await _down(
      tester,
      const Offset(320, 260),
      pointer: 12,
      timeStamp: const Duration(milliseconds: 0),
    );

    await f1.moveBy(
      const Offset(0, 24),
      timeStamp: const Duration(milliseconds: 16),
    );
    await f2.moveBy(
      const Offset(0, 24),
      timeStamp: const Duration(milliseconds: 16),
    );
    await f3.moveBy(
      const Offset(0, 24),
      timeStamp: const Duration(milliseconds: 16),
    );
    await _flush(tester);

    expect(sink.leftDowns, 1);
    expect(sink.leftUps, 0);
    expect(sink.moves, isNotEmpty);

    await f1.moveBy(
      const Offset(18, 12),
      timeStamp: const Duration(milliseconds: 32),
    );
    await f2.moveBy(
      const Offset(18, 12),
      timeStamp: const Duration(milliseconds: 32),
    );
    await f3.moveBy(
      const Offset(18, 12),
      timeStamp: const Duration(milliseconds: 32),
    );
    await f1.up(timeStamp: const Duration(milliseconds: 48));
    await _flush(tester);
    expect(sink.leftUps, 0);

    await f2.up(timeStamp: const Duration(milliseconds: 60));
    await _flush(tester);
    expect(sink.leftUps, 0);

    await f3.up(timeStamp: const Duration(milliseconds: 72));
    await _flush(tester);
    expect(sink.leftUps, 1);
    expect(sink.leftTaps, 0);
    expect(sink.altTabs, isEmpty);
    expect(sink.events.first, 'leftDown');
    expect(sink.events.last, 'leftUp');
  });

  testWidgets('three-finger quick horizontal swipes send Alt+Tab and reverse',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    // 向右三指轻扫 -> Alt + Tab
    var f1 = await _down(
      tester,
      const Offset(180, 300),
      pointer: 20,
      timeStamp: const Duration(milliseconds: 0),
    );
    var f2 = await _down(
      tester,
      const Offset(240, 300),
      pointer: 21,
      timeStamp: const Duration(milliseconds: 0),
    );
    var f3 = await _down(
      tester,
      const Offset(300, 300),
      pointer: 22,
      timeStamp: const Duration(milliseconds: 0),
    );
    await f1.moveBy(const Offset(45, 0),
        timeStamp: const Duration(milliseconds: 20));
    await f2.moveBy(const Offset(45, 0),
        timeStamp: const Duration(milliseconds: 20));
    await f3.moveBy(const Offset(45, 0),
        timeStamp: const Duration(milliseconds: 20));
    await f1.moveBy(const Offset(45, 0),
        timeStamp: const Duration(milliseconds: 40));
    await f2.moveBy(const Offset(45, 0),
        timeStamp: const Duration(milliseconds: 40));
    await f3.moveBy(const Offset(45, 0),
        timeStamp: const Duration(milliseconds: 40));
    await f1.up(timeStamp: const Duration(milliseconds: 55));
    await f2.up(timeStamp: const Duration(milliseconds: 60));
    await f3.up(timeStamp: const Duration(milliseconds: 65));
    await _flush(tester);

    expect(sink.altTabs, [false]);
    expect(sink.leftDowns, 0);
    expect(sink.moves, isEmpty);

    // 向左三指轻扫 -> Alt + Shift + Tab
    f1 = await _down(
      tester,
      const Offset(300, 300),
      pointer: 23,
      timeStamp: const Duration(milliseconds: 200),
    );
    f2 = await _down(
      tester,
      const Offset(360, 300),
      pointer: 24,
      timeStamp: const Duration(milliseconds: 200),
    );
    f3 = await _down(
      tester,
      const Offset(420, 300),
      pointer: 25,
      timeStamp: const Duration(milliseconds: 200),
    );
    await f1.moveBy(const Offset(-90, 0),
        timeStamp: const Duration(milliseconds: 240));
    await f2.moveBy(const Offset(-90, 0),
        timeStamp: const Duration(milliseconds: 240));
    await f3.moveBy(const Offset(-90, 0),
        timeStamp: const Duration(milliseconds: 240));
    await f1.up(timeStamp: const Duration(milliseconds: 260));
    await f2.up(timeStamp: const Duration(milliseconds: 265));
    await f3.up(timeStamp: const Duration(milliseconds: 270));
    await _flush(tester);

    expect(sink.altTabs, [false, true]);
    expect(sink.leftDowns, 0);
    expect(sink.moves, isEmpty);
  });

  testWidgets('two-finger tap sends one right click', (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    final first = await _down(tester, const Offset(250, 280), pointer: 1);
    final second = await _down(tester, const Offset(350, 280), pointer: 2);
    await first.up();
    await second.up();
    await _flush(tester);

    expect(sink.rightTaps, 1);
    expect(sink.leftTaps, 0);
    expect(sink.moves, isEmpty);
  });

  testWidgets(
      'two-finger natural scrolling sends matching deltas and continues with inertia',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    // 双指上推（dy < 0）-> 自然滚动推动内容上滚（wheel y < 0）
    var first = await _down(
      tester,
      const Offset(250, 300),
      pointer: 3,
      timeStamp: const Duration(milliseconds: 0),
    );
    var second = await _down(
      tester,
      const Offset(350, 300),
      pointer: 4,
      timeStamp: const Duration(milliseconds: 0),
    );
    await first.moveBy(const Offset(0, -30),
        timeStamp: const Duration(milliseconds: 16));
    await second.moveBy(const Offset(0, -30),
        timeStamp: const Duration(milliseconds: 16));
    await first.moveBy(const Offset(0, -30),
        timeStamp: const Duration(milliseconds: 32));
    await second.moveBy(const Offset(0, -30),
        timeStamp: const Duration(milliseconds: 32));
    await first.up(timeStamp: const Duration(milliseconds: 40));
    await second.up(timeStamp: const Duration(milliseconds: 40));
    await _flush(tester);

    final countAtLift = sink.scrolls.length;
    expect(countAtLift, greaterThan(0));
    expect(sink.scrolls.last.dy, lessThan(0));
    expect(sink.scrolls.last.dx, 0);

    // 释放后惯性继续触发滚动
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(sink.scrolls.length, greaterThan(countAtLift));
    expect(sink.scrolls.last.dy, lessThan(0));

    // 再次轻触立即打断惯性
    final stopTouch = await _down(
      tester,
      const Offset(300, 300),
      pointer: 7,
      timeStamp: const Duration(milliseconds: 200),
    );
    final countWhenStopped = sink.scrolls.length;
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(sink.scrolls.length, countWhenStopped);
    await stopTouch.cancel();
    await _flush(tester);

    // 双指左推（dx < 0）-> 自然滚动推动内容左移（wheel x < 0）
    first = await _down(
      tester,
      const Offset(350, 250),
      pointer: 5,
      timeStamp: const Duration(milliseconds: 400),
    );
    second = await _down(
      tester,
      const Offset(450, 250),
      pointer: 6,
      timeStamp: const Duration(milliseconds: 400),
    );
    await first.moveBy(const Offset(-28, 0),
        timeStamp: const Duration(milliseconds: 416));
    await second.moveBy(const Offset(-28, 0),
        timeStamp: const Duration(milliseconds: 416));
    await first.up(timeStamp: const Duration(milliseconds: 520));
    await second.up(timeStamp: const Duration(milliseconds: 520));
    await _flush(tester);

    expect(sink.scrolls.last.dx, lessThan(0));
    expect(sink.scrolls.last.dy, 0);
    expect(sink.rightTaps, 0);
    expect(sink.moves, isEmpty);
  });

  testWidgets('two-finger pinch zooms remote canvas without scrolling (UU style)',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    final f1 = await _down(
      tester,
      const Offset(240, 300),
      pointer: 30,
      timeStamp: const Duration(milliseconds: 0),
    );
    final f2 = await _down(
      tester,
      const Offset(360, 300),
      pointer: 31,
      timeStamp: const Duration(milliseconds: 0),
    );

    // 双指对称张开 60px -> 触发放大缩放，不触发滚动与右键
    await f1.moveBy(const Offset(-30, 0),
        timeStamp: const Duration(milliseconds: 16));
    await f2.moveBy(const Offset(30, 0),
        timeStamp: const Duration(milliseconds: 16));
    await f1.moveBy(const Offset(-15, 0),
        timeStamp: const Duration(milliseconds: 32));
    await f2.moveBy(const Offset(15, 0),
        timeStamp: const Duration(milliseconds: 32));
    await f1.up(timeStamp: const Duration(milliseconds: 48));
    await f2.up(timeStamp: const Duration(milliseconds: 48));
    await _flush(tester);

    expect(sink.zooms, isNotEmpty);
    expect(sink.zooms.every((factor) => factor > 1.0), isTrue);
    expect(sink.scrolls, isEmpty);
    expect(sink.rightTaps, 0);
    expect(sink.moves, isEmpty);
  });

  testWidgets(
      'trackpad emits haptic cues only for drag, right click, and window switch',
      (tester) async {
    final sink = _FakeTrackpadSink();
    final haptics = <TrackpadHapticEvent>[];
    await tester.pumpWidget(_host(sink, onHaptic: haptics.add));

    // Normal move -> no haptic
    final move = await _down(tester, const Offset(100, 100), pointer: 40);
    await move.moveBy(const Offset(24, 0),
        timeStamp: const Duration(milliseconds: 16));
    await move.up(timeStamp: const Duration(milliseconds: 32));
    await _flush(tester);
    expect(haptics, isEmpty);

    // Two-finger tap -> rightClick
    final r1 = await _down(tester, const Offset(150, 150),
        pointer: 41, timeStamp: const Duration(milliseconds: 100));
    final r2 = await _down(tester, const Offset(200, 150),
        pointer: 42, timeStamp: const Duration(milliseconds: 110));
    await r1.up(timeStamp: const Duration(milliseconds: 150));
    await r2.up(timeStamp: const Duration(milliseconds: 160));
    await _flush(tester);
    expect(haptics, [TrackpadHapticEvent.rightClick]);

    // Hold-to-drag -> dragStart
    final d = await _down(tester, const Offset(120, 120),
        pointer: 43, timeStamp: const Duration(milliseconds: 300));
    await d.moveBy(const Offset(20, 0),
        timeStamp: const Duration(milliseconds: 520));
    await d.up(timeStamp: const Duration(milliseconds: 600));
    await _flush(tester);
    expect(haptics, [
      TrackpadHapticEvent.rightClick,
      TrackpadHapticEvent.dragStart,
    ]);

    // Three-finger horizontal swipe -> windowSwitch
    final s1 = await _down(tester, const Offset(100, 200),
        pointer: 44, timeStamp: const Duration(milliseconds: 800));
    final s2 = await _down(tester, const Offset(140, 200),
        pointer: 45, timeStamp: const Duration(milliseconds: 800));
    final s3 = await _down(tester, const Offset(180, 200),
        pointer: 46, timeStamp: const Duration(milliseconds: 800));
    await s1.moveBy(const Offset(90, 0),
        timeStamp: const Duration(milliseconds: 890));
    await s2.moveBy(const Offset(90, 0),
        timeStamp: const Duration(milliseconds: 890));
    await s3.moveBy(const Offset(90, 0),
        timeStamp: const Duration(milliseconds: 890));
    await s1.up(timeStamp: const Duration(milliseconds: 910));
    await s2.up(timeStamp: const Duration(milliseconds: 910));
    await s3.up(timeStamp: const Duration(milliseconds: 910));
    await _flush(tester);
    expect(haptics, [
      TrackpadHapticEvent.rightClick,
      TrackpadHapticEvent.dragStart,
      TrackpadHapticEvent.windowSwitch,
    ]);
  });

  testWidgets(
      'angled two-finger vertical scroll with staggered finger still scrolls without pinching',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    // 模拟横屏下食指和中指存在明显倾角（y 差 35px）且先滑一指再带动另一指，伴随轻微张开
    final indexFinger = await _down(
      tester,
      const Offset(260, 260),
      pointer: 60,
      timeStamp: const Duration(milliseconds: 0),
    );
    final middleFinger = await _down(
      tester,
      const Offset(305, 225),
      pointer: 61,
      timeStamp: const Duration(milliseconds: 0),
    );

    // 食指先行向上移动 46px（模拟单指抢跑上报）
    await indexFinger.moveBy(const Offset(-12, -46),
        timeStamp: const Duration(milliseconds: 16));
    // 中指略微滞后并略微偏斜同向向上移动
    await middleFinger.moveBy(const Offset(10, -40),
        timeStamp: const Duration(milliseconds: 24));
    await indexFinger.moveBy(const Offset(-6, -34),
        timeStamp: const Duration(milliseconds: 40));
    await middleFinger.moveBy(const Offset(6, -34),
        timeStamp: const Duration(milliseconds: 40));
    await indexFinger.up(timeStamp: const Duration(milliseconds: 56));
    await middleFinger.up(timeStamp: const Duration(milliseconds: 56));
    await _flush(tester);

    expect(sink.scrolls, isNotEmpty);
    expect(sink.scrolls.any((s) => s.dy < 0), isTrue);
    expect(sink.zooms, isEmpty);
  });

  testWidgets('locked canvas in trackpad mode routes two-finger moves to scroll',
      (tester) async {
    final sink = _FakeTrackpadSink()..canvasLocked = true;
    await tester.pumpWidget(_host(sink));

    final f1 = await _down(
      tester,
      const Offset(240, 280),
      pointer: 70,
      timeStamp: const Duration(milliseconds: 0),
    );
    final f2 = await _down(
      tester,
      const Offset(340, 280),
      pointer: 71,
      timeStamp: const Duration(milliseconds: 0),
    );
    await f1.moveBy(const Offset(-16, 36),
        timeStamp: const Duration(milliseconds: 16));
    await f2.moveBy(const Offset(16, 36),
        timeStamp: const Duration(milliseconds: 16));
    await f1.up(timeStamp: const Duration(milliseconds: 40));
    await f2.up(timeStamp: const Duration(milliseconds: 40));
    await _flush(tester);

    expect(sink.zooms, isEmpty);
    expect(sink.pans, isEmpty);
    expect(sink.scrolls, isNotEmpty);
    expect(sink.scrolls.any((s) => s.dy > 0), isTrue);
  });
}
