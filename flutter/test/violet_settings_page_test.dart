import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/violet/pages/violet_settings_page.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSettingsDataSource extends VioletSettingsDataSource {
  bool _defaultTouchMode = false;
  int _trackpadSpeedPercent = 100;
  bool _trackpadAccelerationEnabled = false;
  String _viewStyle = kRemoteViewStyleAdaptive;
  String _imageQuality = kRemoteImageQualityBalanced;
  String _codecPreference = 'auto';
  bool _enableHardwareCodec = true;
  bool _keepAwakeDuringSession = true;
  bool _showTerminalExtraKeys = false;
  bool _allowWebSocket = false;
  bool _allowInsecureTlsFallback = false;
  bool _disableUdp = false;
  bool _enableTcpPunch = true;
  bool _enableUdpPunch = true;
  bool _enableIpv6Punch = false;
  bool _enableWebrtc = false;
  bool _startOnBoot = false;
  bool _floatingWindowEnabled = true;
  String _keepScreenOnMode = 'during-controlled';
  bool _allowLanDiscovery = true;
  bool _enableDirectIpAccess = false;
  bool _enableAdaptiveBitrate = true;
  bool _enableRecordSession = false;
  ThemeMode _themeMode = ThemeMode.dark;
  bool _autoRecordOutgoing = false;
  bool _autoRecordIncoming = false;

  int serverOpened = 0;
  int relayDiagnosticsOpened = 0;
  int legacyOpened = 0;

  @override
  bool get disableAccount => false;
  @override
  bool get disableSettings => false;
  @override
  bool get hideServer => false;
  @override
  bool get hideProxy => false;
  @override
  bool get hideNetwork => false;
  @override
  bool get hideWebSocket => false;
  @override
  bool get hideSecurity => false;
  @override
  bool get incomingOnly => false;
  @override
  bool get outgoingOnly => false;

  @override
  String get accountLabel => '登录以同步地址簿与多端设备';
  @override
  bool get isLoggedIn => false;
  @override
  bool get isUsingPublicServer => true;

  @override
  bool get defaultTouchMode => _defaultTouchMode;
  @override
  int get trackpadSpeedPercent => _trackpadSpeedPercent;
  @override
  bool get trackpadAccelerationEnabled => _trackpadAccelerationEnabled;
  @override
  String get viewStyle => _viewStyle;
  @override
  String get imageQuality => _imageQuality;
  @override
  String get codecPreference => _codecPreference;
  @override
  List<VioletSelectOption> get availableCodecs => const [
        VioletSelectOption(value: 'auto', label: '自动 (Auto)'),
        VioletSelectOption(value: 'h264', label: 'H.264 (硬解)'),
      ];
  @override
  bool get enableHardwareCodec => _enableHardwareCodec;
  @override
  bool get keepAwakeDuringSession => _keepAwakeDuringSession;
  @override
  bool get showTerminalExtraKeys => _showTerminalExtraKeys;
  @override
  bool get keyboardShortcutsEnabled => true;

  @override
  bool get allowWebSocket => _allowWebSocket;
  @override
  bool get allowInsecureTlsFallback => _allowInsecureTlsFallback;
  @override
  bool get disableUdp => _disableUdp;
  @override
  bool get enableTcpPunch => _enableTcpPunch;
  @override
  bool get enableUdpPunch => _enableUdpPunch;
  @override
  bool get enableIpv6Punch => _enableIpv6Punch;
  @override
  bool get enableWebrtc => _enableWebrtc;

  @override
  bool get startOnBoot => _startOnBoot;
  @override
  bool get floatingWindowEnabled => _floatingWindowEnabled;
  @override
  String get keepScreenOnMode => _keepScreenOnMode;
  @override
  bool get allowLanDiscovery => _allowLanDiscovery;
  @override
  bool get enableDirectIpAccess => _enableDirectIpAccess;
  @override
  String get localIpAddress => '192.168.1.20';
  @override
  String get directAccessPort => '';
  @override
  bool get enableAdaptiveBitrate => _enableAdaptiveBitrate;
  @override
  bool get enableRecordSession => _enableRecordSession;

  @override
  ThemeMode get themeMode => _themeMode;
  @override
  bool get autoRecordOutgoing => _autoRecordOutgoing;
  @override
  bool get autoRecordIncoming => _autoRecordIncoming;
  @override
  String get videoSaveDirectory => '/Movies/VioletDesk';

  @override
  String get appVersion => '1.5.5';
  @override
  String get buildDate => '2026-12-25';
  @override
  String get localId => '123456789';
  @override
  String get fingerprint => 'ABCDEF1234567890FINGERPRINT';

  @override
  Future<void> initialize() async {}

  @override
  void handleAccountTap(BuildContext context) {}
  @override
  void openServerConfig(BuildContext context) => serverOpened++;
  @override
  void openRelayDiagnostics(BuildContext context) => relayDiagnosticsOpened++;
  @override
  void openProxyConfig(BuildContext context) {}
  @override
  void openQrScanner(BuildContext context) {}
  @override
  void openKeyboardShortcuts(BuildContext context) {}
  @override
  void openLegacySettings(BuildContext context) => legacyOpened++;

  @override
  Future<void> setDefaultTouchMode(bool touchMode) async {
    _defaultTouchMode = touchMode;
    notifyListeners();
  }

  @override
  Future<void> setTrackpadSpeedPercent(int percent) async {
    _trackpadSpeedPercent = percent;
    notifyListeners();
  }

  @override
  Future<void> setTrackpadAccelerationEnabled(bool enabled) async {
    _trackpadAccelerationEnabled = enabled;
    notifyListeners();
  }

  @override
  Future<void> setViewStyle(String style) async {
    _viewStyle = style;
    notifyListeners();
  }

  @override
  Future<void> setImageQuality(String quality) async {
    _imageQuality = quality;
    notifyListeners();
  }

  @override
  Future<void> setCodecPreference(String codec) async {
    _codecPreference = codec;
    notifyListeners();
  }

  @override
  Future<void> setEnableHardwareCodec(bool enabled) async {
    _enableHardwareCodec = enabled;
    notifyListeners();
  }

  @override
  Future<void> setKeepAwakeDuringSession(bool enabled) async {
    _keepAwakeDuringSession = enabled;
    notifyListeners();
  }

  @override
  Future<void> setShowTerminalExtraKeys(bool enabled) async {
    _showTerminalExtraKeys = enabled;
    notifyListeners();
  }

  @override
  Future<void> setAllowWebSocket(bool enabled) async {
    _allowWebSocket = enabled;
    notifyListeners();
  }

  @override
  Future<void> setAllowInsecureTlsFallback(bool enabled) async {
    _allowInsecureTlsFallback = enabled;
    notifyListeners();
  }

  @override
  Future<void> setDisableUdp(bool disabled) async {
    _disableUdp = disabled;
    notifyListeners();
  }

  @override
  Future<void> setEnableTcpPunch(bool enabled) async {
    _enableTcpPunch = enabled;
    notifyListeners();
  }

  @override
  Future<void> setEnableUdpPunch(bool enabled) async {
    _enableUdpPunch = enabled;
    notifyListeners();
  }

  @override
  Future<void> setEnableIpv6Punch(bool enabled) async {
    _enableIpv6Punch = enabled;
    notifyListeners();
  }

  @override
  Future<void> setEnableWebrtc(bool enabled) async {
    _enableWebrtc = enabled;
    notifyListeners();
  }

  @override
  Future<void> setStartOnBoot(bool enabled) async {
    _startOnBoot = enabled;
    notifyListeners();
  }

  @override
  Future<void> setFloatingWindowEnabled(bool enabled) async {
    _floatingWindowEnabled = enabled;
    notifyListeners();
  }

  @override
  Future<void> setKeepScreenOnMode(String mode) async {
    _keepScreenOnMode = mode;
    notifyListeners();
  }

  @override
  Future<void> setAllowLanDiscovery(bool enabled) async {
    _allowLanDiscovery = enabled;
    notifyListeners();
  }

  @override
  Future<void> setEnableDirectIpAccess(bool enabled) async {
    _enableDirectIpAccess = enabled;
    notifyListeners();
  }

  @override
  Future<void> editDirectAccessPort(BuildContext context) async {}

  @override
  Future<void> setEnableAdaptiveBitrate(bool enabled) async {
    _enableAdaptiveBitrate = enabled;
    notifyListeners();
  }

  @override
  Future<void> setEnableRecordSession(bool enabled) async {
    _enableRecordSession = enabled;
    notifyListeners();
  }

  @override
  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
  }

  @override
  void openLanguageSelector(BuildContext context) {}

  @override
  Future<void> setAutoRecordOutgoing(bool enabled) async {
    _autoRecordOutgoing = enabled;
    notifyListeners();
  }

  @override
  Future<void> setAutoRecordIncoming(bool enabled) async {
    _autoRecordIncoming = enabled;
    notifyListeners();
  }
}

