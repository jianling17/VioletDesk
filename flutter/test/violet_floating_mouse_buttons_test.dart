import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/violet/widgets/violet_floating_mouse_buttons.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMouseButtonsSink implements MouseButtonsInputSink {
  final List<String> events = [];
  final List<Offset> scrolls = [];

  @override
  Future<void> buttonDown(MouseButtons button) async {
    events.add('down:${button.name}');
  }

  @override
  Future<void> buttonUp(MouseButtons button) async {
    events.add('up:${button.name}');
  }

  @override
  Future<void> scrollBy(int dx, int dy) async {
    scrolls.add(Offset(dx.toDouble(), dy.toDouble()));
  }
}

void main() {
  test('VioletMouseButtonsLayout defaults and JSON round-trip', () {
    final defaults = VioletMouseButtonsLayout.defaults();
    expect(defaults.positionOf(VioletMouseButtonId.left).dx,
        lessThan(defaults.positionOf(VioletMouseButtonId.right).dx));
    expect(defaults.positionOf(VioletMouseButtonId.right).dx, lessThan(0.5));
    expect(defaults.positionOf(VioletMouseButtonId.middle).dx, greaterThan(0.7));
    expect(defaults.positionOf(VioletMouseButtonId.wheel).dx,
        greaterThan(defaults.positionOf(VioletMouseButtonId.middle).dx));

    final updated = defaults.withPosition(
      VioletMouseButtonId.left,
      const Offset(0.2, 0.7),
    );
    final decoded = VioletMouseButtonsLayout.decode(updated.encode());
    expect(decoded.positionOf(VioletMouseButtonId.left).dx, closeTo(0.2, 0.001));
    expect(decoded.positionOf(VioletMouseButtonId.left).dy, closeTo(0.7, 0.001));
  });

  testWidgets('floating buttons dispatch down/up and wheel strip scrolls',
      (tester) async {
    final sink = _FakeMouseButtonsSink();
    var layout = VioletMouseButtonsLayout.defaults();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 900,
            height: 420,
            child: VioletFloatingMouseButtonsLayer(
              visible: true,
              sink: sink,
              layout: layout,
              onLayoutChanged: (next) => layout = next,
            ),
          ),
        ),
      ),
    );

    final leftCenter =
        tester.getCenter(find.byKey(const ValueKey('violet-mouse-btn-left')));
    final leftTap = await tester.createGesture(
      pointer: 1,
      kind: PointerDeviceKind.touch,
    );
    await leftTap.down(leftCenter);
    await tester.pump(const Duration(milliseconds: 80));
    await leftTap.up();
    await tester.pump();
    expect(sink.events, ['down:left', 'up:left']);

    final midCenter =
        tester.getCenter(find.byKey(const ValueKey('violet-mouse-btn-middle')));
    final midTap = await tester.createGesture(
      pointer: 2,
      kind: PointerDeviceKind.touch,
    );
    await midTap.down(midCenter);
    await tester.pump(const Duration(milliseconds: 80));
    await midTap.up();
    await tester.pump();
    expect(sink.events.sublist(2), ['down:wheel', 'up:wheel']);

    final thumbFinder = find.byKey(const ValueKey('violet-mouse-wheel-thumb'));
    final thumbBeforeY = tester.getCenter(thumbFinder).dy;
    final wheelCenter =
        tester.getCenter(find.byKey(const ValueKey('violet-mouse-btn-wheel')));
    final wheelSwipe = await tester.createGesture(
      pointer: 3,
      kind: PointerDeviceKind.touch,
    );
    await wheelSwipe.down(wheelCenter);
    await wheelSwipe.moveBy(const Offset(0, -36));
    await tester.pump();
    // 物理鼠标滚轮方向：滑块向上拨动（y 变小）-> 发送正值 +y 滚轮（向上滚）
    expect(tester.getCenter(thumbFinder).dy, lessThan(thumbBeforeY - 8));
    expect(sink.scrolls, isNotEmpty);
    expect(sink.scrolls.any((s) => s.dy > 0), isTrue);

    await wheelSwipe.up();
    await tester.pumpAndSettle();
    // 松手后滑块平滑回中
    expect(tester.getCenter(thumbFinder).dy, closeTo(thumbBeforeY, 0.5));
  });

  testWidgets('long-press unlocks dragging and persists updated button position',
      (tester) async {
    final sink = _FakeMouseButtonsSink();
    VioletMouseButtonsLayout? savedLayout;
    final initial = VioletMouseButtonsLayout.defaults();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 900,
            height: 420,
            child: VioletFloatingMouseButtonsLayer(
              visible: true,
              sink: sink,
              layout: initial,
              longPressDragDelay: const Duration(milliseconds: 250),
              onLayoutChanged: (next) => savedLayout = next,
            ),
          ),
        ),
      ),
    );

    final rightFinder = find.byKey(const ValueKey('violet-mouse-btn-right'));
    final beforeCenter = tester.getCenter(rightFinder);
    final drag = await tester.createGesture(
      pointer: 4,
      kind: PointerDeviceKind.touch,
    );
    await drag.down(beforeCenter);
    await tester.pump(const Duration(milliseconds: 300));
    // 长按解锁拖动后应已自动释放远程按键，避免卡键
    expect(sink.events, ['down:right', 'up:right']);

    await drag.moveBy(const Offset(90, -60));
    await tester.pump();
    await drag.up();
    await tester.pump();

    expect(savedLayout, isNotNull);
    final afterCenter = tester.getCenter(rightFinder);
    expect(afterCenter.dx, greaterThan(beforeCenter.dx + 60));
    expect(afterCenter.dy, lessThan(beforeCenter.dy - 40));
  });

  testWidgets('second finger cancels drag unlock so hold-to-drag stays pressed',
      (tester) async {
    final sink = _FakeMouseButtonsSink();
    VioletMouseButtonsLayout? savedLayout;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 900,
            height: 420,
            child: VioletFloatingMouseButtonsLayer(
              visible: true,
              sink: sink,
              layout: VioletMouseButtonsLayout.defaults(),
              longPressDragDelay: const Duration(milliseconds: 250),
              onLayoutChanged: (next) => savedLayout = next,
            ),
          ),
        ),
      ),
    );

    final leftCenter =
        tester.getCenter(find.byKey(const ValueKey('violet-mouse-btn-left')));
    final f1 = await tester.createGesture(
      pointer: 5,
      kind: PointerDeviceKind.touch,
    );
    await f1.down(leftCenter);
    await tester.pump(const Duration(milliseconds: 100));

    final f2 = await tester.createGesture(
      pointer: 6,
      kind: PointerDeviceKind.touch,
    );
    await f2.down(const Offset(200, 150));
    await tester.pump(const Duration(milliseconds: 300));
    await f2.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(sink.events, ['down:left']);
    expect(savedLayout, isNull);

    await f2.up();
    await f1.up();
    await tester.pump();
    expect(sink.events, ['down:left', 'up:left']);
  });
}
