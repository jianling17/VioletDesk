import 'package:dash_chat_2/dash_chat_2.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/chat_model.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:provider/provider.dart';

class VioletChatPage extends StatefulWidget {
  const VioletChatPage({super.key, this.chatModel});

  final ChatModel? chatModel;

  @override
  State<VioletChatPage> createState() => _VioletChatPageState();
}

class _VioletChatPageState extends State<VioletChatPage> {
  final TextEditingController _inputController = TextEditingController();
  late final ChatModel _chatModel;

  @override
  void initState() {
    super.initState();
    _chatModel = widget.chatModel ?? gFFI.chatModel;
    _chatModel.mobileClearClientUnread(_chatModel.currentKey.connId);
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _send() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _chatModel.send(
      ChatMessage(
        text: text,
        user: _chatModel.me,
        createdAt: DateTime.now(),
      ),
    );
    _inputController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = VioletTheme.palette(context);

    return ChangeNotifierProvider.value(
      value: _chatModel,
      child: Consumer<ChatModel>(
        builder: (context, model, _) {
          final entries = model.messages.entries.toList();
          final currentKey = model.currentKey;
          final currentUser = model.currentUser;
          final messages =
              model.messages[currentKey]?.chatMessages ?? const <ChatMessage>[];
          final readOnly = currentKey.connId == ChatModel.clientModeID ||
              gFFI.serverModel.clients.every(
                (e) => e.id != currentKey.connId || currentUser == null,
              );

          return Scaffold(
            backgroundColor: p.background,
            appBar: AppBar(
              title: Text(
                currentUser == null
                    ? '会话消息'
                    : '${currentUser.firstName ?? ""} ${currentUser.id}'.trim(),
              ),
              actions: [
                if (entries.length > 1)
                  PopupMenuButton<MessageKey>(
                    tooltip: '切换会话',
                    icon: const Icon(Icons.forum_outlined),
                    onSelected: (key) => model.changeCurrentKey(key),
                    itemBuilder: (_) => [
                      for (final entry in entries)
                        PopupMenuItem<MessageKey>(
                          value: entry.key,
                          child: Row(
                            children: [
                              Icon(
                                entry.key.isOut
                                    ? Icons.call_made_rounded
                                    : Icons.call_received_rounded,
                                size: 17,
                                color: p.accent,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${entry.value.chatUser.firstName ?? ""} ${entry.value.chatUser.id}'
                                    .trim(),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: Column(
                children: [
                  Expanded(
                    child: messages.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 44,
                                  color: p.textMuted.withOpacity(0.45),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  '建立远程会话后可在此收发文字消息',
                                  style: TextStyle(
                                    color: p.textMuted,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            reverse: true,
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                            itemCount: messages.length,
                            itemBuilder: (context, index) {
                              final msg = messages[index];
                              final isMe = msg.user.id == model.me.id;
                              return Align(
                                alignment: isMe
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.of(context).size.width *
                                            0.76,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    gradient: isMe ? p.accentGradient : null,
                                    color: isMe ? null : p.surface,
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(16),
                                      topRight: const Radius.circular(16),
                                      bottomLeft:
                                          Radius.circular(isMe ? 16 : 5),
                                      bottomRight:
                                          Radius.circular(isMe ? 5 : 16),
                                    ),
                                    border: isMe
                                        ? null
                                        : Border.all(color: p.borderSubtle),
                                  ),
                                  child: Text(
                                    msg.text,
                                    style: TextStyle(
                                      color: isMe ? Colors.white : p.textPrimary,
                                      fontSize: 14.5,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    decoration: BoxDecoration(
                      color: p.surface,
                      border: Border(
                        top: BorderSide(color: p.borderSubtle, width: 0.8),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _inputController,
                            enabled: !readOnly,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              hintText: readOnly ? '当前没有活跃远控会话' : '输入消息…',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        InkWell(
                          onTap: readOnly ? null : _send,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: readOnly ? null : p.accentGradient,
                              color: readOnly ? p.surfaceElevated : null,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.send_rounded,
                              size: 20,
                              color: readOnly ? p.textMuted : Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
