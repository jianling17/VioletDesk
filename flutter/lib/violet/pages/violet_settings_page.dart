import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/common/widgets/login.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/desktop_setting_page.dart';
import 'package:flutter_hbb/mobile/pages/mobile_keyboard_shortcuts_page.dart';
import 'package:flutter_hbb/mobile/pages/scan_page.dart';
import 'package:flutter_hbb/mobile/pages/settings_page.dart';
import 'package:flutter_hbb/mobile/widgets/android_trackpad_region.dart';
import 'package:flutter_hbb/mobile/widgets/dialog.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/shortcut_model.dart';
import 'package:flutter_hbb/violet/pages/violet_relay_diagnostics_page.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';

@immutable
class VioletSelectOption {
  const VioletSelectOption({
    required this.value,
    required this.label,
    this.subtitle,
  });

  final String value;
  final String label;
  final String? subtitle;
}

abstract class VioletSettingsDataSource extends ChangeNotifier {
  bool get disableAccount;
  bool get disableSettings;
  bool get hideServer;
  bool get hideProxy;
  bool get hideNetwork;
  bool get hideWebSocket;
  bool get hideSecurity;
  bool get incomingOnly;
  bool get outgoingOnly;

  String get accountLabel;
  bool get isLoggedIn;
  bool get isUsingPublicServer;

  bool get defaultTouchMode;
  int get trackpadSpeedPercent;
  bool get trackpadAccelerationEnabled => false;
  String get viewStyle;
  String get imageQuality;
  String get codecPreference;
  List<VioletSelectOption> get availableCodecs;
  bool get enableHardwareCodec;
  bool get keepAwakeDuringSession;
  bool get showTerminalExtraKeys;
  bool get keyboardShortcutsEnabled;

  bool get allowWebSocket;
  bool get allowInsecureTlsFallback;
  bool get disableUdp;
  bool get enableTcpPunch;
  bool get enableUdpPunch;
  bool get enableIpv6Punch;
  bool get enableWebrtc;

  bool get startOnBoot;
  bool get floatingWindowEnabled;
  String get keepScreenOnMode;
  bool get allowLanDiscovery;
  bool get enableDirectIpAccess;
  String get localIpAddress;
  String get directAccessPort;
  bool get enableAdaptiveBitrate;
  bool get enableRecordSession;

  ThemeMode get themeMode;
  bool get autoRecordOutgoing;
  bool get autoRecordIncoming;
  String get videoSaveDirectory;

  String get appVersion;
  String get buildDate;
  String get localId;
  String get fingerprint;

  Future<void> initialize();

  void handleAccountTap(BuildContext context);
  void openServerConfig(BuildContext context);
  void openRelayDiagnostics(BuildContext context) {}
  void openProxyConfig(BuildContext context);
  void openQrScanner(BuildContext context);
  void openKeyboardShortcuts(BuildContext context);
  void openLegacySettings(BuildContext context);

  Future<void> setDefaultTouchMode(bool touchMode);
  Future<void> setTrackpadSpeedPercent(int percent);
  Future<void> setTrackpadAccelerationEnabled(bool enabled) async {}
  Future<void> setViewStyle(String style);
  Future<void> setImageQuality(String quality);
  Future<void> setCodecPreference(String codec);
  Future<void> setEnableHardwareCodec(bool enabled);
  Future<void> setKeepAwakeDuringSession(bool enabled);
  Future<void> setShowTerminalExtraKeys(bool enabled);

  Future<void> setAllowWebSocket(bool enabled);
  Future<void> setAllowInsecureTlsFallback(bool enabled);
  Future<void> setDisableUdp(bool disabled);
  Future<void> setEnableTcpPunch(bool enabled);
  Future<void> setEnableUdpPunch(bool enabled);
  Future<void> setEnableIpv6Punch(bool enabled);
  Future<void> setEnableWebrtc(bool enabled);

  Future<void> setStartOnBoot(bool enabled);
  Future<void> setFloatingWindowEnabled(bool enabled);
  Future<void> setKeepScreenOnMode(String mode);
  Future<void> setAllowLanDiscovery(bool enabled);
  Future<void> setEnableDirectIpAccess(bool enabled);
  Future<void> editDirectAccessPort(BuildContext context);
  Future<void> setEnableAdaptiveBitrate(bool enabled);
  Future<void> setEnableRecordSession(bool enabled);

  Future<void> setThemeMode(ThemeMode mode);
  void openLanguageSelector(BuildContext context);
  Future<void> setAutoRecordOutgoing(bool enabled);
  Future<void> setAutoRecordIncoming(bool enabled);
}

class FfiVioletSettingsDataSource extends VioletSettingsDataSource {
  bool _disposed = false;

  bool _isUsingPublicServer = true;
  bool _defaultTouchMode = false;
  int _trackpadSpeedPercent = kDefaultTrackpadSpeed;
  bool _trackpadAccelerationEnabled = false;
  String _viewStyle = kRemoteViewStyleAdaptive;
  String _imageQuality = kRemoteImageQualityBalanced;
  String _codecPreference = 'auto';
  List<VioletSelectOption> _availableCodecs = const [
    VioletSelectOption(value: 'auto', label: '自动 (Auto)'),
    VioletSelectOption(value: 'vp8', label: 'VP8'),
    VioletSelectOption(value: 'vp9', label: 'VP9'),
    VioletSelectOption(value: 'av1', label: 'AV1'),
  ];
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
  bool _floatingWindowDisabled = false;
  String _keepScreenOnMode = 'during-controlled';
  bool _allowLanDiscovery = true;
  bool _enableDirectIpAccess = false;
  String _localIpAddress = '';
  String _directAccessPort = '';
  bool _enableAdaptiveBitrate = true;
  bool _enableRecordSession = false;

  ThemeMode _themeMode = ThemeMode.system;
  bool _autoRecordOutgoing = false;
  bool _autoRecordIncoming = false;
  String _videoSaveDirectory = '';

  String _buildDate = '';
  String _localId = '';
  String _fingerprint = '';

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  bool get disableAccount => bind.isDisableAccount();

  @override
  bool get disableSettings => bind.isDisableSettings();

  @override
  bool get hideServer =>
      bind.mainGetBuildinOption(key: kOptionHideServerSetting) == 'Y';

  @override
  bool get hideProxy =>
      bind.mainGetBuildinOption(key: kOptionHideProxySetting) == 'Y';

  @override
  bool get hideNetwork =>
      bind.mainGetBuildinOption(key: kOptionHideNetworkSetting) == 'Y';

