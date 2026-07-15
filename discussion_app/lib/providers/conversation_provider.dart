import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/conversation.dart';
import '../models/message.dart';
import '../services/api_service.dart';
import '../services/database_service.dart';
import '../services/docx_service.dart';
import 'settings_provider.dart';

class ConversationProvider extends ChangeNotifier {
  final ApiService _apiService;
  final DatabaseService _databaseService;
  SettingsProvider? _settingsProvider;
  final _uuid = const Uuid();

  // Current conversation state
  Conversation? _currentConversation;
  List<Conversation> _conversations = [];
  bool _isLoading = false;
  bool _isGenerating = false;

  // 流式超时看门狗：30 秒无数据自动取消
  Timer? _streamWatchdog;

  void _resetWatchdog() {
    _streamWatchdog?.cancel();
    _streamWatchdog = Timer(const Duration(seconds: 30), () {
      debugPrint('流式响应超时，自动取消');
      _apiService.cancelRequest();
    });
  }

  void _cancelWatchdog() {
    _streamWatchdog?.cancel();
    _streamWatchdog = null;
  }

  // Getters
  Conversation? get currentConversation => _currentConversation;
  List<Conversation> get conversations => _conversations;
  bool get isLoading => _isLoading;
  bool get isGenerating => _isGenerating;
  List<Message> get currentMessages =>
      _currentConversation?.messages ?? [];
  String? get currentConversationId => _currentConversation?.id;

  ConversationProvider({
    required ApiService apiService,
    required DatabaseService databaseService,
    SettingsProvider? settingsProvider,
  })  : _apiService = apiService,
        _databaseService = databaseService,
        _settingsProvider = settingsProvider;

  /// Bind settings provider (called after construction since providers may init in order)
  void bindSettings(SettingsProvider settingsProvider) {
    _settingsProvider = settingsProvider;
  }

