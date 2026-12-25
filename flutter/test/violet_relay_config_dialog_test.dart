import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_hbb/violet/widgets/violet_relay_config_dialog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'showVioletRelayConfigDialog imports from clipboard and saves config',
      (tester) async {
    ServerConfig? savedConfig;
    final sampleEncoded = ServerConfig(
      idServer: 'relay.v1olet.top',
      relayServer: 'relay.v1olet.top',
      key: 'PUBKEY123456',
    ).encode();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': sampleEncoded};
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                showVioletRelayConfigDialog(
                  context,
                  initialConfig: ServerConfig(),
                  onSaveOverride: (cfg, _) async {
                    savedConfig = cfg;
                    return true;
                  },
                );
              },
              child: const Text('打开配置'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开配置'));
    await tester.pumpAndSettle();

    await tester
        .tap(find.byKey(const ValueKey('violet-relay-import-clipboard')));
    await tester.pumpAndSettle();

    expect(find.text('relay.v1olet.top'), findsNWidgets(2));
    expect(find.text('PUBKEY123456'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-relay-save-btn')));
    await tester.pumpAndSettle();

    expect(savedConfig, isNotNull);
    expect(savedConfig!.idServer, 'relay.v1olet.top');
    expect(savedConfig!.relayServer, 'relay.v1olet.top');
    expect(savedConfig!.key, 'PUBKEY123456');
  });
}