  @override
  bool get hideWebSocket =>
      bind.mainGetBuildinOption(key: kOptionHideWebSocketSetting) == 'Y' ||
      isWeb;

  @override
  bool get hideSecurity =>
      bind.mainGetBuildinOption(key: kOptionHideSecuritySetting) == 'Y';

  @override
  bool get incomingOnly => bind.isIncomingOnly();

  @override
  bool get outgoingOnly => bind.isOutgoingOnly();

  @override
  bool get isLoggedIn => gFFI.userModel.userName.value.isNotEmpty;

  @override
  String get accountLabel => isLoggedIn
      ? gFFI.userModel.accountLabelWithHandle
      : '登录以同步地址簿与多端设备';

  @override
  bool get isUsingPublicServer => _isUsingPublicServer;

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
  List<VioletSelectOption> get availableCodecs => _availableCodecs;

  @override
  bool get enableHardwareCodec => _enableHardwareCodec;

  @override
  bool get keepAwakeDuringSession => _keepAwakeDuringSession;

  @override
  bool get showTerminalExtraKeys => _showTerminalExtraKeys;

  @override
  bool get keyboardShortcutsEnabled => ShortcutModel.isEnabled();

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
  bool get floatingWindowEnabled => !_floatingWindowDisabled;

  @override
  String get keepScreenOnMode =>
      _floatingWindowDisabled ? 'never' : _keepScreenOnMode;

  @override
  bool get allowLanDiscovery => _allowLanDiscovery;

  @override
  bool get enableDirectIpAccess => _enableDirectIpAccess;

  @override
  String get localIpAddress => _localIpAddress;

  @override
  String get directAccessPort => _directAccessPort;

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
  String get videoSaveDirectory => _videoSaveDirectory;

  @override
  String get appVersion => version;

  @override
  String get buildDate => _buildDate;

  @override
  String get localId => _localId;

  @override
  String get fingerprint => _fingerprint;

  @override
  Future<void> initialize() async {
    _loadSyncValues();
    _safeNotify();

    try {
      if (isAndroid) {
        final boot =
            await gFFI.invokeMethod(AndroidChannel.kGetStartOnBootOpt) == true;
        final hasOverlay =
            await AndroidPermissionManager.check(kSystemAlertWindow);
        _startOnBoot = boot && hasOverlay;
        if (boot && !hasOverlay) {
          gFFI.invokeMethod(AndroidChannel.kSetStartOnBootOpt, false);
        }
        _floatingWindowDisabled =
            bind.mainGetLocalOption(key: kOptionDisableFloatingWindow) == 'Y' ||
                !hasOverlay;
      }
      _keepScreenOnMode = _normalizeKeepScreenOn(
        bind.mainGetLocalOption(key: kOptionKeepScreenOn),
      );
      _fingerprint = await bind.mainGetFingerprint();
      _buildDate = await bind.mainGetBuildDate();
      _localId = await bind.mainGetMyId();
      _isUsingPublicServer = await bind.mainIsUsingPublicServer();
      _safeNotify();
    } catch (error) {
      debugPrint('FfiVioletSettingsDataSource initialize failed: $error');
    }
  }

  void _loadSyncValues() {
    _defaultTouchMode =
        bind.mainGetLocalOption(key: kOptionTouchMode) == 'Y';
    final savedSpeed =
        int.tryParse(bind.mainGetLocalOption(key: kKeyTrackpadSpeed));
    _trackpadSpeedPercent = (savedSpeed != null &&
            savedSpeed >= kMinTrackpadSpeed &&
            savedSpeed <= kMaxTrackpadSpeed)
        ? savedSpeed
        : kDefaultTrackpadSpeed;
    _trackpadAccelerationEnabled =
        bind.mainGetLocalOption(key: kKeyTrackpadAcceleration) == 'Y';

    final rawViewStyle = bind.mainGetUserDefaultOption(key: kOptionViewStyle);
    _viewStyle = rawViewStyle.isEmpty ? kRemoteViewStyleAdaptive : rawViewStyle;

    final rawQuality = bind.mainGetUserDefaultOption(key: kOptionImageQuality);
    _imageQuality =
        rawQuality.isEmpty ? kRemoteImageQualityBalanced : rawQuality;

    final rawCodec = bind.mainGetUserDefaultOption(key: kOptionCodecPreference);
    _codecPreference = rawCodec.isEmpty ? 'auto' : rawCodec;
    _availableCodecs = _loadCodecOptions();

    _enableHardwareCodec = option2bool(
      kOptionEnableHwcodec,
      bind.mainGetOptionSync(key: kOptionEnableHwcodec),
    );
    _keepAwakeDuringSession =
        mainGetLocalBoolOptionSync(kOptionKeepAwakeDuringOutgoingSessions);
    _showTerminalExtraKeys =
        mainGetLocalBoolOptionSync(kOptionEnableShowTerminalExtraKeys);

    _allowWebSocket = mainGetBoolOptionSync(kOptionAllowWebSocket);
    _allowInsecureTlsFallback =
        mainGetBoolOptionSync(kOptionAllowInsecureTLSFallback);
    _disableUdp = bind.mainGetOptionSync(key: kOptionDisableUdp) == 'Y';
    _enableTcpPunch = mainGetLocalBoolOptionSync(kOptionEnableTcpPunch);
    _enableUdpPunch = mainGetLocalBoolOptionSync(kOptionEnableUdpPunch);
    _enableIpv6Punch = mainGetLocalBoolOptionSync(kOptionEnableIpv6Punch);
    _enableWebrtc = mainGetLocalBoolOptionSync(kOptionEnableWebrtc);

    _allowLanDiscovery = option2bool(
      kOptionEnableLanDiscovery,
      bind.mainGetOptionSync(key: kOptionEnableLanDiscovery),
    );
    _enableDirectIpAccess = option2bool(
      kOptionDirectServer,
      bind.mainGetOptionSync(key: kOptionDirectServer),
    );
    _localIpAddress = bind.mainGetOptionSync(key: 'local-ip-addr');
    _directAccessPort = bind.mainGetOptionSync(key: kOptionDirectAccessPort);
    _enableAdaptiveBitrate = option2bool(
      kOptionEnableAbr,
      bind.mainGetOptionSync(key: kOptionEnableAbr),
    );
    _enableRecordSession = option2bool(
      kOptionEnableRecordSession,
      bind.mainGetOptionSync(key: kOptionEnableRecordSession),
    );

    _themeMode = MyTheme.getThemeModePreference();
    _autoRecordIncoming = option2bool(
      kOptionAllowAutoRecordIncoming,
      bind.mainGetOptionSync(key: kOptionAllowAutoRecordIncoming),
    );
    _autoRecordOutgoing = option2bool(
      kOptionAllowAutoRecordOutgoing,
      bind.mainGetLocalOption(key: kOptionAllowAutoRecordOutgoing),
    );
    _videoSaveDirectory = bind.mainVideoSaveDirectory(root: false);
  }

