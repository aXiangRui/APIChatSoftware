class Message {
  final String id;
  final String role; // 'user' or 'assistant'
  String content;
  String? reasoningContent; // AI 思考过程（如 DeepSeek / Grok 的 reasoning）
  final DateTime timestamp;

  Message({
    required this.id,
    required this.role,
    required this.content,
    this.reasoningContent,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role,
        'content': content,
        if (reasoningContent != null) 'reasoningContent': reasoningContent,
        'timestamp': timestamp.toIso8601String(),
      };

  factory Message.fromJson(Map<String, dynamic> json) => Message(
        id: json['id'] as String,
        role: json['role'] as String,
        content: json['content'] as String,
        reasoningContent: json['reasoningContent'] as String?,
        timestamp: DateTime.parse(json['timestamp'] as String),
      );
}