void main() {
  testWidgets(
      'settings page handles gesture mode, trackpad speed, theme picker, and collapsible advanced group',
      (tester) async {
    final ds = _FakeSettingsDataSource();
    String? clipboardText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardText = (call.arguments as Map)['text'] as String?;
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
        home: Scaffold(
          body: VioletSettingsPage(dataSource: ds),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('中继节点'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('violet-setting-server')));
    expect(ds.serverOpened, 1);

    await tester.tap(
      find.byKey(const ValueKey('violet-setting-relay-diagnostics')),
    );
    expect(ds.relayDiagnosticsOpened, 1);

    await tester.tap(find.byKey(const ValueKey('violet-mode-touch')));
    await tester.pumpAndSettle();
    expect(ds.defaultTouchMode, isTrue);

    await tester.tap(find.byKey(const ValueKey('violet-mode-trackpad')));
    await tester.pumpAndSettle();
    expect(ds.defaultTouchMode, isFalse);

    await ds.setTrackpadSpeedPercent(180);
    await tester.pumpAndSettle();
    expect(find.text('180%'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-trackpad-speed-reset')));
    await tester.pumpAndSettle();
    expect(ds.trackpadSpeedPercent, 100);
    expect(find.text('100%'), findsOneWidget);

    expect(ds.trackpadAccelerationEnabled, isFalse);
    final dynamicAccelFinder =
        find.byKey(const ValueKey('violet-trackpad-accel-dynamic'));
    await tester.scrollUntilVisible(dynamicAccelFinder, 200);
    await tester.ensureVisible(dynamicAccelFinder);
    await tester.pumpAndSettle();
    await tester.tap(dynamicAccelFinder);
    await tester.pumpAndSettle();
    expect(ds.trackpadAccelerationEnabled, isTrue);

    final fixedAccelFinder =
        find.byKey(const ValueKey('violet-trackpad-accel-fixed'));
    await tester.ensureVisible(fixedAccelFinder);
    await tester.pumpAndSettle();
    await tester.tap(fixedAccelFinder);
    await tester.pumpAndSettle();
    expect(ds.trackpadAccelerationEnabled, isFalse);

    // 滚动至外观主题并切换为浅色模式
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('violet-setting-theme')),
      300,
    );
    await tester.tap(find.byKey(const ValueKey('violet-setting-theme')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('浅色模式'));
    await tester.pumpAndSettle();
    expect(ds.themeMode, ThemeMode.light);

    // 高级网络与录制默认收起，点击后展开
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('violet-advanced-toggle')),
      300,
    );
    expect(find.text('TCP 打洞直连'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('violet-advanced-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('TCP 打洞直连'), findsOneWidget);

    // 关于区进入原版全部设置与复制本机 ID
    final legacyFinder = find.byKey(const ValueKey('violet-open-legacy-settings'));
    await tester.scrollUntilVisible(legacyFinder, 300);
    await tester.ensureVisible(legacyFinder);
    await tester.pumpAndSettle();
    await tester.tap(legacyFinder);
    expect(ds.legacyOpened, 1);

    final copyIdFinder = find.byKey(const ValueKey('violet-about-copy-id'));
    await tester.ensureVisible(copyIdFinder);
    await tester.pumpAndSettle();
    await tester.tap(copyIdFinder);
    await tester.pumpAndSettle();
    expect(clipboardText, '123 456 789');
  });
}
