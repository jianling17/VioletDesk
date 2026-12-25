import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart' hide Dialog;
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:get/get.dart';

typedef VioletSaveServerConfigCallback = Future<bool> Function(
  ServerConfig config,
  void Function({String? idError, String? relayError, String? apiError})
      setErrors,
);

/// Violet 风格的私有中继服务器配置弹窗，取代原版白底弹窗并隐藏无用 API 警告
Future<bool?> showVioletRelayConfigDialog(
  BuildContext context, {
  ServerConfig? initialConfig,
  VoidCallback? onSaved,
  VoidCallback? onOpenDiagnostics,
  VioletSaveServerConfigCallback? onSaveOverride,
}) async {
  var config = initialConfig;
  if (config == null) {
    Map<String, dynamic> options = {};
    try {
      options = jsonDecode(await bind.mainGetOptions()) as Map<String, dynamic>;
    } catch (_) {}
    config = ServerConfig.fromOptions(options);
  }
  if (!context.mounted) return null;

  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _VioletRelayConfigDialog(
      initialConfig: config!,
      onOpenDiagnostics: onOpenDiagnostics,
      onSaveOverride: onSaveOverride,
    ),
  );
  if (saved == true) {
    onSaved?.call();
  }
  return saved;
}

class _VioletRelayConfigDialog extends StatefulWidget {
  const _VioletRelayConfigDialog({
    required this.initialConfig,
    this.onOpenDiagnostics,
    this.onSaveOverride,
  });

  final ServerConfig initialConfig;
  final VoidCallback? onOpenDiagnostics;
  final VioletSaveServerConfigCallback? onSaveOverride;

  @override
  State<_VioletRelayConfigDialog> createState() =>
      _VioletRelayConfigDialogState();
}

class _VioletRelayConfigDialogState extends State<_VioletRelayConfigDialog> {
  late final TextEditingController _idCtrl;
  late final TextEditingController _relayCtrl;
  late final TextEditingController _apiCtrl;
  late final TextEditingController _keyCtrl;

  String _idError = '';
  String _relayError = '';
  String _apiError = '';
  bool _saving = false;
  bool _showAdvancedApi = false;

  @override
  void initState() {
    super.initState();
    _idCtrl = TextEditingController(text: widget.initialConfig.idServer);
    _relayCtrl = TextEditingController(text: widget.initialConfig.relayServer);
    _apiCtrl = TextEditingController(text: widget.initialConfig.apiServer);
    _keyCtrl = TextEditingController(text: widget.initialConfig.key);
    _showAdvancedApi = widget.initialConfig.apiServer.trim().isNotEmpty;
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _relayCtrl.dispose();
    _apiCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _importFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (raw.isEmpty) {
      showVioletToast(context, '剪贴板为空，请先复制配置字符串', isError: true);
      return;
    }
    try {
      final cleaned = raw.startsWith('config=') ? raw.substring(7) : raw;
      final decoded = ServerConfig.decode(cleaned);
      setState(() {
        _idCtrl.text = decoded.idServer;
        _relayCtrl.text = decoded.relayServer;
        _apiCtrl.text = decoded.apiServer;
        _keyCtrl.text = decoded.key;
        _idError = '';
        _relayError = '';
        _apiError = '';
        if (decoded.apiServer.isNotEmpty) _showAdvancedApi = true;
      });
      showVioletToast(context, '已解析配置串，点击保存即可生效');
    } catch (_) {
      showVioletToast(context, '无法解析剪贴板中的服务器配置串', isError: true);
    }
  }

  void _exportToClipboard() {
    final encoded = ServerConfig(
      idServer: _idCtrl.text.trim(),
      relayServer: _relayCtrl.text.trim(),
      apiServer: _apiCtrl.text.trim(),
      key: _keyCtrl.text.trim(),
    ).encode();
    Clipboard.setData(ClipboardData(text: encoded));
    showVioletToast(context, '已复制服务器配置串');
  }

