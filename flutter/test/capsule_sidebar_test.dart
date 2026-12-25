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

  testWidgets('both edge handles start collapsed and open independently',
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

    expect(sidebar(tester, CapsuleSidebarEdge.left).expanded, isFalse);
    expect(sidebar(tester, CapsuleSidebarEdge.right).expanded, isFalse);
    expect(find.byIcon(Icons.close), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('capsule-sidebar-left-handle')),
    );
    await tester.pumpAndSettle();

    expect(sidebar(tester, CapsuleSidebarEdge.left).expanded, isTrue);
    expect(sidebar(tester, CapsuleSidebarEdge.right).expanded, isFalse);
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('capsule-sidebar-right-handle')),
    );
    await tester.pumpAndSettle();

    expect(sidebar(tester, CapsuleSidebarEdge.left).expanded, isFalse);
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
}