  List<VioletSelectOption> _loadCodecOptions() {
    var h264 = false;
    var h265 = false;
    try {
      final map = jsonDecode(bind.mainSupportedHwdecodings()) as Map;
      h264 = map['h264'] == true;
      h265 = map['h265'] == true;
    } catch (_) {}
    return [
      const VioletSelectOption(value: 'auto', label: '自动 (Auto)'),
      const VioletSelectOption(value: 'vp8', label: 'VP8'),
      const VioletSelectOption(value: 'vp9', label: 'VP9'),
      const VioletSelectOption(value: 'av1', label: 'AV1'),
      if (h264) const VioletSelectOption(value: 'h264', label: 'H.264 (硬解)'),
      if (h265) const VioletSelectOption(value: 'h265', label: 'H.265 / HEVC'),
    ];
  }

  String _normalizeKeepScreenOn(String raw) {
    switch (raw) {
      case 'never':
      case 'service-on':
      case 'during-controlled':
        return raw;
      default:
        return 'during-controlled';
    }
  }

  @override
  void handleAccountTap(BuildContext context) {
    if (!isLoggedIn) {
      loginDialog();
    } else {
      logOutConfirmDialog();
    }
  }

  @override
  void openServerConfig(BuildContext context) {
    showServerSettings(gFFI.dialogManager, (callback) async {
      _isUsingPublicServer = await bind.mainIsUsingPublicServer();
      callback();
      _safeNotify();
    });
  }

  @override
  void openRelayDiagnostics(BuildContext context) {
    Navigator.of(context)
        .push(
      MaterialPageRoute(builder: (_) => const VioletRelayDiagnosticsPage()),
    )
        .then((_) => initialize());
  }

  @override
  void openProxyConfig(BuildContext context) {
    changeSocks5Proxy();
  }

