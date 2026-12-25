import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/mobile/pages/scan_page.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/violet/services/violet_relay_diagnostics.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_hbb/violet/widgets/violet_relay_config_dialog.dart';
import 'package:get/get.dart';

abstract class VioletRelayDiagnosticsDataSource {
  Future<ServerConfig> loadCurrentConfig();
  Future<bool> saveConfig(ServerConfig config);
  Future<VioletRelayDiagnosticReport> runDiagnostics({
    required String idServer,
    required String relayServer,
  });
  void openQrScanner(BuildContext context);
  void openLegacyServerSettings(BuildContext context);
}

class FfiVioletRelayDiagnosticsDataSource
    extends VioletRelayDiagnosticsDataSource {
  FfiVioletRelayDiagnosticsDataSource({
    VioletRelayDiagnosticsRunner? runner,
  }) : _runner = runner ?? VioletRelayDiagnosticsRunner();

  final VioletRelayDiagnosticsRunner _runner;

  @override
  Future<ServerConfig> loadCurrentConfig() async {
    try {
      final raw = await bind.mainGetOptions();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return ServerConfig.fromOptions(decoded);
    } catch (_) {
      return ServerConfig();
    }
  }

  @override
  Future<bool> saveConfig(ServerConfig config) async {
    final errMsgs = <RxString>[''.obs, ''.obs, ''.obs];
    return setServerConfig(null, errMsgs, config);
  }

  @override
  Future<VioletRelayDiagnosticReport> runDiagnostics({
    required String idServer,
    required String relayServer,
  }) {
    return _runner.run(rawIdServer: idServer, rawRelayServer: relayServer);
  }

  @override
  void openQrScanner(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ScanPage()),
    );
  }

  @override
  void openLegacyServerSettings(BuildContext context) {
    showVioletRelayConfigDialog(context);
  }
}

enum VioletRelayPageTab { diagnostics, deploy }

class VioletRelayDiagnosticsPage extends StatefulWidget {
  const VioletRelayDiagnosticsPage({
    super.key,
    this.dataSource,
    this.initialTab = VioletRelayPageTab.diagnostics,
  });

  final VioletRelayDiagnosticsDataSource? dataSource;
  final VioletRelayPageTab initialTab;

  @override
  State<VioletRelayDiagnosticsPage> createState() =>
      _VioletRelayDiagnosticsPageState();
}

