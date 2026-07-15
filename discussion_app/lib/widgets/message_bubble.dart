import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../models/message.dart';

class MessageBubble extends StatefulWidget {
  final Message message;
  final bool showTime;
  final bool isLoading; // AI 回复加载中（显示转圈）
  final VoidCallback? onLongPress; // 长按事件（用于追问）

  const MessageBubble({
    super.key,
    required this.message,
    this.showTime = false,
    this.isLoading = false,
    this.onLongPress,
  });

  @override
  State<MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<MessageBubble> {
  bool _showReasoning = false;

  @override
  Widget build(BuildContext context) {
    final isUser = widget.message.role == 'user';
    final hasReasoning = widget.message.reasoningContent != null &&
        widget.message.reasoningContent!.isNotEmpty;
    final showLoading = widget.isLoading && widget.message.content.isEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) _buildAvatar(Icons.auto_awesome, Colors.blue, context),
          Flexible(
            child: GestureDetector(
              onLongPress: (!isUser && widget.onLongPress != null)
                  ? widget.onLongPress
                  : null,
              child: Container(
              margin: EdgeInsets.only(
                left: isUser ? 48 : 12,
                right: isUser ? 12 : 48,
                top: 4,
              ),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
              decoration: BoxDecoration(
                color: isUser
                    ? const Color(0xFF9CDCFE)
                    : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 思考过程（reasoning_content）
                  if (hasReasoning) ...[
                    GestureDetector(
                      onTap: () =>
                          setState(() => _showReasoning = !_showReasoning),
                      child: Row(
                        children: [
                          Icon(
                            _showReasoning
                                ? Icons.unfold_less
                                : Icons.unfold_more,
                            size: 14,
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.6),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _showReasoning ? '收起思考过程' : '展开思考过程',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withValues(alpha: 0.6),
                                ),
                          ),
                        ],
                      ),
                    ),
                    if (_showReasoning)
                      Container(
                        margin: const EdgeInsets.only(top: 6, bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerLow,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Theme.of(context)
                                .colorScheme
                                .outlineVariant
                                .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          widget.message.reasoningContent!,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.6),
                                    fontStyle: FontStyle.italic,
                                    height: 1.4,
                                  ),
                        ),
                      ),
                  ],
                  // 加载中动画（AI 气泡内显示）
                  if (showLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Color(0xFF9CDCFE),
                        ),
                      ),
                    ),
                  // 主要内容（AI 渲染 Markdown，用户保持纯文本，全部可复制）
                  if (widget.message.content.isNotEmpty)
                    isUser
                        ? SelectableText(
                            widget.message.content,
                            style: Theme.of(context)
                                .textTheme
                                .bodyLarge
                                ?.copyWith(
                                  height: 1.5,
                                  color: Colors.black87,
                                ),
                          )
                        : SelectionArea(
                            child: MarkdownBody(
                              data: widget.message.content,
                              styleSheet: MarkdownStyleSheet(
                                p: const TextStyle(
                                  fontSize: 16,
                                  color: Colors.black87,
                                  height: 1.5,
                                ),
                                h1: const TextStyle(
                                  fontSize: 22,
                                  color: Colors.black87,
                                  fontWeight: FontWeight.bold,
                                ),
                                h2: const TextStyle(
                                  fontSize: 19,
                                  color: Colors.black87,
                                  fontWeight: FontWeight.bold,
                                ),
                                h3: const TextStyle(
                                  fontSize: 17,
                                  color: Colors.black87,
                                  fontWeight: FontWeight.w600,
                                ),
                                code: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                  color: Colors.black87,
                                  backgroundColor: Color(0xFFF0F2F5),
                                ),
                                codeblockDecoration: const BoxDecoration(
                                  color: Color(0xFFF0F2F5),
                                  borderRadius: BorderRadius.all(Radius.circular(8)),
                                ),
                                blockquoteDecoration: BoxDecoration(
                                  border: Border(
                                    left: BorderSide(
                                      color: const Color(0xFF9CDCFE).withValues(alpha: 0.5),
                                      width: 3,
                                    ),
                                  ),
                                ),
                                listBullet: const TextStyle(
                                  fontSize: 16,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ),
                  if (widget.showTime)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _formatTime(widget.message.timestamp),
                        style:
                            Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withValues(alpha: 0.5),
                                  fontSize: 10,
                                ),
                        textAlign: TextAlign.right,
                      ),
                    ),
                ],
              ),
            ),
          ),
          ),
          if (isUser) _buildAvatar(Icons.person, Colors.green, context),
        ],
      ),
    );
  }

  Widget _buildAvatar(IconData icon, Color color, BuildContext context) {
    return CircleAvatar(
      radius: 16,
      backgroundColor: color.withValues(alpha: 0.2),
      child: Icon(icon, color: color, size: 18),
    );
  }

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
