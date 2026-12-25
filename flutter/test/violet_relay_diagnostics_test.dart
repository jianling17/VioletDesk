import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/violet/pages/violet_relay_diagnostics_page.dart';
import 'package:flutter_hbb/violet/services/violet_relay_diagnostics.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRelayDiagnosticsDataSource extends VioletRelayDiagnosticsDataSource {
  ServerConfig currentConfig = ServerConfig(
    idServer: 'relay.example.com',
    relayServer: '',
    key: 'TEST_PUBLIC_KEY',
  );
  ServerConfig? savedConfig;
  int qrOpened = 0;
  int legacyOpened = 0;

  @override
  Future<ServerConfig> loadCurrentConfig() async => currentConfig;

  @override
  Future<bool> saveConfig(ServerConfig config) async {
    savedConfig = config;
    currentConfig = config;
    return true;
  }

  @override
  Future<VioletRelayDiagnosticReport> runDiagnostics({
    required String idServer,
    required String relayServer,
  }) async {
    final runner = VioletRelayDiagnosticsRunner(
      dnsLookup: (_) async => [InternetAddress('203.0.113.10')],
      localIpsProvider: () async => ['192.168.1.20'],
      tcpProbe: (host, port, _) async => const VioletTcpProbeOutcome(
        reachable: false,
        latencyMs: 2200,
        error: '连接超时',
      ),
      udpProbe: (host, port, _) async => const VioletUdpProbeOutcome(
        kind: VioletUdpProbeKind.sentNoReply,
        latencyMs: 900,
      ),
    );
    return runner.run(rawIdServer: idServer, rawRelayServer: relayServer);
  }

  @override
  void openQrScanner(BuildContext context) => qrOpened++;

  @override
  void openLegacyServerSettings(BuildContext context) => legacyOpened++;
}

