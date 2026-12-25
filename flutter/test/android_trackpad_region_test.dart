import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/widgets/android_trackpad_region.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTrackpadSink implements TrackpadInputSink {
  @override
  double speedScale = 1;

  final List<String> events = [];
  final List<Offset> moves = [];
  final List<Offset> scrolls = [];
  int leftTaps = 0;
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
}

Future<void> _flush(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
}

Widget _host(_FakeTrackpadSink sink) {
  return MaterialApp(
    home: Scaffold(
      body: AndroidTrackpadRegion(
        sink: sink,
        child: Container(color: Colors.black),
      ),
    ),
  );
}

void main() {
  test('motion curve accelerates gradually and honors speed scale', () {
    final curve = TrackpadMotionCurve();
    final first = curve.mapDelta(
      const Offset(12, 0),
      const Duration(milliseconds: 16),
    );
    final firstGain = curve.lastGain;
    final second = curve.mapDelta(
      const Offset(12, 0),
      const Duration(milliseconds: 16),
    );

    expect(first.dx, greaterThan(12));
    expect(second.dx, greaterThan(first.dx));
    expect(curve.lastGain, greaterThan(firstGain));

    curve.reset();
    final normal = curve.mapDelta(
      const Offset(12, 0),
      const Duration(milliseconds: 16),
    );
    curve.reset();
    final doubled = curve.mapDelta(
      const Offset(12, 0),
      const Duration(milliseconds: 16),
      speedScale: 2,
    );
    expect(doubled.dx, closeTo(normal.dx * 2, 0.001));
  });

  testWidgets('single taps click at the current cursor, including double tap',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    await (await tester.startGesture(const Offset(300, 300))).up();
    await _flush(tester);
    expect(sink.leftTaps, 1);
    expect(sink.moves, isEmpty);

    await (await tester.startGesture(const Offset(300, 300))).up();
    await (await tester.startGesture(const Offset(300, 300))).up();
    await _flush(tester);
    expect(sink.leftTaps, 3);
    expect(sink.rightTaps, 0);
  });

  testWidgets('one-finger swipe moves relatively without clicking or dragging',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    final gesture = await tester.startGesture(const Offset(180, 240));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(24, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(20, 4));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await _flush(tester);

    expect(sink.moves, isNotEmpty);
    final total = sink.moves.fold(Offset.zero, (sum, delta) => sum + delta);
    expect(total.dx, greaterThan(0));
    expect(total.dy, greaterThanOrEqualTo(0));
    expect(total.dx, isNot(closeTo(224, 0.01)));
    expect(sink.leftTaps, 0);
    expect(sink.leftDowns, 0);
  });

  testWidgets('short hold then drag holds the left button until release',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    final gesture = await tester.startGesture(const Offset(220, 260));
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

  testWidgets('two-finger tap sends one right click', (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    final first = await tester.startGesture(const Offset(250, 280), pointer: 1);
    final second =
        await tester.startGesture(const Offset(350, 280), pointer: 2);
    await first.up();
    await second.up();
    await _flush(tester);

    expect(sink.rightTaps, 1);
    expect(sink.leftTaps, 0);
    expect(sink.moves, isEmpty);
  });

  testWidgets('two-finger swipe scrolls vertically and horizontally',
      (tester) async {
    final sink = _FakeTrackpadSink();
    await tester.pumpWidget(_host(sink));

    var first = await tester.startGesture(const Offset(250, 250), pointer: 3);
    var second = await tester.startGesture(const Offset(350, 250), pointer: 4);
    await first.moveBy(const Offset(0, 25));
    await second.moveBy(const Offset(0, 25));
    await first.up();
    await second.up();
    await _flush(tester);

    expect(sink.scrolls, isNotEmpty);
    expect(sink.scrolls.last.dy, greaterThan(0));
    expect(sink.scrolls.last.dx, 0);

    first = await tester.startGesture(const Offset(250, 250), pointer: 5);
    second = await tester.startGesture(const Offset(350, 250), pointer: 6);
    await first.moveBy(const Offset(20, 0));
    await second.moveBy(const Offset(20, 0));
    await first.up();
    await second.up();
    await _flush(tester);

    expect(sink.scrolls.last.dx, greaterThan(0));
    expect(sink.scrolls.last.dy, 0);
    expect(sink.rightTaps, 0);
    expect(sink.moves, isEmpty);
  });
}