  void _clearAll() {
    setState(() {
      _idCtrl.clear();
      _relayCtrl.clear();
      _apiCtrl.clear();
      _keyCtrl.clear();
      _idError = '';
      _relayError = '';
      _apiError = '';
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    final apiText = _apiCtrl.text.trim();
    if (apiText.isNotEmpty &&
        !apiText.startsWith('http://') &&
        !apiText.startsWith('https://')) {
      setState(() => _apiError = '必须以 http:// 或 https:// 开头');
      return;
    }

    setState(() {
      _saving = true;
      _idError = '';
      _relayError = '';
      _apiError = '';
    });

    final cfg = ServerConfig(
      idServer: _idCtrl.text.trim(),
      relayServer: _relayCtrl.text.trim(),
      apiServer: apiText,
      key: _keyCtrl.text.trim(),
    );

    var ok = false;
    if (widget.onSaveOverride != null) {
      ok = await widget.onSaveOverride!(cfg, ({idError, relayError, apiError}) {
        if (!mounted) return;
        setState(() {
          if (idError != null) _idError = idError;
          if (relayError != null) _relayError = relayError;
          if (apiError != null) _apiError = apiError;
        });
      });
    } else {
      final idMsg = ''.obs;
      final relayMsg = ''.obs;
      final apiMsg = ''.obs;
      ok = await setServerConfig(
        null,
        [idMsg, relayMsg, apiMsg],
        cfg,
      );
      if (mounted) {
        setState(() {
          _idError = idMsg.value;
          _relayError = relayMsg.value;
          _apiError = apiMsg.value;
        });
      }
    }

    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      showVioletToast(context, '私有中继配置已保存');
      Navigator.of(context).pop(true);
    } else {
      showVioletToast(context, '配置校验未通过，请检查服务器地址', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = VioletTheme.palette(context);
    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VioletTheme.dialogRadius),
        side: BorderSide(color: p.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.dns_rounded, color: p.accent, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '私有中继服务器',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '兼容 hbbs / hbbr 配置串一键导入导出',
                          style: TextStyle(color: p.textMuted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('violet-relay-import-clipboard'),
                    tooltip: '从剪贴板导入配置串',
                    onPressed: _importFromClipboard,
                    icon: Icon(Icons.content_paste_rounded,
                        size: 19, color: p.accentHover),
                  ),
                  IconButton(
                    key: const ValueKey('violet-relay-export-clipboard'),
                    tooltip: '复制导出配置串',
                    onPressed: _exportToClipboard,
                    icon: Icon(Icons.copy_rounded, size: 19, color: p.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey('violet-relay-id-input'),
                controller: _idCtrl,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'ID 服务器（hbbs）',
                  hintText: '例如：relay.v1olet.top 或公网 IP',
                  errorText: _idError.isEmpty ? null : _idError,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('violet-relay-server-input'),
                controller: _relayCtrl,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: '中继服务器（hbbr，留空自动跟随 ID 服务器）',
                  hintText: '同机部署时留空即可',
                  errorText: _relayError.isEmpty ? null : _relayError,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('violet-relay-key-input'),
                controller: _keyCtrl,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: '服务器公钥（Key）',
                  hintText: '粘贴 id_ed25519.pub 内容',
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () =>
                    setState(() => _showAdvancedApi = !_showAdvancedApi),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        _showAdvancedApi
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 18,
                        color: p.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '高级项：API 服务器（纯离线自建可留空）',
                        style: TextStyle(color: p.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              if (_showAdvancedApi) ...[
                const SizedBox(height: 6),
                TextField(
                  key: const ValueKey('violet-relay-api-input'),
                  controller: _apiCtrl,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: 'API 服务器（可选）',
                    hintText: 'https://...',
                    errorText: _apiError.isEmpty ? null : _apiError,
                  ),
                ),
              ],
              if (_saving) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  TextButton(
                    key: const ValueKey('violet-relay-clear-btn'),
                    onPressed: _saving ? null : _clearAll,
                    child: const Text('清空'),
                  ),
                  if (widget.onOpenDiagnostics != null)
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () {
                              Navigator.of(context).pop(false);
                              widget.onOpenDiagnostics?.call();
                            },
                      child: const Text('端口体检'),
                    ),
                  const Spacer(),
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.of(context).pop(false),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 6),
                  ElevatedButton(
                    key: const ValueKey('violet-relay-save-btn'),
                    onPressed: _saving ? null : _submit,
                    child: const Text('保存'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