void main() {
  test('VioletServerEndpoint parses domains, custom ports, schemes, and IPv6',
      () {
    final a = VioletServerEndpoint.parse('https://relay.v1olet.top:21116/path');
    expect(a.host, 'relay.v1olet.top');
    expect(a.port, 21116);

    final b = VioletServerEndpoint.parse('[2001:db8::1]:21117');
    expect(b.host, '2001:db8::1');
    expect(b.port, 21117);

    final c = VioletServerEndpoint.parse('2001:db8::2');
    expect(c.host, '2001:db8::2');
    expect(c.port, isNull);
  });

  test('VioletRelayDiagnosticsRunner detects healthy relay and NAT hairpin',
      () async {
    final healthyRunner = VioletRelayDiagnosticsRunner(
      dnsLookup: (_) async => [InternetAddress('203.0.113.8')],
      localIpsProvider: () async => ['192.168.1.50'],
      tcpProbe: (host, port, _) async => VioletTcpProbeOutcome(
        reachable: true,
        latencyMs: 18,
      ),
      udpProbe: (host, port, _) async => const VioletUdpProbeOutcome(
        kind: VioletUdpProbeKind.sentNoReply,
        latencyMs: 900,
      ),
    );

    final healthy = await healthyRunner.run(rawIdServer: 'relay.example.com');
    expect(healthy.checks.length, 4);
    expect(
      healthy.checks.where((c) => c.protocol == 'TCP').every(
            (c) => c.status == VioletCheckStatus.pass,
          ),
      isTrue,
    );
    expect(
      healthy.checks.singleWhere((c) => c.protocol == 'UDP').status,
      VioletCheckStatus.warn,
    );
    expect(healthy.natAssessment, VioletNatLoopbackAssessment.none);

    final hairpinRunner = VioletRelayDiagnosticsRunner(
      dnsLookup: (_) async => [InternetAddress('203.0.113.10')],
      localIpsProvider: () async => ['192.168.1.50'],
      tcpProbe: (host, port, _) async => const VioletTcpProbeOutcome(
        reachable: false,
        latencyMs: 2200,
        error: '连接超时',
      ),
      udpProbe: (host, port, _) async => const VioletUdpProbeOutcome(
        kind: VioletUdpProbeKind.sentNoReply,
        latencyMs: 900,
      ),
    );
    final hairpin = await hairpinRunner.run(rawIdServer: 'home.example.com');
    expect(
      hairpin.natAssessment,
      VioletNatLoopbackAssessment.likelyHairpinBlocked,
    );
    expect(hairpin.headline, contains('NAT 回环'));

    final lanRunner = VioletRelayDiagnosticsRunner(
      dnsLookup: (_) async => [InternetAddress('192.168.1.88')],
      localIpsProvider: () async => ['192.168.1.50'],
      tcpProbe: (host, port, _) async => const VioletTcpProbeOutcome(
        reachable: true,
        latencyMs: 3,
      ),
      udpProbe: (host, port, _) async => const VioletUdpProbeOutcome(
        kind: VioletUdpProbeKind.replied,
        latencyMs: 4,
      ),
    );
    final lanReport = await lanRunner.run(rawIdServer: '192.168.1.88');
    expect(lanReport.natAssessment, VioletNatLoopbackAssessment.sameLanTarget);
    expect(lanReport.overallStatus, VioletCheckStatus.pass);
  });

  test('VioletRelayDeployTemplates generates docker-compose with options', () {
    final yaml = VioletRelayDeployTemplates.generateDockerCompose(
      publicHost: 'https://desk.example.com/test',
      requireKeyEncryption: true,
      includeWebSocketPorts: true,
    );
    expect(yaml, contains('command: hbbs -r desk.example.com:21117 -k _'));
    expect(yaml, contains('command: hbbr -k _'));
    expect(yaml, contains('"21116:21116/udp"'));
    expect(yaml, contains('"21118:21118"'));
    expect(yaml, contains('"21119:21119"'));

    final plain = VioletRelayDeployTemplates.generateDockerCompose(
      publicHost: '',
      requireKeyEncryption: false,
    );
    expect(plain, contains('your-domain-or-ip.example.com:21117'));
    expect(plain, isNot(contains('-k _')));
  });

  testWidgets(
      'VioletRelayDiagnosticsPage imports clipboard config, runs check, and copies compose template',
      (tester) async {
    final ds = _FakeRelayDiagnosticsDataSource();
    final encoded = ServerConfig(
      idServer: 'home.example.com',
      relayServer: 'relay2.example.com',
      key: 'NEW_KEY_123',
    ).encode();

    String? lastCopied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': encoded};
      }
      if (call.method == 'Clipboard.setData') {
        lastCopied = (call.arguments as Map)['text'] as String?;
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
        home: VioletRelayDiagnosticsPage(dataSource: ds),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('violet-relay-import-clipboard')),
    );
    await tester.pumpAndSettle();
    expect(find.text('home.example.com'), findsOneWidget);
    expect(find.text('relay2.example.com'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-relay-save-config')));
    await tester.pumpAndSettle();
    expect(ds.savedConfig?.idServer, 'home.example.com');
    expect(ds.savedConfig?.key, 'NEW_KEY_123');

    await tester.tap(find.byKey(const ValueKey('violet-relay-run-check')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('violet-relay-report-summary')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('violet-relay-nat-card')), findsOneWidget);
    expect(find.text('TCP 21115'), findsOneWidget);
    expect(find.text('UDP 21116'), findsOneWidget);
    expect(find.text('TCP 21117'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-relay-tab-deploy')));
    await tester.pumpAndSettle();
    expect(find.text('docker-compose.yml'), findsOneWidget);

    final copyComposeBtn =
        find.byKey(const ValueKey('violet-relay-copy-compose'));
    await tester.scrollUntilVisible(
      copyComposeBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(copyComposeBtn);
    await tester.pumpAndSettle();
    await tester.tap(copyComposeBtn);
    await tester.pumpAndSettle();
    expect(lastCopied, contains('hbbs -r home.example.com:21117 -k _'));
  });
}