  /// Load all conversations from database
  Future<void> loadConversations() async {
    _isLoading = true;
    notifyListeners();

    try {
      _conversations = await _databaseService.getAllConversations();
    } catch (e) {
      debugPrint('加载对话历史失败: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Create a new conversation
  Future<void> createNewConversation() async {
    final now = DateTime.now();
    final conv = Conversation(
      id: DatabaseService.generateId(),
      title: '新对话',
      messages: [],
      createdAt: now,
      updatedAt: now,
    );

    _currentConversation = conv;
    _conversations.insert(0, conv);
    await _databaseService.insertConversation(conv);
    notifyListeners();
  }

  /// Load a specific conversation
  Future<void> loadConversation(String id) async {
    // 先尝试从内存缓存中直接取（历史列表已加载过完整的 messages）
    final cached = _conversations.where((c) => c.id == id).firstOrNull;
    if (cached != null && cached.messages.isNotEmpty) {
      _currentConversation = cached;
      notifyListeners();
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final conv = await _databaseService.getConversation(id);
      if (conv != null) {
        _currentConversation = conv;
      } else {
        // DB 查不到，尝试从缓存恢复（即使 messages 为空也保留对话）
        if (cached != null) {
          _currentConversation = cached;
        }
      }
    } catch (e) {
      debugPrint('加载对话失败: $e');
      // 加载出错时，用缓存兜底
      if (cached != null) {
        _currentConversation = cached;
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Cancel the current generation
  void cancelGeneration() {
    if (!_isGenerating) return;
    _cancelWatchdog();
    _apiService.cancelRequest();
    // 注意：不在这里重置 _isGenerating 和保存 DB，
    // 由 sendMessage 的 finally 块统一处理，防止竞态
  }

  /// Send a user message and get AI response
  Future<void> sendMessage(String content) async {
    if (content.trim().isEmpty) return;
    if (_isGenerating) return; // 防止重复发送

    // Ensure we have a current conversation
    if (_currentConversation == null) {
      await createNewConversation();
    }

    // 记录当前对话 ID，防止异步过程中对话被切换
    final targetConvId = _currentConversation!.id;

    // Determine title from first message
    final isFirstMessage = _currentConversation!.messages.isEmpty;
    if (isFirstMessage) {
      _currentConversation!.title =
          content.length > 30 ? '${content.substring(0, 30)}...' : content;
    }

    // Add user message
    final userMsg = Message(
      id: _uuid.v4(),
      role: 'user',
      content: content,
      timestamp: DateTime.now(),
    );
    _currentConversation!.messages.add(userMsg);
    notifyListeners();

    // Prepare messages for API（前置写文系统提示词）
    final systemPrompt = _settingsProvider?.systemPrompt;
    final apiMessages = <Map<String, String>>[
      if (systemPrompt != null && systemPrompt.isNotEmpty)
        {'role': 'system', 'content': systemPrompt},
      ..._currentConversation!.messages
          .map((m) => {'role': m.role, 'content': m.content}),
    ];

    // Generate AI response
    _isGenerating = true;
    notifyListeners();

    try {
      // Create a placeholder for the assistant message
      final aiMsg = Message(
        id: _uuid.v4(),
        role: 'assistant',
        content: '',
        timestamp: DateTime.now(),
      );
      _currentConversation!.messages.add(aiMsg);
      notifyListeners();

      // Stream the response
      String fullResponse = '';
      String? fullReasoning;
      _resetWatchdog(); // 启动超时看门狗
      await for (final chunk
          in _apiService.sendMessageStream(apiMessages)) {
        _resetWatchdog(); // 每收到数据重置计时器
        fullResponse += chunk.content;
        if (chunk.reasoningContent != null) {
          fullReasoning =
              (fullReasoning ?? '') + chunk.reasoningContent!;
        }
        aiMsg.content = fullResponse;
        aiMsg.reasoningContent = fullReasoning;
        notifyListeners();
        // 主动让出事件循环，确保 UI 帧被渲染
        await Future.delayed(Duration.zero);
      }
      _cancelWatchdog();
    } catch (e) {
      // 流式失败 → 降级为非流式
      await _fallbackNonStreaming(apiMessages, targetConvId);
    } finally {
      // 确保只有目标对话没变时才保存
      await _finalizeGeneration(targetConvId);
    }
  }

  /// 流式失败后的降级处理（非流式请求）
  Future<void> _fallbackNonStreaming(
    List<Map<String, String>> apiMessages,
    String targetConvId,
  ) async {
    // 如果对话已被切换，不做任何操作
    if (_currentConversation?.id != targetConvId) return;

    try {
      // Remove the empty assistant message if it exists
      if (_currentConversation!.messages.last.content.isEmpty) {
        _currentConversation!.messages.removeLast();
        notifyListeners();
      }

      final response = await _apiService.sendMessage(apiMessages);
      if (_currentConversation?.id != targetConvId) return;

      final aiMsg = Message(
        id: _uuid.v4(),
        role: 'assistant',
        content: response,
        timestamp: DateTime.now(),
      );
      _currentConversation!.messages.add(aiMsg);
      notifyListeners();
    } catch (e2) {
      if (_currentConversation?.id != targetConvId) return;

      // Remove the placeholder if we added one
      if (_currentConversation!.messages.isNotEmpty &&
          _currentConversation!.messages.last.content.isEmpty) {
        _currentConversation!.messages.removeLast();
      }
      // Add error message
      final errorMsg = Message(
        id: _uuid.v4(),
        role: 'assistant',
        content: '请求失败: $e2\n\n请检查 API 配置是否正确。',
        timestamp: DateTime.now(),
      );
      _currentConversation!.messages.add(errorMsg);
      notifyListeners();
    }
  }

  /// 生成结束后的收尾工作：保存到数据库 + 重置生成状态
  Future<void> _finalizeGeneration(String targetConvId) async {
    if (_currentConversation?.id == targetConvId) {
      _currentConversation!.updatedAt = DateTime.now();
      await _databaseService.updateConversation(_currentConversation!);
    }
    _isGenerating = false;
    notifyListeners();
  }

  /// Delete a conversation
  Future<void> deleteConversation(String id) async {
    await _databaseService.deleteConversation(id);
    _conversations.removeWhere((c) => c.id == id);
    if (_currentConversation?.id == id) {
      _currentConversation = null;
    }
    notifyListeners();
  }

  /// Update conversation title
  Future<void> updateTitle(String id, String title) async {
    final conv = _conversations.where((c) => c.id == id).firstOrNull;
    if (conv != null) {
      conv.title = title;
      conv.updatedAt = DateTime.now();
      await _databaseService.updateConversation(conv);
      if (_currentConversation?.id == id) {
        _currentConversation = conv;
      }
      notifyListeners();
    }
  }

  /// Export conversation to Word
  Future<String> exportConversation(String id) async {
    final conv = await _databaseService.getConversation(id);
    if (conv == null) throw Exception('对话不存在');

    return await DocxService.exportToDocx(conv);
  }

  /// Retry last generation
  Future<void> retryLastMessage() async {
    if (_currentConversation == null) return;
    if (_currentConversation!.messages.length < 2) return;

    // Remove last AI message if it was an error
    if (_currentConversation!.messages.last.role == 'assistant') {
      _currentConversation!.messages.removeLast();
    }

    // Get the last user message and resend
    final lastUserMsg = _currentConversation!.messages.lastWhere(
      (m) => m.role == 'user',
    );
    if (lastUserMsg.content.isNotEmpty) {
      await sendMessage(lastUserMsg.content);
    }
  }
}

