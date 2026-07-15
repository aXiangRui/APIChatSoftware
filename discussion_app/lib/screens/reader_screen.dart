import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/conversation.dart';
import '../providers/conversation_provider.dart';

/// 阅读模式 — 像读小说一样全屏沉浸阅读
class ReaderScreen extends StatefulWidget {
  final Conversation conversation;

  const ReaderScreen({super.key, required this.conversation});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final Conversation _conversation;
  final _scrollController = ScrollController();
  bool _showUI = false; // 点按切换 UI 显示
  double _fontSize = 18.0;
  ReadingTheme _theme = ReadingTheme.paper;

  @override
  void initState() {
    super.initState();
    _conversation = widget.conversation;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _toggleUI() => setState(() => _showUI = !_showUI);

  void _changeFontSize(double delta) {
    setState(() {
      _fontSize = (_fontSize + delta).clamp(14.0, 28.0);
    });
  }

  void _cycleTheme() {
    setState(() {
      _theme = ReadingTheme.values[
          (_theme.index + 1) % ReadingTheme.values.length];
    });
  }

  Color get _bgColor {
    switch (_theme) {
      case ReadingTheme.paper:
        return const Color(0xFFF5F0E8); // 暖黄纸
      case ReadingTheme.dark:
        return const Color(0xFF1A1A2E); // 深蓝黑
      case ReadingTheme.green:
        return const Color(0xFFC7EDCC); // 护眼绿
    }
  }

  Color get _textColor {
    switch (_theme) {
      case ReadingTheme.paper:
        return const Color(0xFF3C2415); // 深棕色
      case ReadingTheme.dark:
        return const Color(0xFFE0E0E0); // 浅灰
      case ReadingTheme.green:
        return const Color(0xFF1A3A2A); // 深绿
    }
  }

  Color get _userColor {
    switch (_theme) {
      case ReadingTheme.paper:
        return const Color(0xFF8B5E3C); // 棕褐色
      case ReadingTheme.dark:
        return const Color(0xFF88B0D0); // 淡蓝
      case ReadingTheme.green:
        return const Color(0xFF2D6A4F); // 墨绿
    }
  }

  Color get _dividerColor {
    return _textColor.withValues(alpha: 0.15);
  }

  @override
  Widget build(BuildContext context) {
    final messages = _conversation.messages;
    final totalMsgs = messages.length;

    return GestureDetector(
      onTap: _toggleUI,
      child: Scaffold(
        backgroundColor: _bgColor,
        body: Stack(
          children: [
            // === 正文区域 ===
            SafeArea(
              child: Column(
                children: [
                  // 顶部留白
                  const SizedBox(height: 16),
                  // 标题
                  if (!_showUI)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        _conversation.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: _fontSize * 0.85,
                          color: _textColor.withValues(alpha: 0.5),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  // 消息正文
                  Expanded(
                    child: messages.isEmpty
                        ? Center(
                            child: Text(
                              '暂无内容',
                              style: TextStyle(
                                fontSize: _fontSize,
                                color: _textColor.withValues(alpha: 0.4),
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: _showUI ? 16 : 8,
                            ),
                            itemCount: messages.length,
                            itemBuilder: (context, index) {
                              final msg = messages[index];
                              final isUser = msg.role == 'user';
                              final timeStr =
                                  DateFormat('MM/dd HH:mm').format(msg.timestamp);

                              return _buildMessageContent(
                                msg.content,
                                isUser,
                                timeStr,
                              );
                            },
                          ),
                  ),
                  // 底部留白
                  if (!_showUI)
                    SizedBox(
                      height: MediaQuery.of(context).padding.bottom + 40,
                    ),
                ],
              ),
            ),

            // === 顶部操作栏（点按显示）===
            if (_showUI)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _buildTopBar(context),
              ),

            // === 底部工具栏（点按显示）===
            if (_showUI)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: _buildBottomBar(totalMsgs),
              ),
          ],
        ),
      ),
    );
  }