class _VioletRelayDiagnosticsPageState
    extends State<VioletRelayDiagnosticsPage> {
  late final VioletRelayDiagnosticsDataSource _ds;
  final TextEditingController _idCtrl = TextEditingController();
  final TextEditingController _relayCtrl = TextEditingController();
  final TextEditingController _keyCtrl = TextEditingController();
  String _apiServer = '';

  late VioletRelayPageTab _tab;
  bool _running = false;
  bool _saving = false;
  bool _requireKeyEncryption = true;
  bool _includeWebSocketPorts = false;
  VioletRelayDiagnosticReport? _report;

  @override
  void initState() {
    super.initState();
    _ds = widget.dataSource ?? FfiVioletRelayDiagnosticsDataSource();
    _tab = widget.initialTab;
    _idCtrl.addListener(_onFieldChanged);
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    final config = await _ds.loadCurrentConfig();
    if (!mounted) return;
    _idCtrl.text = config.idServer;
    _relayCtrl.text = config.relayServer;
    _keyCtrl.text = config.key;
    _apiServer = config.apiServer;
    setState(() {});
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _idCtrl.removeListener(_onFieldChanged);
    _idCtrl.dispose();
    _relayCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _runCheck() async {
    if (_running) return;
    FocusScope.of(context).unfocus();
    final idText = _idCtrl.text.trim();
    if (idText.isEmpty) {
      showVioletToast(context, '请先填写自建 ID 服务器域名或 IP', isError: true);
      return;
    }
    setState(() => _running = true);
    try {
      final report = await _ds.runDiagnostics(
        idServer: idText,
        relayServer: _relayCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _report = report;
        _running = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _running = false);
      showVioletToast(context, '体检异常：$error', isError: true);
    }
  }

  Future<void> _importFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (raw.isEmpty) {
      showVioletToast(context, '剪贴板为空，请先复制服务器配置字符串', isError: true);
      return;
    }
    try {
      final decoded = ServerConfig.decode(raw);
      if (decoded.idServer.isEmpty && decoded.relayServer.isEmpty) {
        showVioletToast(context, '配置字符串中未包含服务器地址', isError: true);
        return;
      }
      _idCtrl.text = decoded.idServer;
      _relayCtrl.text = decoded.relayServer;
      _keyCtrl.text = decoded.key;
      _apiServer = decoded.apiServer;
      setState(() {});
      showVioletToast(
        context,
        '已导入配置，可立即开始体检或保存生效',
        icon: Icons.check_circle_outline_rounded,
      );
    } catch (_) {
      showVioletToast(
        context,
        '剪贴板内容不是有效的 RustDesk/VioletDesk 配置串',
        isError: true,
      );
    }
  }

  Future<void> _saveCurrentConfig() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final config = ServerConfig(
      idServer: _idCtrl.text.trim(),
      relayServer: _relayCtrl.text.trim(),
      apiServer: _apiServer,
      key: _keyCtrl.text.trim(),
    );
    final ok = await _ds.saveConfig(config);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      showVioletToast(context, '已应用到本机中继配置');
    } else {
      showVioletToast(context, '保存失败，请核对服务器格式', isError: true);
    }
  }

  Future<void> _copyText(String label, String content) async {
    await Clipboard.setData(ClipboardData(text: content));
    if (mounted) {
      showVioletToast(context, '已复制$label');
    }
  }

  Color _statusColor(VioletPalette p, VioletCheckStatus status) {
    switch (status) {
      case VioletCheckStatus.pass:
        return p.statusOnline;
      case VioletCheckStatus.warn:
        return p.statusWarning;
      case VioletCheckStatus.fail:
        return p.statusOffline;
    }
  }

  String _statusBadgeText(VioletCheckStatus status) {
    switch (status) {
      case VioletCheckStatus.pass:
        return '正常';
      case VioletCheckStatus.warn:
        return '提示';
      case VioletCheckStatus.fail:
        return '异常';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = VioletTheme.palette(context);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: const Text('自建中继体检与部署'),
        actions: [
          IconButton(
            tooltip: '原版服务器配置',
            onPressed: () => _ds.openLegacyServerSettings(context),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.borderSubtle),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _TabPill(
                        key: const ValueKey('violet-relay-tab-check'),
                        label: '端口体检与导入',
                        icon: Icons.monitor_heart_outlined,
                        selected: _tab == VioletRelayPageTab.diagnostics,
                        palette: p,
                        onTap: () => setState(
                          () => _tab = VioletRelayPageTab.diagnostics,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _TabPill(
                        key: const ValueKey('violet-relay-tab-deploy'),
                        label: '一键 Docker 模板',
                        icon: Icons.rocket_launch_outlined,
                        selected: _tab == VioletRelayPageTab.deploy,
                        palette: p,
                        onTap: () => setState(
                          () => _tab = VioletRelayPageTab.deploy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _tab == VioletRelayPageTab.diagnostics
                  ? _buildDiagnosticsTab(p)
                  : _buildDeployTab(p),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiagnosticsTab(VioletPalette p) {
    final report = _report;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(VioletTheme.cardRadius + 2),
            border: Border.all(color: p.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '私有中继目标节点',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '在家走局域网直连，出门同一套软件自动切私有中继。',
                style: TextStyle(color: p.textMuted, fontSize: 12.2),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey('violet-relay-id-input'),
                controller: _idCtrl,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'ID 服务器（hbbs）',
                  hintText: '例如 relay.example.com 或公网 IP',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('violet-relay-relay-input'),
                controller: _relayCtrl,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: '中继服务器（hbbr，可留空默认同上）',
                  hintText: '留空自动复用 ID 服务器地址',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('violet-relay-key-input'),
                controller: _keyCtrl,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: '公钥 Key（可选）',
                  hintText: '对应服务器 data/id_ed25519.pub 内容',
                ),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  gradient: p.accentGradient,
                  borderRadius: BorderRadius.circular(VioletTheme.inputRadius),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const ValueKey('violet-relay-run-check'),
                    onTap: _running ? null : _runCheck,
                    borderRadius:
                        BorderRadius.circular(VioletTheme.inputRadius),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_running)
                            const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          else
                            const Icon(
                              Icons.health_and_safety_rounded,
                              size: 19,
                              color: Colors.white,
                            ),
                          const SizedBox(width: 8),
                          Text(
                            _running
                                ? '正在体检 21115–21117 / UDP 21116…'
                                : '一键开始端口体检',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('violet-relay-import-clipboard'),
                    onPressed: _importFromClipboard,
                    icon: const Icon(Icons.content_paste_go_rounded, size: 16),
                    label: const Text('粘贴导入配置'),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('violet-relay-scan-qr'),
                    onPressed: () => _ds.openQrScanner(context),
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                    label: const Text('扫码导入'),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('violet-relay-save-config'),
                    onPressed: _saving ? null : _saveCurrentConfig,
                    icon: const Icon(Icons.save_outlined, size: 16),
                    label: Text(_saving ? '保存中…' : '保存为本机配置'),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (report != null) ...[
          const SizedBox(height: 16),
          _buildReportSection(p, report),
        ],
      ],
    );
  }

  Widget _buildReportSection(
    VioletPalette p,
    VioletRelayDiagnosticReport report,
  ) {
    final overallColor = _statusColor(p, report.overallStatus);
    final resolvedText = report.resolvedIdIps.isEmpty
        ? '未解析'
        : report.resolvedIdIps.join(', ');
    final localText = report.localLanIps.isEmpty
        ? '未检测到网卡地址'
        : report.localLanIps.take(2).join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('violet-relay-report-summary'),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: overallColor.withOpacity(0.12),
            borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
            border: Border.all(color: overallColor.withOpacity(0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    report.overallStatus == VioletCheckStatus.pass
                        ? Icons.verified_rounded
                        : (report.overallStatus == VioletCheckStatus.warn
                            ? Icons.warning_amber_rounded
                            : Icons.error_outline_rounded),
                    color: overallColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      report.headline,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '解析目标：$resolvedText\n本机网络：$localText',
                style: TextStyle(
                  color: p.textMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          key: const ValueKey('violet-relay-nat-card'),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
            border: Border.all(color: p.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.alt_route_rounded, size: 18, color: p.accent),
                  const SizedBox(width: 8),
                  Text(
                    'NAT 回环与网络路径识别',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                report.natSummary,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                report.natAdvice,
                style: TextStyle(
                  color: p.textMuted,
                  fontSize: 12.2,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
            border: Border.all(color: p.borderSubtle),
          ),
          child: Column(
            children: [
              for (var i = 0; i < report.checks.length; i++) ...[
                _buildPortItem(p, report.checks[i]),
                if (i < report.checks.length - 1)
                  Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: p.borderSubtle,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPortItem(VioletPalette p, VioletPortCheckItem item) {
    final c = _statusColor(p, item.status);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: c.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  item.label,
                  style: TextStyle(
                    color: c,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.role,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                decoration: BoxDecoration(
                  color: c.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _statusBadgeText(item.status),
                  style: TextStyle(
                    color: c,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${item.host}:${item.port} · ${item.summary}',
            style: TextStyle(color: p.textMuted, fontSize: 12.2),
          ),
          if (item.fixHint != null && item.fixHint!.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              '建议：${item.fixHint}',
              style: TextStyle(
                color: c.withOpacity(0.92),
                fontSize: 11.8,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDeployTab(VioletPalette p) {
    final composeText = VioletRelayDeployTemplates.generateDockerCompose(
      publicHost: _idCtrl.text,
      requireKeyEncryption: _requireKeyEncryption,
      includeWebSocketPorts: _includeWebSocketPorts,
    );
    final commandsText = VioletRelayDeployTemplates.generateQuickCommands(
      includeWebSocketPorts: _includeWebSocketPorts,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(VioletTheme.cardRadius + 2),
            border: Border.all(color: p.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '定制你的私有中继模板',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '只需一台轻量云服务器或有公网 IP 的 NAS，5 分钟拥有专属低延迟中继。',
                style: TextStyle(color: p.textMuted, fontSize: 12.2),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('violet-deploy-host-input'),
                controller: _idCtrl,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: '服务器公网域名或 IP',
                  hintText: '留空则生成占位符 your-domain-or-ip.example.com',
                ),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                key: const ValueKey('violet-deploy-require-key'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '强制公钥鉴权（-k _）',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 13.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '拒绝陌生客户端蹭流量，推荐始终开启',
                  style: TextStyle(color: p.textMuted, fontSize: 12),
                ),
                value: _requireKeyEncryption,
                onChanged: (v) => setState(() => _requireKeyEncryption = v),
              ),
              SwitchListTile(
                key: const ValueKey('violet-deploy-ws-ports'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '附加 WebSocket 端口（21118–21119）',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 13.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '如需网页端或公司严格防火墙穿透再勾选',
                  style: TextStyle(color: p.textMuted, fontSize: 12),
                ),
                value: _includeWebSocketPorts,
                onChanged: (v) => setState(() => _includeWebSocketPorts = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _CodeTemplateCard(
          title: 'docker-compose.yml',
          buttonKey: const ValueKey('violet-relay-copy-compose'),
          code: composeText,
          palette: p,
          onCopy: () => _copyText('docker-compose.yml 模板', composeText),
        ),
        const SizedBox(height: 14),
        _CodeTemplateCard(
          title: '启动、查看公钥与放行防火墙',
          buttonKey: const ValueKey('violet-relay-copy-commands'),
          code: commandsText,
          palette: p,
          onCopy: () => _copyText('部署命令', commandsText),
        ),
      ],
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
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
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          gradient: selected ? palette.accentGradient : null,
          borderRadius: BorderRadius.circular(10),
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

class _CodeTemplateCard extends StatelessWidget {
  const _CodeTemplateCard({
    required this.title,
    required this.buttonKey,
    required this.code,
    required this.palette,
    required this.onCopy,
  });

  final String title;
  final Key buttonKey;
  final String code;
  final VioletPalette palette;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                key: buttonKey,
                onPressed: onCopy,
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: const Text('一键复制'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.inputFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText(
                code,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontFamily: 'monospace',
                  fontSize: 11.8,
                  height: 1.45,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