  @override
  void openQrScanner(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ScanPage()),
    );
  }

  @override
  void openKeyboardShortcuts(BuildContext context) {
    Navigator.of(context)
        .push(
      MaterialPageRoute(builder: (_) => const MobileKeyboardShortcutsPage()),
    )
        .then((_) => _safeNotify());
  }

  @override
  void openLegacySettings(BuildContext context) {
    final page = SettingsPage();
    Navigator.of(context)
        .push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: const Text('原版全部设置'),
            actions: page.appBarActions,
          ),
          body: page,
        ),
      ),
    )
        .then((_) => initialize());
  }

  @override
  Future<void> setDefaultTouchMode(bool touchMode) async {
    await bind.mainSetLocalOption(
      key: kOptionTouchMode,
      value: touchMode ? 'Y' : 'N',
    );
    _defaultTouchMode = touchMode;
    gFFI.ffiModel.setTouchMode(touchMode);
    _safeNotify();
  }

  @override
  Future<void> setTrackpadSpeedPercent(int percent) async {
    final clamped =
        percent.clamp(kMinTrackpadSpeed, kMaxTrackpadSpeed).toInt();
    await bind.mainSetLocalOption(
      key: kKeyTrackpadSpeed,
      value: clamped.toString(),
    );
    _trackpadSpeedPercent = clamped;
    _safeNotify();
  }

  @override
  Future<void> setTrackpadAccelerationEnabled(bool enabled) async {
    await bind.mainSetLocalOption(
      key: kKeyTrackpadAcceleration,
      value: enabled ? 'Y' : 'N',
    );
    _trackpadAccelerationEnabled = enabled;
    _safeNotify();
  }

  @override
  Future<void> setViewStyle(String style) async {
    if (isOptionFixed(kOptionViewStyle)) return;
    await bind.mainSetUserDefaultOption(key: kOptionViewStyle, value: style);
    _viewStyle = style;
    _safeNotify();
  }

  @override
  Future<void> setImageQuality(String quality) async {
    if (isOptionFixed(kOptionImageQuality)) return;
    await bind.mainSetUserDefaultOption(
      key: kOptionImageQuality,
      value: quality,
    );
    _imageQuality = quality;
    _safeNotify();
  }

  @override
  Future<void> setCodecPreference(String codec) async {
    if (isOptionFixed(kOptionCodecPreference)) return;
    await bind.mainSetUserDefaultOption(
      key: kOptionCodecPreference,
      value: codec,
    );
    _codecPreference = codec;
    _safeNotify();
  }

  @override
  Future<void> setEnableHardwareCodec(bool enabled) async {
    if (isOptionFixed(kOptionEnableHwcodec)) return;
    await mainSetBoolOption(kOptionEnableHwcodec, enabled);
    _enableHardwareCodec = await mainGetBoolOption(kOptionEnableHwcodec);
    _safeNotify();
  }

  @override
  Future<void> setKeepAwakeDuringSession(bool enabled) async {
    await mainSetLocalBoolOption(
      kOptionKeepAwakeDuringOutgoingSessions,
      enabled,
    );
    _keepAwakeDuringSession = enabled;
    _safeNotify();
  }

  @override
  Future<void> setShowTerminalExtraKeys(bool enabled) async {
    await mainSetLocalBoolOption(kOptionEnableShowTerminalExtraKeys, enabled);
    _showTerminalExtraKeys =
        mainGetLocalBoolOptionSync(kOptionEnableShowTerminalExtraKeys);
    _safeNotify();
  }

  @override
  Future<void> setAllowWebSocket(bool enabled) async {
    if (isOptionFixed(kOptionAllowWebSocket)) return;
    await mainSetBoolOption(kOptionAllowWebSocket, enabled);
    _allowWebSocket = await mainGetBoolOption(kOptionAllowWebSocket);
    _safeNotify();
  }

  @override
  Future<void> setAllowInsecureTlsFallback(bool enabled) async {
    if (isOptionFixed(kOptionAllowInsecureTLSFallback)) return;
    await mainSetBoolOption(kOptionAllowInsecureTLSFallback, enabled);
    _allowInsecureTlsFallback =
        mainGetBoolOptionSync(kOptionAllowInsecureTLSFallback);
    _safeNotify();
  }

  @override
  Future<void> setDisableUdp(bool disabled) async {
    if (isOptionFixed(kOptionDisableUdp)) return;
    await bind.mainSetOption(
      key: kOptionDisableUdp,
      value: disabled ? 'Y' : 'N',
    );
    _disableUdp = bind.mainGetOptionSync(key: kOptionDisableUdp) == 'Y';
    _safeNotify();
  }

  @override
  Future<void> setEnableTcpPunch(bool enabled) async {
    if (isOptionFixed(kOptionEnableTcpPunch)) return;
    await mainSetLocalBoolOption(kOptionEnableTcpPunch, enabled);
    _enableTcpPunch = mainGetLocalBoolOptionSync(kOptionEnableTcpPunch);
    _safeNotify();
  }

  @override
  Future<void> setEnableUdpPunch(bool enabled) async {
    if (isOptionFixed(kOptionEnableUdpPunch)) return;
    await mainSetLocalBoolOption(kOptionEnableUdpPunch, enabled);
    _enableUdpPunch = mainGetLocalBoolOptionSync(kOptionEnableUdpPunch);
    _safeNotify();
  }

  @override
  Future<void> setEnableIpv6Punch(bool enabled) async {
    if (isOptionFixed(kOptionEnableIpv6Punch)) return;
    await mainSetLocalBoolOption(kOptionEnableIpv6Punch, enabled);
    _enableIpv6Punch = mainGetLocalBoolOptionSync(kOptionEnableIpv6Punch);
    _safeNotify();
  }

  @override
  Future<void> setEnableWebrtc(bool enabled) async {
    if (isOptionFixed(kOptionEnableWebrtc)) return;
    await mainSetLocalBoolOption(kOptionEnableWebrtc, enabled);
    _enableWebrtc = mainGetLocalBoolOptionSync(kOptionEnableWebrtc);
    _safeNotify();
  }

  @override
  Future<void> setStartOnBoot(bool enabled) async {
    if (enabled) {
      if (!await AndroidPermissionManager.check(
          kRequestIgnoreBatteryOptimizations)) {
        if (!await AndroidPermissionManager.request(
            kRequestIgnoreBatteryOptimizations)) {
          return;
        }
      }
      if (!await AndroidPermissionManager.check(kSystemAlertWindow)) {
        if (!await AndroidPermissionManager.request(kSystemAlertWindow)) {
          return;
        }
      }
    }
    _startOnBoot = enabled;
    gFFI.invokeMethod(AndroidChannel.kSetStartOnBootOpt, enabled);
    _safeNotify();
  }

  @override
  Future<void> setFloatingWindowEnabled(bool enabled) async {
    if (bind.mainIsOptionFixed(key: kOptionDisableFloatingWindow)) return;
    if (enabled) {
      if (!await AndroidPermissionManager.check(kSystemAlertWindow)) {
        if (!await AndroidPermissionManager.request(kSystemAlertWindow)) {
          return;
        }
      }
    }
    final disable = !enabled;
    await bind.mainSetLocalOption(
      key: kOptionDisableFloatingWindow,
      value: disable ? 'Y' : defaultOptionNo,
    );
    _floatingWindowDisabled = disable;
    gFFI.serverModel.androidUpdatekeepScreenOn();
    _safeNotify();
  }

  @override
  Future<void> setKeepScreenOnMode(String mode) async {
    if (isOptionFixed(kOptionKeepScreenOn) || _floatingWindowDisabled) return;
    await bind.mainSetLocalOption(key: kOptionKeepScreenOn, value: mode);
    _keepScreenOnMode = _normalizeKeepScreenOn(mode);
    gFFI.serverModel.androidUpdatekeepScreenOn();
    _safeNotify();
  }

  @override
  Future<void> setAllowLanDiscovery(bool enabled) async {
    if (isOptionFixed(kOptionEnableLanDiscovery)) return;
    await bind.mainSetOption(
      key: kOptionEnableLanDiscovery,
      value: bool2option(kOptionEnableLanDiscovery, enabled),
    );
    _allowLanDiscovery = option2bool(
      kOptionEnableLanDiscovery,
      await bind.mainGetOption(key: kOptionEnableLanDiscovery),
    );
    _safeNotify();
  }

  @override
  Future<void> setEnableDirectIpAccess(bool enabled) async {
    if (isOptionFixed(kOptionDirectServer)) return;
    await bind.mainSetOption(
      key: kOptionDirectServer,
      value: bool2option(kOptionDirectServer, enabled),
    );
    _enableDirectIpAccess = enabled;
    _localIpAddress = bind.mainGetOptionSync(key: 'local-ip-addr');
    _safeNotify();
  }

  @override
  Future<void> editDirectAccessPort(BuildContext context) async {
    if (isOptionFixed(kOptionDirectAccessPort)) return;
    final port =
        await changeDirectAccessPort(_localIpAddress, _directAccessPort);
    _directAccessPort = port;
    _safeNotify();
  }

  @override
  Future<void> setEnableAdaptiveBitrate(bool enabled) async {
    if (isOptionFixed(kOptionEnableAbr)) return;
    await mainSetBoolOption(kOptionEnableAbr, enabled);
    _enableAdaptiveBitrate = await mainGetBoolOption(kOptionEnableAbr);
    _safeNotify();
  }

  @override
  Future<void> setEnableRecordSession(bool enabled) async {
    if (isOptionFixed(kOptionEnableRecordSession)) return;
    await mainSetBoolOption(kOptionEnableRecordSession, enabled);
    _enableRecordSession = await mainGetBoolOption(kOptionEnableRecordSession);
    _safeNotify();
  }

  @override
  Future<void> setThemeMode(ThemeMode mode) async {
    if (isOptionFixed(kCommConfKeyTheme)) return;
    await MyTheme.changeDarkMode(mode);
    _themeMode = mode;
    _safeNotify();
  }

  @override
  void openLanguageSelector(BuildContext context) {
    showLanguageSettings(gFFI.dialogManager);
  }

  @override
  Future<void> setAutoRecordOutgoing(bool enabled) async {
    if (isOptionFixed(kOptionAllowAutoRecordOutgoing)) return;
    await bind.mainSetLocalOption(
      key: kOptionAllowAutoRecordOutgoing,
      value: bool2option(kOptionAllowAutoRecordOutgoing, enabled),
    );
    _autoRecordOutgoing = option2bool(
      kOptionAllowAutoRecordOutgoing,
      bind.mainGetLocalOption(key: kOptionAllowAutoRecordOutgoing),
    );
    _safeNotify();
  }

  @override
  Future<void> setAutoRecordIncoming(bool enabled) async {
    if (isOptionFixed(kOptionAllowAutoRecordIncoming)) return;
    await bind.mainSetOption(
      key: kOptionAllowAutoRecordIncoming,
      value: bool2option(kOptionAllowAutoRecordIncoming, enabled),
    );
    _autoRecordIncoming = option2bool(
      kOptionAllowAutoRecordIncoming,
      await bind.mainGetOption(key: kOptionAllowAutoRecordIncoming),
    );
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class VioletSettingsPage extends StatefulWidget {
  const VioletSettingsPage({
    super.key,
    this.dataSource,
  });

  final VioletSettingsDataSource? dataSource;

  @override
  State<VioletSettingsPage> createState() => _VioletSettingsPageState();
}

class _VioletSettingsPageState extends State<VioletSettingsPage> {
  late final VioletSettingsDataSource _ds;
  late final bool _ownsDs;
  bool _advancedExpanded = false;

  @override
  void initState() {
    super.initState();
    _ownsDs = widget.dataSource == null;
    _ds = widget.dataSource ?? FfiVioletSettingsDataSource();
    _ds.addListener(_onChanged);
    _ds.initialize();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ds.removeListener(_onChanged);
    if (_ownsDs) {
      _ds.dispose();
    }
    super.dispose();
  }

  String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return '浅色';
      case ThemeMode.dark:
        return '深色';
      case ThemeMode.system:
        return '跟随系统';
    }
  }

  String _viewStyleLabel(String v) =>
      v == kRemoteViewStyleOriginal ? '原始比例' : '自适应';

  String _qualityLabel(String v) {
    if (v == kRemoteImageQualityBest) return '最佳画质';
    if (v == kRemoteImageQualityLow) return '响应优先';
    if (v == kRemoteImageQualityCustom) return '自定义';
    return '平衡';
  }

  String _codecLabel(String v) {
    for (final opt in _ds.availableCodecs) {
      if (opt.value == v) return opt.label;
    }
    return v.toUpperCase();
  }

  String _keepScreenOnLabel(String v) {
    switch (v) {
      case 'never':
        return '从不';
      case 'service-on':
        return '服务运行期间';
      default:
        return '受控期间';
    }
  }

  Future<void> _pickOption({
    required String title,
    required IconData icon,
    required String current,
    required List<VioletSelectOption> options,
    required Future<void> Function(String) onSelect,
  }) async {
    final p = VioletTheme.palette(context);
    final chosen = await showVioletDialog<String>(
      context,
      title: title,
      icon: icon,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            InkWell(
              onTap: () => Navigator.of(context).pop(option.value),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: option.value == current
                      ? p.accentSoft
                      : p.surfaceElevated.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: option.value == current
                        ? p.accent.withOpacity(0.75)
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            option.label,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 14.5,
                              fontWeight: option.value == current
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          if (option.subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              option.subtitle!,
                              style: TextStyle(
                                color: p.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Icon(
                      option.value == current
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      size: 20,
                      color: option.value == current ? p.accent : p.textMuted,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
      ],
    );
    if (chosen != null && chosen != current) {
      await onSelect(chosen);
    }
  }

  Future<void> _copyValue(String label, String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      showVioletToast(context, '$label 暂未就绪', isError: true);
      return;
    }
    await Clipboard.setData(ClipboardData(text: trimmed));
    if (mounted) {
      showVioletToast(context, '已复制$label');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = VioletTheme.palette(context);

    return SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
        children: [
          _buildProfileAndNodeHeader(p),
          const SizedBox(height: 18),
          if (!_ds.incomingOnly) ...[
            _buildControlAndDisplaySection(p),
            const SizedBox(height: 18),
          ],
          if (!_ds.outgoingOnly && !_ds.disableSettings && !_ds.hideSecurity) ...[
            _buildHostSecuritySection(p),
            const SizedBox(height: 18),
          ],
          _buildAppearanceAndGeneralSection(p),
          const SizedBox(height: 18),
          _buildAdvancedCollapsibleSection(p),
          const SizedBox(height: 18),
          _buildAboutSection(p),
        ],
      ),
    );
  }

  Widget _buildProfileAndNodeHeader(VioletPalette p) {
    final showServer =
        !_ds.disableSettings && !_ds.hideNetwork && !_ds.hideServer;
    final showProxy = !_ds.hideNetwork && !_ds.hideProxy;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(VioletTheme.cardRadius + 2),
        border: Border.all(color: p.borderSubtle),
      ),
      child: Column(
        children: [
          if (!_ds.disableAccount)
            InkWell(
              key: const ValueKey('violet-setting-account'),
              onTap: () => _ds.handleAccountTap(context),
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(VioletTheme.cardRadius + 2),
                bottom: (!showServer && !showProxy)
                    ? Radius.circular(VioletTheme.cardRadius + 2)
                    : Radius.zero,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 14, 15),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: p.accentGradient,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        _ds.isLoggedIn
                            ? Icons.verified_user_rounded
                            : Icons.person_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _ds.isLoggedIn ? _ds.accountLabel : '登录账号',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _ds.isLoggedIn
                                ? '点击管理或退出当前账号'
                                : _ds.accountLabel,
                            style: TextStyle(color: p.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: p.accentSoft,
                        borderRadius:
                            BorderRadius.circular(VioletTheme.pillRadius),
                      ),
                      child: Text(
                        _ds.isLoggedIn ? '退出' : '登录',
                        style: TextStyle(
                          color: p.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (!_ds.disableAccount && (showServer || showProxy))
            Divider(height: 1, color: p.borderSubtle),
          if (showServer)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _ds.isUsingPublicServer
                          ? p.statusOnline
                          : p.accentHover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('violet-setting-server'),
                      onTap: () => _ds.openServerConfig(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '中继节点',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              _ds.isUsingPublicServer
                                  ? '公共服务器（点击自建配置）'
                                  : '已启用自建 ID / 中继服务器',
                              style:
                                  TextStyle(color: p.textMuted, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!_ds.disableSettings)
                    IconButton(
                      tooltip: '扫码导入服务器配置',
                      onPressed: () => _ds.openQrScanner(context),
                      icon: Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 20,
                        color: p.textMuted,
                      ),
                    ),
                  IconButton(
                    tooltip: '配置中继服务器',
                    onPressed: () => _ds.openServerConfig(context),
                    icon: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: p.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          if (showServer) ...[
            Divider(height: 1, indent: 16, endIndent: 16, color: p.borderSubtle),
            _VioletSettingTile(
              key: const ValueKey('violet-setting-relay-diagnostics'),
              icon: Icons.monitor_heart_outlined,
              title: '中继端口体检与自建模板',
              subtitle: '检测 21115–21117 / UDP 21116 · NAT 回环 · Docker 模板',
              palette: p,
              onTap: () => _ds.openRelayDiagnostics(context),
            ),
          ],
          if (showServer && showProxy)
            Divider(height: 1, indent: 16, endIndent: 16, color: p.borderSubtle),
          if (showProxy)
            _VioletSettingTile(
              icon: Icons.hub_outlined,
              title: '网络代理 (Socks5 / HTTP)',
              palette: p,
              onTap: () => _ds.openProxyConfig(context),
            ),
        ],
      ),
    );
  }

  Widget _buildControlAndDisplaySection(VioletPalette p) {
    final speed = _ds.trackpadSpeedPercent.clamp(50, 250);
    return _VioletSectionCard(
      title: '操控与画面',
      palette: p,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _IconBadge(icon: Icons.mouse_rounded, palette: p),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '默认远控操控模式',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '类 macOS 相对触摸板 / 直接触屏点按',
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _ModeSegmentButton(
                        key: const ValueKey('violet-mode-trackpad'),
                        label: '触摸板指针',
                        icon: Icons.touch_app_outlined,
                        selected: !_ds.defaultTouchMode,
                        palette: p,
                        onTap: () => _ds.setDefaultTouchMode(false),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _ModeSegmentButton(
                        key: const ValueKey('violet-mode-touch'),
                        label: '触屏直控',
                        icon: Icons.pan_tool_alt_outlined,
                        selected: _ds.defaultTouchMode,
                        palette: p,
                        onTap: () => _ds.setDefaultTouchMode(true),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _IconBadge(icon: Icons.speed_rounded, palette: p),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '触摸板指针速度',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '点右侧数值可一键恢复默认 100%',
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    key: const ValueKey('violet-trackpad-speed-reset'),
                    onTap: () =>
                        _ds.setTrackpadSpeedPercent(kDefaultTrackpadSpeed),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: p.accentSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${_ds.trackpadSpeedPercent}%',
                        style: TextStyle(
                          color: p.accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: p.accent,
                  inactiveTrackColor: p.surfaceElevated,
                  thumbColor: Colors.white,
                  overlayColor: p.accentSoft,
                  trackHeight: 4,
                ),
                child: Slider(
                  key: const ValueKey('violet-trackpad-speed-slider'),
                  min: 50,
                  max: 250,
                  divisions: 20,
                  value: speed.toDouble(),
                  onChanged: (v) => _ds.setTrackpadSpeedPercent(v.round()),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _IconBadge(icon: Icons.linear_scale_rounded, palette: p),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '指针移动方式',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '默认固定线性速度；也可开启 S 型甩动加速',
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _ModeSegmentButton(
                        key: const ValueKey('violet-trackpad-accel-fixed'),
                        label: '固定速度',
                        icon: Icons.linear_scale_rounded,
                        selected: !_ds.trackpadAccelerationEnabled,
                        palette: p,
                        onTap: () => _ds.setTrackpadAccelerationEnabled(false),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _ModeSegmentButton(
                        key: const ValueKey('violet-trackpad-accel-dynamic'),
                        label: '动态加速',
                        icon: Icons.speed_rounded,
                        selected: _ds.trackpadAccelerationEnabled,
                        palette: p,
                        onTap: () => _ds.setTrackpadAccelerationEnabled(true),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _VioletSettingTile(
          icon: Icons.hd_outlined,
          title: '默认图像质量',
          trailingText: _qualityLabel(_ds.imageQuality),
          palette: p,
          onTap: () => _pickOption(
            title: '默认图像质量',
            icon: Icons.hd_outlined,
            current: _ds.imageQuality,
            options: const [
              VioletSelectOption(
                value: kRemoteImageQualityBest,
                label: '最佳画质',
                subtitle: '高码率清晰画面，适合文字与代码阅读',
              ),
              VioletSelectOption(
                value: kRemoteImageQualityBalanced,
                label: '平衡',
                subtitle: '兼顾流畅度与画面细节',
              ),
              VioletSelectOption(
                value: kRemoteImageQualityLow,
                label: '响应优先',
                subtitle: '弱网或移动网络下优先保证跟手度',
              ),
            ],
            onSelect: _ds.setImageQuality,
          ),
        ),
        _VioletSettingTile(
          icon: Icons.aspect_ratio_rounded,
          title: '默认画面缩放',
          trailingText: _viewStyleLabel(_ds.viewStyle),
          palette: p,
          onTap: () => _pickOption(
            title: '默认画面缩放',
            icon: Icons.aspect_ratio_rounded,
            current: _ds.viewStyle,
            options: const [
              VioletSelectOption(
                value: kRemoteViewStyleAdaptive,
                label: '自适应',
                subtitle: '自动缩放以完整贴合手机屏幕',
              ),
              VioletSelectOption(
                value: kRemoteViewStyleOriginal,
                label: '原始比例',
                subtitle: '按远端真实分辨率 1:1 渲染',
              ),
            ],
            onSelect: _ds.setViewStyle,
          ),
        ),
        _VioletSettingTile(
          icon: Icons.memory_rounded,
          title: '视频编解码偏好',
          trailingText: _codecLabel(_ds.codecPreference),
          palette: p,
          onTap: () => _pickOption(
            title: '视频编解码偏好',
            icon: Icons.memory_rounded,
            current: _ds.codecPreference,
            options: _ds.availableCodecs,
            onSelect: _ds.setCodecPreference,
          ),
        ),
        _VioletSwitchTile(
          key: const ValueKey('violet-switch-hwcodec'),
          icon: Icons.bolt_rounded,
          title: '硬件编解码加速',
          subtitle: '调用 MediaCodec 硬解，降低机身发热与耗电',
          value: _ds.enableHardwareCodec,
          palette: p,
          onChanged: _ds.setEnableHardwareCodec,
        ),
        _VioletSwitchTile(
          icon: Icons.wb_sunny_outlined,
          title: '远控期间屏幕常亮',
          value: _ds.keepAwakeDuringSession,
          palette: p,
          onChanged: _ds.setKeepAwakeDuringSession,
        ),
      ],
    );
  }

  Widget _buildHostSecuritySection(VioletPalette p) {
    final ipPort = _ds.localIpAddress.isEmpty
        ? '未获取到局域网地址'
        : '${_ds.localIpAddress}${_ds.directAccessPort.isEmpty ? "" : ":${_ds.directAccessPort}"}';
    return _VioletSectionCard(
      title: '被控安全与后台驻留',
      palette: p,
      children: [
        _VioletSwitchTile(
          icon: Icons.power_settings_new_rounded,
          title: '开机自启被控服务',
          subtitle: '需授予忽略电池优化与悬浮窗权限',
          value: _ds.startOnBoot,
          palette: p,
          onChanged: _ds.setStartOnBoot,
        ),
        _VioletSwitchTile(
          icon: Icons.picture_in_picture_alt_rounded,
          title: '被控状态悬浮窗',
          subtitle: '用于前台服务保活与连接提示',
          value: _ds.floatingWindowEnabled,
          palette: p,
          onChanged: _ds.setFloatingWindowEnabled,
        ),
        _VioletSettingTile(
          icon: Icons.lightbulb_outline_rounded,
          title: '被控常亮策略',
          subtitle: _ds.floatingWindowEnabled ? null : '需先开启状态悬浮窗',
          trailingText: _keepScreenOnLabel(_ds.keepScreenOnMode),
          palette: p,
          onTap: !_ds.floatingWindowEnabled
              ? null
              : () => _pickOption(
                    title: '被控常亮策略',
                    icon: Icons.lightbulb_outline_rounded,
                    current: _ds.keepScreenOnMode,
                    options: const [
                      VioletSelectOption(value: 'never', label: '从不'),
                      VioletSelectOption(
                          value: 'during-controlled', label: '受控期间'),
                      VioletSelectOption(value: 'service-on', label: '服务运行期间'),
                    ],
                    onSelect: _ds.setKeepScreenOnMode,
                  ),
        ),
        _VioletSwitchTile(
          icon: Icons.radar_rounded,
          title: '允许局域网发现',
          value: _ds.allowLanDiscovery,
          palette: p,
          onChanged: _ds.setAllowLanDiscovery,
        ),
        _VioletSwitchTile(
          icon: Icons.lan_outlined,
          title: '局域网 IP 直连',
          subtitle: _ds.enableDirectIpAccess ? '地址：$ipPort' : '局域网内不经中继直接连入',
          value: _ds.enableDirectIpAccess,
          palette: p,
          onChanged: _ds.setEnableDirectIpAccess,
        ),
        if (_ds.enableDirectIpAccess)
          _VioletSettingTile(
            icon: Icons.edit_note_rounded,
            title: '修改直连监听端口',
            trailingText:
                _ds.directAccessPort.isEmpty ? '默认 (21118)' : _ds.directAccessPort,
            palette: p,
            onTap: () => _ds.editDirectAccessPort(context),
          ),
      ],
    );
  }

  Widget _buildAppearanceAndGeneralSection(VioletPalette p) {
    return _VioletSectionCard(
      title: '外观与通用',
      palette: p,
      children: [
        _VioletSettingTile(
          key: const ValueKey('violet-setting-theme'),
          icon: Icons.palette_outlined,
          title: '外观主题',
          trailingText: _themeLabel(_ds.themeMode),
          palette: p,
          onTap: () => _pickOption(
            title: '外观主题',
            icon: Icons.palette_outlined,
            current: _ds.themeMode.name,
            options: const [
              VioletSelectOption(
                value: 'system',
                label: '跟随系统',
                subtitle: '随 Android 系统深浅色自动切换',
              ),
              VioletSelectOption(
                value: 'dark',
                label: '深色模式',
                subtitle: '深空灰底色 + 紫罗兰高亮',
              ),
              VioletSelectOption(
                value: 'light',
                label: '浅色模式',
                subtitle: '日间明亮清晰观感',
              ),
            ],
            onSelect: (chosen) async {
              final next = chosen == 'dark'
                  ? ThemeMode.dark
                  : chosen == 'light'
                      ? ThemeMode.light
                      : ThemeMode.system;
              await _ds.setThemeMode(next);
            },
          ),
        ),
        _VioletSettingTile(
          icon: Icons.translate_rounded,
          title: '界面语言',
          palette: p,
          onTap: () => _ds.openLanguageSelector(context),
        ),
        if (!_ds.disableSettings && !_ds.incomingOnly)
          _VioletSettingTile(
            icon: Icons.keyboard_alt_outlined,
            title: '外接键盘快捷键',
            trailingText: _ds.keyboardShortcutsEnabled ? '已启用' : '已关闭',
            palette: p,
            onTap: () => _ds.openKeyboardShortcuts(context),
          ),
        _VioletSwitchTile(
          icon: Icons.terminal_rounded,
          title: '终端扩展按键栏',
          value: _ds.showTerminalExtraKeys,
          palette: p,
          onChanged: _ds.setShowTerminalExtraKeys,
        ),
      ],
    );
  }

  Widget _buildAdvancedCollapsibleSection(VioletPalette p) {
    final tiles = <Widget>[];
    if (!_ds.hideNetwork) {
      if (!_ds.disableSettings && !_ds.hideWebSocket) {
        tiles.add(
          _VioletSwitchTile(
            icon: Icons.sync_alt_rounded,
            title: 'WebSocket 传输',
            subtitle: '受限网络环境下可尝试开启',
            value: _ds.allowWebSocket,
            palette: p,
            onChanged: _ds.setAllowWebSocket,
          ),
        );
      }
      if (!_ds.incomingOnly) {
        tiles.addAll([
          _VioletSwitchTile(
            icon: Icons.cable_rounded,
            title: 'TCP 打洞直连',
            value: _ds.enableTcpPunch,
            palette: p,
            onChanged: _ds.setEnableTcpPunch,
          ),
          _VioletSwitchTile(
            icon: Icons.wifi_tethering_rounded,
            title: 'UDP 打洞直连',
            value: _ds.enableUdpPunch,
            palette: p,
            onChanged: _ds.setEnableUdpPunch,
          ),
          _VioletSwitchTile(
            icon: Icons.language_rounded,
            title: 'IPv6 点对点直连',
            value: _ds.enableIpv6Punch,
            palette: p,
            onChanged: _ds.setEnableIpv6Punch,
          ),
          _VioletSwitchTile(
            icon: Icons.podcasts_rounded,
            title: 'WebRTC 穿透',
            value: _ds.enableWebrtc,
            palette: p,
            onChanged: _ds.setEnableWebrtc,
          ),
        ]);
      }
      if (!_ds.isUsingPublicServer) {
        tiles.add(
          _VioletSwitchTile(
            icon: Icons.gpp_maybe_outlined,
            title: '允许不安全 TLS 回退',
            value: _ds.allowInsecureTlsFallback,
            palette: p,
            onChanged: _ds.setAllowInsecureTlsFallback,
          ),
        );
        if (!_ds.outgoingOnly) {
          tiles.add(
            _VioletSwitchTile(
              icon: Icons.portable_wifi_off_rounded,
              title: '强制禁用 UDP',
              value: _ds.disableUdp,
              palette: p,
              onChanged: _ds.setDisableUdp,
            ),
          );
        }
      }
    }
    if (!_ds.outgoingOnly && !_ds.disableSettings && !_ds.hideSecurity) {
      tiles.addAll([
        _VioletSwitchTile(
          icon: Icons.tune_rounded,
          title: '自适应码率 (ABR)',
          value: _ds.enableAdaptiveBitrate,
          palette: p,
          onChanged: _ds.setEnableAdaptiveBitrate,
        ),
        _VioletSwitchTile(
          icon: Icons.videocam_outlined,
          title: '允许录制被控会话',
          value: _ds.enableRecordSession,
          palette: p,
          onChanged: _ds.setEnableRecordSession,
        ),
      ]);
    }
    if (!_ds.incomingOnly) {
      tiles.add(
        _VioletSwitchTile(
          icon: Icons.fiber_manual_record_outlined,
          title: '自动录制呼出会话',
          subtitle: _ds.videoSaveDirectory.isEmpty
              ? null
              : '路径：${_ds.videoSaveDirectory}',
          value: _ds.autoRecordOutgoing,
          palette: p,
          onChanged: _ds.setAutoRecordOutgoing,
        ),
      );
    }
    if (!_ds.outgoingOnly) {
      tiles.add(
        _VioletSwitchTile(
          icon: Icons.voicemail_rounded,
          title: '自动录制被控会话',
          value: _ds.autoRecordIncoming,
          palette: p,
          onChanged: _ds.setAutoRecordIncoming,
        ),
      );
    }
    if (tiles.isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
        border: Border.all(color: p.borderSubtle),
      ),
      child: Column(
        children: [
          InkWell(
            key: const ValueKey('violet-advanced-toggle'),
            onTap: () => setState(() => _advancedExpanded = !_advancedExpanded),
            borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  _IconBadge(icon: Icons.engineering_outlined, palette: p),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '高级网络与会话录制',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'P2P 打洞、WebSocket、码率自适应与自动录屏',
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _advancedExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      Icons.expand_more_rounded,
                      color: p.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_advancedExpanded) ...[
            Divider(height: 1, color: p.borderSubtle),
            for (var i = 0; i < tiles.length; i++) ...[
              tiles[i],
              if (i < tiles.length - 1)
                Divider(
                  height: 1,
                  indent: 58,
                  endIndent: 16,
                  color: p.borderSubtle,
                ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildAboutSection(VioletPalette p) {
    final formattedId =
        trimID(_ds.localId).isEmpty ? '获取中…' : formatID(_ds.localId);
    final shortFp = _ds.fingerprint.length > 22
        ? '${_ds.fingerprint.substring(0, 10)}…${_ds.fingerprint.substring(_ds.fingerprint.length - 8)}'
        : (_ds.fingerprint.isEmpty ? '未生成' : _ds.fingerprint);

    return _VioletSectionCard(
      title: '关于 VioletDesk',
      palette: p,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: p.accentGradient,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.desktop_windows_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'VioletDesk ${_ds.appVersion}',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'top.v1olet.violetdesk${_ds.buildDate.isEmpty ? "" : " · ${_ds.buildDate}"}',
                      style: TextStyle(color: p.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _VioletSettingTile(
          key: const ValueKey('violet-about-copy-id'),
          icon: Icons.badge_outlined,
          title: '本机设备 ID',
          trailingText: formattedId,
          showChevron: false,
          palette: p,
          onTap: () => _copyValue('本机 ID', formattedId),
        ),
        _VioletSettingTile(
          key: const ValueKey('violet-about-copy-fp'),
          icon: Icons.fingerprint_rounded,
          title: '安全指纹',
          trailingText: shortFp,
          showChevron: false,
          palette: p,
          onTap: () => _copyValue('安全指纹', _ds.fingerprint),
        ),
        _VioletSettingTile(
          key: const ValueKey('violet-open-legacy-settings'),
          icon: Icons.settings_applications_outlined,
          title: '原版全部设置',
          subtitle: '查看 2FA、白名单、快速部署等完整原版配置',
          palette: p,
          onTap: () => _ds.openLegacySettings(context),
        ),
      ],
    );
  }
}

class _VioletSectionCard extends StatelessWidget {
  const _VioletSectionCard({
    required this.title,
    required this.palette,
    required this.children,
  });

  final String title;
  final VioletPalette palette;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            title,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
            border: Border.all(color: palette.borderSubtle),
          ),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                children[i],
                if (i < children.length - 1)
                  Divider(
                    height: 1,
                    indent: 58,
                    endIndent: 16,
                    color: palette.borderSubtle,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.palette});

  final IconData icon;
  final VioletPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: palette.accentSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: palette.accent),
    );
  }
}

class _VioletSettingTile extends StatelessWidget {
  const _VioletSettingTile({
    super.key,
    required this.icon,
    required this.title,
    required this.palette,
    this.subtitle,
    this.trailingText,
    this.showChevron = true,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final bool showChevron;
  final VioletPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            _IconBadge(icon: icon, palette: palette),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: onTap == null
                          ? palette.textMuted
                          : palette.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(color: palette.textMuted, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            if (trailingText != null && trailingText!.isNotEmpty) ...[
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 145),
                  child: Text(
                    trailingText!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
            if (showChevron) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: palette.textMuted.withOpacity(0.75),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VioletSwitchTile extends StatelessWidget {
  const _VioletSwitchTile({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.palette,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final VioletPalette palette;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
        child: Row(
          children: [
            _IconBadge(icon: icon, palette: palette),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(color: palette.textMuted, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeSegmentButton extends StatelessWidget {
  const _ModeSegmentButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VioletPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
        decoration: BoxDecoration(
          gradient: selected ? palette.accentGradient : null,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : palette.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : palette.textMuted,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
