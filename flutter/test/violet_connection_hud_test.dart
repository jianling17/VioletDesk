import 'package:flutter/material.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_hbb/violet/widgets/violet_connection_hud.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('VioletConnectionHud displays direct/relay stats and expands',
      (tester) async {
    var hideCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: Scaffold(
          body: Stack(
            children: [
              VioletConnectionHud(
                visible: true,
                snapshotOverride: const VioletConnectionSnapshot(
                  isDirect: true,
                  isSecure: true,
                  delayMs: 18,
                  fps: '60',
                  codec: 'H264',
                  bitrateKb: '4500',
                  speed: '1.2MB/s',
                ),
                onHide: () => hideCalls++,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('直连'), findsOneWidget);
    expect(find.text('18ms'), findsOneWidget);
    expect(find.textContaining('60fps'), findsOneWidget);
    expect(find.textContaining('编码器：H264'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('violet-connection-hud-pill')));
    await tester.pumpAndSettle();
    expect(find.text('编码器：H264'), findsOneWidget);
    expect(find.text('目标码率：4500 kbps'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-connection-hud-hide')));
    await tester.pump();
    expect(hideCalls, 1);
  });

  testWidgets('VioletConnectionStatusPill renders relay label cleanly',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: const Scaffold(
          body: Center(
            child: VioletConnectionStatusPill(
              snapshot: VioletConnectionSnapshot(
                isDirect: false,
                delayMs: 65,
                fps: '30',
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('中继'), findsOneWidget);
    expect(find.text('65ms'), findsOneWidget);
    expect(find.textContaining('30fps'), findsOneWidget);
  });
}
