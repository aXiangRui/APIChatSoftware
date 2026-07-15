import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../providers/conversation_provider.dart';
import '../widgets/message_bubble.dart';
import 'reader_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

class ChatScreen extends StatefulWidget {
  final String? conversationId;

  const ChatScreen({super.key, this.conversationId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  bool _hasInitialized = false;
  bool _showToTop = false;   // 不在顶部 → 显示 "回顶部"
  bool _showToBottom = false; // 不在底部 → 显示 "回底部"

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_hasInitialized) {
        _hasInitialized = true;
        _initializeConversation();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && context.mounted) {
      // 切到后台时自动取消正在进行的生成
      final provider = context.read<ConversationProvider>();
      if (provider.isGenerating) {
        provider.cancelGeneration();
      }
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    final threshold = 100.0;
    final atTop = current <= threshold;
    final atBottom = current >= max - threshold;

    final needToTop = !atTop;
    final needToBottom = messagesCount > 0 && !atBottom;

    if (needToTop != _showToTop || needToBottom != _showToBottom) {
      setState(() {
        _showToTop = needToTop;
        _showToBottom = needToBottom;
      });
    }
  }

  int get messagesCount =>
      context.read<ConversationProvider>().currentMessages.length;

  Future<void> _initializeConversation() async {
    final provider = context.read<ConversationProvider>();
    if (widget.conversationId != null) {
      await provider.loadConversation(widget.conversationId!);
    } else if (provider.currentConversation == null) {
      // 优先加载最近的历史对话，而不是每次都新建
      await provider.loadConversations();
      if (provider.conversations.isNotEmpty) {
        await provider.loadConversation(provider.conversations.first.id);
      } else {
        await provider.createNewConversation();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.removeListener(_onScroll);
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    _textController.clear();
    context.read<ConversationProvider>().sendMessage(text);

    // Scroll to bottom after a short delay
    Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _exportToWord() async {
    final provider = context.read<ConversationProvider>();
    final id = provider.currentConversationId;
    if (id == null) return;

    try {
      final path = await provider.exportConversation(id);
      if (!mounted) return;

      final result = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('导出成功'),
          content: Text('文档已保存到:\n$path'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'close'),
              child: const Text('关闭'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'share'),
              child: const Text('分享'),
            ),
          ],
        ),
      );

      if (result == 'share') {
        await Share.shareXFiles([XFile(path)], text: '对话导出');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导出失败: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ConversationProvider>(
      builder: (context, provider, _) {
        final isGenerating = provider.isGenerating;
        final messages = provider.currentMessages;

        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            centerTitle: false,
            title: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.history),
                    iconSize: 20,
                    tooltip: '历史记录',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const HistoryScreen(),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings),
                    iconSize: 20,
                    tooltip: '设置',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SettingsScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 4),
                  Text(
                    provider.currentConversation?.title ?? '新对话',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            actions: [
              if (messages.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.chrome_reader_mode_outlined),
                  tooltip: '阅读模式',
                  onPressed: () {
                    final conv = provider.currentConversation;
                    if (conv != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReaderScreen(conversation: conv),
                        ),
                      );
                    }
                  },
                ),
              if (messages.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.description_outlined),
                  tooltip: '导出为 Word',
                  onPressed: _exportToWord,
                ),
              IconButton(
                icon: const Icon(Icons.add),
                tooltip: '新对话',
                onPressed: () {
                  if (provider.isGenerating) {
                    provider.cancelGeneration();
                  }
                  provider.createNewConversation();
                },
              ),
            ],
          ),
          body: Column(
            children: [
              // Messages list
              Expanded(
                child: provider.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : messages.isEmpty
                        ? _buildEmptyState()
                        : Stack(
                        children: [
                          ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.only(top: 8, bottom: 8),
                            itemCount: messages.length,
                            itemBuilder: (context, index) {
                              final msg = messages[index];
                              final isLastAiGenerating = isGenerating &&
                                  index == messages.length - 1 &&
                                  msg.role == 'assistant' &&
                                  msg.content.isEmpty;
                              return MessageBubble(
                                message: msg,
                                showTime: true,
                                isLoading: isLastAiGenerating,
                                onLongPress: msg.role == 'assistant' && msg.content.isNotEmpty
                                    ? () => _showMessageActions(context, msg.content)
                                    : null,
                              );
                            },
                          ),
                          // 浮动按钮
                          if (_showToTop)
                            Positioned(
                              top: 8,
                              right: 12,
                              child: _buildJumpButton(
                                icon: Icons.keyboard_arrow_up,
                                label: '顶部',
                                onTap: () => _scrollController.animateTo(
                                  0,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeOut,
                                ),
                              ),
                            ),
                          if (_showToBottom)
                            Positioned(
                              bottom: 8,
                              right: 12,
                              child: _buildJumpButton(
                                icon: Icons.keyboard_arrow_down,
                                label: '底部',
                                onTap: () => _scrollToBottom(),
                              ),
                            ),
                        ],
                      ),
              ),
              // Input area
              _buildInputArea(isGenerating, provider),
            ],
          ),
        );
      },
    );
  }

  /// 浮动跳转按钮
  Widget _buildJumpButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      elevation: 3,
      shadowColor: Colors.grey.withValues(alpha: 0.3),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withValues(alpha: 0.2),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: const Color(0xFF5B9BD5)),
              const SizedBox(width: 4),
              Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF5B9BD5))),
            ],
          ),
        ),
      ),
    );
  }

  /// 长按 AI 消息弹出操作菜单
  void _showMessageActions(BuildContext context, String content) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply, color: Color(0xFF5B9BD5)),
              title: const Text('追问此回答'),
              subtitle: const Text('针对这条回复继续提问'),
              onTap: () {
                Navigator.pop(ctx);
                _textController.text = '关于「${content.length > 40 ? '${content.substring(0, 40)}...' : content}」';
                _textController.selection = TextSelection.fromPosition(
                  TextPosition(offset: _textController.text.length),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy, color: Color(0xFF5B9BD5)),
              title: const Text('复制内容'),
              onTap: () {
                Navigator.pop(ctx);
                // Copy to clipboard
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 64,
            color: const Color(0xFF5B9BD5).withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            '开始一段新对话',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.6),
                ),
          ),
          const SizedBox(height: 8),
          Text(
            '输入你的问题，AI 将为你解答',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.4),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputArea(bool isGenerating, ConversationProvider provider) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      color: const Color(0xFFF0F2F5),
      child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withValues(alpha: 0.2),
                blurRadius: 10,
                offset: const Offset(0, 2),
                spreadRadius: 0,
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _textController,
                  enabled: !isGenerating,
                  maxLines: 4,
                  minLines: 1,
                  textInputAction: TextInputAction.send,
                  onSubmitted: isGenerating ? null : (_) => _sendMessage(),
                  decoration: InputDecoration(
                    hintText: '输入消息...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: IconButton(
                  icon: Icon(
                    isGenerating ? Icons.stop : Icons.send,
                    color: Colors.white,
                  ),
                  onPressed: isGenerating
                      ? () => provider.cancelGeneration()
                      : _sendMessage,
                  tooltip: isGenerating ? '停止生成' : '发送',
                  style: IconButton.styleFrom(
                    backgroundColor: isGenerating
                        ? Theme.of(context).colorScheme.error
                        : const Color(0xFF9CDCFE),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
