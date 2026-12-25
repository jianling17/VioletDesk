import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/widgets/capsule_sidebar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CapsuleEdgeSidebar sidebar(WidgetTester tester, CapsuleSidebarEdge edge) {
    return tester.widget<CapsuleEdgeSidebar>(
      find.byWidgetPredicate(
        (widget) => widget is CapsuleEdgeSidebar && widget.edge == edge,
      ),
    );
  }

  Widget host({
    required List<CapsuleSidebarAction> leftActions,
    required List<CapsuleSidebarAction> rightActions,
    bool visible = true,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: CapsuleSidebarLayer(
          visible: visible,
          leftActions: leftActions,
          rightActions: rightActions,
        ),
      ),
    );
  }

  testWidgets(
      'both edge handles keep identical width, allow opening together, and collapse independently',
      (tester) async {
    await tester.pumpWidget(host(
      leftActions: [
        CapsuleSidebarAction(
          icon: Icons.close,
          label: 'Close',
          onPressed: () {},
        ),
      ],
      rightActions: [
        CapsuleSidebarAction(
          icon: Icons.more_vert,
          label: 'More',
          caption: 'Mouse mode',
          selected: true,
          onPressed: () {},
        ),
      ],
    ));

    final collapsedLeftWidth = tester
        .getSize(find.byKey(const ValueKey('capsule-sidebar-left')))
        .width;
    expect(sidebar(tester, CapsuleSidebarEdge.left).expanded, isFalse);
    expect(sidebar(tester, CapsuleSidebarEdge.right).expanded, isFalse);

    await tester.tap(
      find.byKey(const ValueKey('capsule-sidebar-left-handle')),
    );
    await tester.pumpAndSettle();

    final expandedLeftWidth = tester
        .getSize(find.byKey(const ValueKey('capsule-sidebar-left')))
        .width;
    expect(expandedLeftWidth, collapsedLeftWidth);
    expect(sidebar(tester, CapsuleSidebarEdge.left).expanded, isTrue);
    expect(sidebar(tester, CapsuleSidebarEdge.right).expanded, isFalse);
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('capsule-sidebar-right-handle')),
    );
    await tester.pumpAndSettle();

    // 允许左右侧边栏同时保持展开
    expect(sidebar(tester, CapsuleSidebarEdge.left).expanded, isTrue);
    expect(sidebar(tester, CapsuleSidebarEdge.right).expanded, isTrue);
    expect(find.byIcon(Icons.more_vert), findsOneWidget);
    expect(find.text('Mouse mode'), findsOneWidget);
  });

  testWidgets('canvas tap and action both collapse the open sidebar',
      (tester) async {
    var closeCount = 0;
    await tester.pumpWidget(host(
      leftActions: [
        CapsuleSidebarAction(
          icon: Icons.close,
          label: 'Close',
          onPressed: () => closeCount++,
        ),
      ],
      rightActions: const [],
    ));

    await tester.tap(
      find.byKey(const ValueKey('capsule-sidebar-left-handle')),
    );
    await tester.pumpAndSettle();
    expect(sidebar(tester, CapsuleSidebarEdge.left).expanded, isTrue);

    await tester.tapAt(const Offset(400, 300));
    await tester.pumpAndSettle();
    expect(sidebar(tester, CapsuleSidebarEdge.left).expanded, isFalse);
    expect(closeCount, 0);

    await tester.tap(
      find.byKey(const ValueKey('capsule-sidebar-left-handle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(closeCount, 1);
    expect(sidebar(tester, CapsuleSidebarEdge.left).expanded, isFalse);
  });

  testWidgets('triple-bar handle can be long-pressed and dragged vertically',
      (tester) async {
    CapsuleSidebarEdge? movedEdge;
    double? movedFraction;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 400,
            child: CapsuleSidebarLayer(
              visible: true,
              rightYFraction: 0.5,
              onPositionChanged: (edge, yFraction) {
                movedEdge = edge;
                movedFraction = yFraction;
              },
              leftActions: [
                CapsuleSidebarAction(
                  icon: Icons.help_outline,
                  label: '手势',
                  onPressed: () {},
                ),
              ],
              rightActions: [
                CapsuleSidebarAction(
                  icon: Icons.close,
                  label: '断开',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('capsule-sidebar-left-triple-bars')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('capsule-sidebar-right-triple-bars')),
      findsOneWidget,
    );

    final handleFinder =
        find.byKey(const ValueKey('capsule-sidebar-right-handle'));
    final beforeCenter = tester.getCenter(handleFinder);

    final gesture = await tester.startGesture(beforeCenter);
    // 200ms 轻快触发拖动（无需等默认的 500ms）
    await tester.pump(const Duration(milliseconds: 240));
    await gesture.moveBy(const Offset(0, -100));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final afterCenter = tester.getCenter(handleFinder);
    expect(afterCenter.dy, lessThan(beforeCenter.dy - 60));
    expect(movedEdge, CapsuleSidebarEdge.right);
    expect(movedFraction, isNotNull);
    expect(movedFraction!, lessThan(0.3));
    expect(sidebar(tester, CapsuleSidebarEdge.right).expanded, isFalse);
  });

  testWidgets('right handle opens panel directly on tap while still draggable',
      (tester) async {
    CapsuleSidebarEdge? directEdge;
    CapsuleSidebarEdge? movedEdge;
    double? movedFraction;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 420,
            child: CapsuleSidebarLayer(
              visible: true,
              leftActions: [
                CapsuleSidebarAction(
                  icon: Icons.keyboard,
                  label: '系统键盘',
                  onPressed: () {},
                ),
              ],
              rightActions: const [],
              onDirectHandleTap: (edge) => directEdge = edge,
              onPositionChanged: (edge, y) {
                movedEdge = edge;
                movedFraction = y;
              },
            ),
          ),
        ),
      ),
    );

    final rightHandle =
        find.byKey(const ValueKey('capsule-sidebar-right-handle'));
    await tester.tap(rightHandle);
    await tester.pumpAndSettle();
    expect(directEdge, CapsuleSidebarEdge.right);
    expect(sidebar(tester, CapsuleSidebarEdge.right).expanded, isFalse);

    final start = tester.getCenter(rightHandle);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 250));
    await gesture.moveBy(const Offset(0, -100));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(movedEdge, CapsuleSidebarEdge.right);
    expect(movedFraction, isNotNull);
    expect(movedFraction!, lessThan(0.4));
  });
}
