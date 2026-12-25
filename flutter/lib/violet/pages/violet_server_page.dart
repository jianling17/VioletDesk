import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/desktop_home_page.dart';
import 'package:flutter_hbb/mobile/pages/server_page.dart';
import 'package:flutter_hbb/mobile/widgets/dialog.dart';
import 'package:flutter_hbb/models/chat_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:flutter_hbb/utils/android_documents.dart';
import 'package:flutter_hbb/violet/pages/violet_chat_page.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:provider/provider.dart';

class VioletServerPage extends StatefulWidget {
  const VioletServerPage({super.key});

  @override
  State<VioletServerPage> createState() => _VioletServerPageState();
}

class _VioletServerPageState extends State<VioletServerPage> {
  Timer? _refreshTimer;
  bool _hidePassword = false;

  @override
  void initState() {
    super.initState();
    _refreshTimer = periodic_immediate(const Duration(seconds: 3), () async {
      await gFFI.serverModel.fetchID();
      gFFI.invokeMethod('check_service');
    });
    gFFI.serverModel.checkAndroidPermission();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy(String label, String text) async {
    final v = text.trim();
    if (v.isEmpty || v == '-') {
      showVioletToast(context, '$label 暂不可用', isError: true);
      return;
    }
    await Clipboard.setData(ClipboardData(text: v));
    if (mounted) {
      showVioletToast(context, '已复制$label：$v');
    }
  }

  void _toggleServiceWithCheck(ServerModel serverModel) {
    if (!serverModel.isStart &&
        gFFI.userModel.userName.value.isEmpty &&
        bind.mainGetLocalOption(key: 'show-scam-warning') != 'N') {
      showScamWarning(context, serverModel);
    } else {
      serverModel.toggleService();
    }
  }

  Future<void> _selectTransferFolder() async {
    final p = VioletTheme.palette(context);
    final choice = await showVioletDialog<bool>(
      context,
      icon: Icons.folder_open_rounded,
      title: '文件传输共享目录',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Icons.inventory_2_outlined, color: p.accent),
            title: Text('默认应用目录', style: TextStyle(color: p.textPrimary)),
            subtitle:
                Text('使用 VioletDesk 专属存储空间', style: TextStyle(color: p.textMuted, fontSize: 12)),
            onTap: () => Navigator.of(context).pop(true),
          ),
          ListTile(
            leading: Icon(Icons.create_new_folder_outlined, color: p.accent),
            title: Text('选择其他系统目录…', style: TextStyle(color: p.textPrimary)),
            subtitle:
                Text('通过系统文件选择器授权目录', style: TextStyle(color: p.textMuted, fontSize: 12)),
            onTap: () => Navigator.of(context).pop(false),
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
    if (choice == null) return;
    try {
      if (choice) {
        final path = await AndroidDocuments.workspace(share: true);
        await bind.setLocalFlutterOption(
          k: 'android-file-transfer-folder-setup',
          v: 'Y',
        );
        if (mounted) showVioletToast(context, '已设为：$path');
        return;
      }
      final selected = await AndroidDocuments.selectFolder(share: true);
      if (selected != null) {
        await bind.setLocalFlutterOption(
          k: 'android-file-transfer-folder-setup',
          v: 'Y',
        );
        final display = AndroidDocuments.displayPath(selected['path'] as String);
        if (mounted) showVioletToast(context, '已授权目录：$display');
      }
    } catch (error) {
      if (mounted) showVioletToast(context, error.toString(), isError: true);
    }
  }

  void _openSecurityMenu(ServerModel serverModel) {
    final p = VioletTheme.palette(context);
    final approveMode = serverModel.approveMode;
    final verificationMethod = serverModel.verificationMethod;
    final showPasswordOption = approveMode != 'click';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.textMuted.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '安全与密码策略',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (!isChangeIdDisabled())
                ListTile(
                  leading: Icon(Icons.badge_outlined, color: p.accent),
                  title: Text('修改设备 ID', style: TextStyle(color: p.textPrimary)),
                  enabled: serverModel.connectStatus > 0,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    changeIdDialog();
                  },
                ),
              if (showPasswordOption &&
                  verificationMethod != kUseTemporaryPassword &&
                  !isChangePermanentPasswordDisabled())
                ListTile(
                  leading: Icon(Icons.key_rounded, color: p.accent),
                  title: Text('设置固定安全密码', style: TextStyle(color: p.textPrimary)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setPasswordDialog();
                  },
                ),
              if (showPasswordOption &&
                  verificationMethod != kUsePermanentPassword) ...[
                ListTile(
                  leading: Icon(Icons.password_rounded, color: p.accent),
                  title:
                      Text('一次性密码长度', style: TextStyle(color: p.textPrimary)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setTemporaryPasswordLengthDialog(gFFI.dialogManager);
                  },
                ),
                SwitchListTile(
                  secondary: Icon(Icons.pin_outlined, color: p.accent),
                  title: Text('仅使用纯数字临时密码',
                      style: TextStyle(color: p.textPrimary)),
                  value: serverModel.allowNumericOneTimePassword,
                  onChanged: isOptionFixed(kOptionAllowNumericOneTimePassword)
                      ? null
                      : (_) {
                          Navigator.of(ctx).pop();
                          serverModel.switchAllowNumericOneTimePassword();
                          serverModel.updatePasswordModel();
                        },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = VioletTheme.palette(context);
    final showMenu = !bind.isDisableSettings() &&
        bind.mainGetBuildinOption(key: kOptionHideSecuritySetting) != 'Y';

    return ChangeNotifierProvider.value(
      value: gFFI.serverModel,
      child: Consumer<ServerModel>(
        builder: (context, serverModel, _) {
          return Scaffold(
            backgroundColor: p.background,
            appBar: AppBar(
              title: const Text('被控服务与权限'),
              actions: [
                if (showMenu)
                  IconButton(
                    tooltip: '安全与密码设置',
                    onPressed: () => _openSecurityMenu(serverModel),
                    icon: const Icon(Icons.more_horiz_rounded),
                  ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                children: [
                  _buildServiceHeroCard(p, serverModel),
                  const SizedBox(height: 16),
                  if (serverModel.isStart) ...[
                    _buildCredentialsCard(p, serverModel),
                    const SizedBox(height: 16),
                  ],
                  if (serverModel.clients.isNotEmpty) ...[
                    _buildClientsSection(p, serverModel),
                    const SizedBox(height: 16),
                  ],
                  _buildPermissionsCard(p, serverModel),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildServiceHeroCard(VioletPalette p, ServerModel model) {
    final running = model.isStart;
    final online = model.connectStatus > 0;
    final statusColor = !running
        ? p.statusOffline
        : online
            ? p.statusOnline
            : p.statusWarning;
    final statusTitle = !running
        ? '被控服务未运行'
        : online
            ? '被控服务已就绪'
            : model.connectStatus == 0
                ? '正在连接信令服务器…'
                : '信令服务器未连接';
    final statusSub = !running
        ? '开启后可允许其他设备通过 ID 与密码远程控制本机'
        : '其他设备现在可以通过下方 ID 与密码向本机发起连接';

    final hideStop = isAndroid &&
        bind.mainGetBuildinOption(key: kOptionHideStopService) == 'Y';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(VioletTheme.cardRadius + 2),
        border: Border.all(
          color: running ? statusColor.withOpacity(0.35) : p.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  running
                      ? Icons.screen_share_rounded
                      : Icons.stop_screen_share_outlined,
                  color: statusColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusTitle,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      statusSub,
                      style: TextStyle(color: p.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!running || !hideStop) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: running ? p.statusOffline : p.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: () => _toggleServiceWithCheck(model),
                icon: Icon(
                  running ? Icons.stop_rounded : Icons.play_arrow_rounded,
                  size: 20,
                ),
                label: Text(running ? '停止被控服务' : '启动被控服务'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCredentialsCard(VioletPalette p, ServerModel model) {
    final rawId = model.serverId.value.text.trim();
    final showOneTime = model.approveMode != 'click' &&
        model.verificationMethod != kUsePermanentPassword;
    final rawPasswd = model.serverPasswd.value.text.trim();
    final approveMode = model.approveMode;
    final approveFixed = isOptionFixed(kOptionApproveMode);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
        border: Border.all(color: p.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '连接凭证',
            style: TextStyle(
              color: p.textMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('本机 ID',
                        style: TextStyle(color: p.textMuted, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(
                      rawId.isEmpty ? '获取中…' : formatID(rawId),
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: '复制 ID',
                onPressed: () => _copy('本机 ID', formatID(rawId)),
                icon: Icon(Icons.copy_rounded, color: p.textPrimary, size: 20),
              ),
            ],
          ),
          Divider(height: 22, color: p.borderSubtle),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('一次性临时密码',
                        style: TextStyle(color: p.textMuted, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(
                      !showOneTime
                          ? '已关闭临时密码'
                          : _hidePassword
                              ? '••••••'
                              : rawPasswd,
                      style: TextStyle(
                        color: showOneTime ? p.textPrimary : p.textMuted,
                        fontSize: showOneTime ? 20 : 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: showOneTime ? 1.5 : 0,
                      ),
                    ),
                  ],
                ),
              ),
              if (showOneTime) ...[
                IconButton(
                  tooltip: _hidePassword ? '显示密码' : '隐藏密码',
                  onPressed: () =>
                      setState(() => _hidePassword = !_hidePassword),
                  icon: Icon(
                    _hidePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: p.textMuted,
                    size: 20,
                  ),
                ),
                IconButton(
                  tooltip: '刷新临时密码',
                  onPressed: () => bind.mainUpdateTemporaryPassword(),
                  icon: Icon(Icons.refresh_rounded, color: p.textMuted, size: 20),
                ),
                IconButton(
                  tooltip: '复制临时密码',
                  onPressed: () => _copy('临时密码', rawPasswd),
                  icon: Icon(Icons.copy_rounded, color: p.textPrimary, size: 20),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Text('连入验证方式',
              style: TextStyle(color: p.textMuted, fontSize: 12)),
          const SizedBox(height: 8),
          Row(
            children: [
              _ApprovePill(
                label: '密码验证',
                selected: approveMode == 'password',
                enabled: !approveFixed,
                palette: p,
                onTap: () => model.setApproveMode('password'),
              ),
              const SizedBox(width: 8),
              _ApprovePill(
                label: '手动同意',
                selected: approveMode == 'click',
                enabled: !approveFixed,
                palette: p,
                onTap: () => model.setApproveMode('click'),
              ),
              const SizedBox(width: 8),
              _ApprovePill(
                label: '两者均可',
                selected: approveMode != 'password' && approveMode != 'click',
                enabled: !approveFixed,
                palette: p,
                onTap: () => model.setApproveMode(defaultOptionApproveMode),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClientsSection(VioletPalette p, ServerModel model) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            '当前连入会话 (${model.clients.length})',
            style: TextStyle(
              color: p.textMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        for (final client in model.clients)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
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
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: p.accentSoft,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        client.isFileTransfer
                            ? Icons.folder_outlined
                            : Icons.devices_rounded,
                        color: p.accent,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            client.name.isEmpty ? client.peerId : client.name,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'ID: ${formatID(client.peerId)} · ${client.isFileTransfer ? "文件传输" : "屏幕共享"}',
                            style: TextStyle(color: p.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    if (!client.isFileTransfer && client.authorized)
                      IconButton(
                        tooltip: '打开聊天',
                        onPressed: () {
                          gFFI.chatModel.changeCurrentKey(
                            MessageKey(client.peerId, client.id),
                          );
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const VioletChatPage(),
                            ),
                          );
                        },
                        icon: Icon(Icons.chat_bubble_outline_rounded,
                            color: p.accent, size: 20),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!client.authorized)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => model.sendLoginResponse(client, false),
                        child: const Text('拒绝'),
                      ),
                      if (model.approveMode != 'password') ...[
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: () =>
                              model.sendLoginResponse(client, true),
                          child: const Text('允许连入'),
                        ),
                      ],
                    ],
                  )
                else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (client.inVoiceCall) ...[
                        OutlinedButton.icon(
                          onPressed: () {
                            bind.cmCloseVoiceCall(id: client.id);
                            gFFI.invokeMethod('cancel_notification', client.id);
                          },
                          icon: const Icon(Icons.call_end_rounded, size: 17),
                          label: const Text('挂断语音'),
                        ),
                        const SizedBox(width: 8),
                      ],
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: p.statusOffline,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          bind.cmCloseConnection(connId: client.id);
                          gFFI.invokeMethod('cancel_notification', client.id);
                        },
                        icon: const Icon(Icons.close_rounded, size: 17),
                        label: const Text('断开连接'),
                      ),
                    ],
                  ),
                if (client.incomingVoiceCall && !client.inVoiceCall) ...[
                  Divider(height: 20, color: p.borderSubtle),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '对方发起了语音通话请求',
                          style: TextStyle(color: p.textPrimary, fontSize: 13),
                        ),
                      ),
                      TextButton(
                        onPressed: () => model.handleVoiceCall(client, false),
                        child: const Text('拒绝'),
                      ),
                      if (model.approveMode != 'password')
                        ElevatedButton(
                          onPressed: () => model.handleVoiceCall(client, true),
                          child: const Text('接听'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPermissionsCard(VioletPalette p, ServerModel model) {
    final hasAudioPermission = androidVersion >= 30;
    final hideStopService = isAndroid &&
        bind.mainGetBuildinOption(key: kOptionHideStopService) == 'Y';
    final allowPermChangeInAcceptWindow = option2bool(
      kOptionEnablePermChangeInAcceptWindow,
      bind.mainGetBuildinOption(key: kOptionEnablePermChangeInAcceptWindow),
    );
    final locked = isAndroid &&
        model.clients.any((c) => !c.disconnected) &&
        !allowPermChangeInAcceptWindow;
    final showFolderOption = isAndroid &&
        !bind.isDisableSettings() &&
        !bind.isOutgoingOnly() &&
        bind.mainGetBuildinOption(key: kOptionHideSecuritySetting) != 'Y';

    final rows = <Widget>[
      if (!hideStopService || !model.mediaOk)
        _PermissionSwitchRow(
          icon: Icons.cast_connected_rounded,
          title: '屏幕画面捕获',
          subtitle: '授权系统录屏以共享画面',
          value: model.mediaOk,
          enabled: true,
          palette: p,
          onToggle: () => _toggleServiceWithCheck(model),
        ),
      _PermissionSwitchRow(
        icon: Icons.touch_app_rounded,
        title: '远程输入控制（无障碍）',
        subtitle: '允许远端模拟点击与滑动',
        value: model.inputOk,
        enabled: true,
        palette: p,
        onToggle: model.toggleInput,
      ),
      _PermissionSwitchRow(
        icon: Icons.folder_shared_outlined,
        title: '文件传输访问',
        subtitle: '允许远端读写已授权共享目录',
        value: model.fileOk,
        enabled: !locked,
        palette: p,
        onToggle: model.toggleFile,
      ),
      if (showFolderOption)
        InkWell(
          onTap: locked ? null : _selectTransferFolder,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(60, 11, 16, 11),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '更改文件传输共享目录',
                    style: TextStyle(
                      color: locked ? p.textMuted : p.accentHover,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: p.textMuted, size: 18),
              ],
            ),
          ),
        ),
      if (hasAudioPermission)
        _PermissionSwitchRow(
          icon: Icons.graphic_eq_rounded,
          title: '系统音频捕获',
          subtitle: 'Android 11+ 支持同步传输内部音频',
          value: model.audioOk,
          enabled: !locked,
          palette: p,
          onToggle: model.toggleAudio,
        ),
      _PermissionSwitchRow(
        icon: Icons.content_paste_go_rounded,
        title: '剪贴板同步',
        subtitle: '双向共享文字复制内容',
        value: model.clipboardOk,
        enabled: !locked,
        palette: p,
        onToggle: model.toggleClipboard,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            '系统权限配置',
            style: TextStyle(
              color: p.textMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
            border: Border.all(color: p.borderSubtle),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                rows[i],
                if (i < rows.length - 1)
                  Divider(
                    height: 1,
                    indent: 58,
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
}

class _ApprovePill extends StatelessWidget {
  const _ApprovePill({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VioletPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? palette.accentSoft : palette.surfaceElevated,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected
                  ? palette.accent.withOpacity(0.8)
                  : palette.borderSubtle,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? palette.accent : palette.textMuted,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionSwitchRow extends StatelessWidget {
  const _PermissionSwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.enabled,
    required this.palette,
    required this.onToggle,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final bool enabled;
  final VioletPalette palette;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onToggle : null,
      borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: value
                    ? palette.statusOnline.withOpacity(0.15)
                    : palette.accentSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 18,
                color: value ? palette.statusOnline : palette.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: enabled ? palette.textPrimary : palette.textMuted,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: palette.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: enabled ? (_) => onToggle() : null,
            ),
          ],
        ),
      ),
    );
  }
}