  /// 构建单条消息内容（小说排版风格）
  Widget _buildMessageContent(
      String content, bool isUser, String timeStr) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          // 用户标签 / AI 标签
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: (isUser ? _userColor : _textColor)
                  .withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              isUser ? '我  ·  $timeStr' : 'AI  ·  $timeStr',
              style: TextStyle(
                fontSize: _fontSize * 0.55,
                color: isUser ? _userColor : _textColor,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.5,
              ),
            ),
          ),
          // 消息正文（AI 渲染 Markdown，用户保持纯文本）
          isUser
              ? SelectableText(
                  content,
                  style: TextStyle(
                    fontSize: _fontSize,
                    color: _textColor,
                    height: 1.8,
                    letterSpacing: 0.3,
                  ),
                )
              : MarkdownBody(
                  data: content,
                  selectable: true,
                  styleSheet: MarkdownStyleSheet(
                    p: TextStyle(
                      fontSize: _fontSize,
                      color: _textColor,
                      height: 1.8,
                      letterSpacing: 0.3,
                    ),
                    h1: TextStyle(
                      fontSize: _fontSize * 1.4,
                      color: _textColor,
                      fontWeight: FontWeight.bold,
                      height: 1.6,
                    ),
                    h2: TextStyle(
                      fontSize: _fontSize * 1.2,
                      color: _textColor,
                      fontWeight: FontWeight.bold,
                      height: 1.6,
                    ),
                    h3: TextStyle(
                      fontSize: _fontSize * 1.1,
                      color: _textColor,
                      fontWeight: FontWeight.w600,
                      height: 1.6,
                    ),
                    code: TextStyle(
                      fontSize: _fontSize * 0.85,
                      fontFamily: 'monospace',
                      color: _textColor,
                      backgroundColor:
                          _textColor.withValues(alpha: 0.08),
                    ),
                    codeblockDecoration: BoxDecoration(
                      color: _textColor.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    blockquoteDecoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: _userColor.withValues(alpha: 0.5),
                          width: 3,
                        ),
                      ),
                    ),
                    listBullet: TextStyle(
                      fontSize: _fontSize,
                      color: _textColor,
                    ),
                    horizontalRuleDecoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: _dividerColor,
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  /// 顶部栏
  Widget _buildTopBar(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 4,
        left: 4,
        right: 4,
        bottom: 8,
      ),
      decoration: BoxDecoration(
        color: _bgColor.withValues(alpha: 0.97),
        border: Border(
          bottom: BorderSide(color: _dividerColor),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back, color: _textColor),
            onPressed: () => Navigator.pop(context),
          ),
          Expanded(
            child: Text(
              _conversation.title,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                color: _textColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.description_outlined, color: _textColor),
            tooltip: '导出为 Word',
            onPressed: () async {
              try {
                final path = await context
                    .read<ConversationProvider>()
                    .exportConversation(_conversation.id);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('导出成功: $path')),
                );
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('导出失败: $e')),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  /// 底部工具栏
  Widget _buildBottomBar(int totalMsgs) {
    // 当前阅读进度
    final progress = _scrollController.hasClients
        ? (_scrollController.position.pixels /
                _scrollController.position.maxScrollExtent)
            .clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 16),
      decoration: BoxDecoration(
        color: _bgColor.withValues(alpha: 0.97),
        border: Border(
          top: BorderSide(color: _dividerColor),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 进度条
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: _dividerColor,
              valueColor: AlwaysStoppedAnimation<Color>(
                _textColor.withValues(alpha: 0.5),
              ),
              minHeight: 3,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // 缩小字号
              _toolButton(
                Icons.text_decrease,
                '小字',
                () => _changeFontSize(-2),
              ),
              // 主题切换
              _toolButton(
                Icons.palette_outlined,
                _theme == ReadingTheme.paper
                    ? '暖黄'
                    : _theme == ReadingTheme.dark
                        ? '深色'
                        : '护眼',
                _cycleTheme,
              ),
              // 显示消息数
              Text(
                '$totalMsgs 条',
                style: TextStyle(
                  fontSize: 12,
                  color: _textColor.withValues(alpha: 0.5),
                ),
              ),
              // 加大字号
              _toolButton(
                Icons.text_increase,
                '大字',
                () => _changeFontSize(2),
              ),
              // 返回顶部
              _toolButton(
                Icons.keyboard_arrow_up,
                '顶部',
                () => _scrollController.animateTo(
                  0,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                ),
              ),
            ],
          ),
          // 当前字号
          Text(
            '字号 $_fontSize',
            style: TextStyle(
              fontSize: 11,
              color: _textColor.withValues(alpha: 0.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolButton(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _textColor.withValues(alpha: 0.7), size: 22),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: _textColor.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

enum ReadingTheme { paper, dark, green }
