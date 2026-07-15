import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';

/// 流式响应的一个片段，包含内容和思考过程
class StreamChunk {
  final String content;
  final String? reasoningContent;

  StreamChunk({required this.content, this.reasoningContent});
}

class ApiService {
  String baseUrl;
  String apiKey;
  String model;
  double temperature;
  int maxTokens;

  final Dio _dio;
  CancelToken? _cancelToken;

  ApiService({
    this.baseUrl = 'https://api.openai.com/v1',
    this.apiKey = '',
    this.model = 'gpt-3.5-turbo',
    this.temperature = 0.7,
    this.maxTokens = 2048,
  }) : _dio = Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 30),
            receiveTimeout: const Duration(seconds: 60),
          ),
        );

  /// 取消当前正在进行的请求
  void cancelRequest() {
    _cancelToken?.cancel('用户取消了请求');
    _cancelToken = null;
  }

  /// Update API configuration
  void updateConfig({
    String? baseUrl,
    String? apiKey,
    String? model,
    double? temperature,
    int? maxTokens,
  }) {
    if (baseUrl != null) this.baseUrl = baseUrl;
    if (apiKey != null) this.apiKey = apiKey;
    if (model != null) this.model = model;
    if (temperature != null) this.temperature = temperature;
    if (maxTokens != null) this.maxTokens = maxTokens;
  }

  /// Send a chat completion request (non-streaming)
  Future<String> sendMessage(List<Map<String, String>> messages) async {
    final url =
        '${baseUrl.replaceAll(RegExp(r'/+$'), '')}/chat/completions';

    final response = await _dio.post(
      url,
      data: {
        'model': model,
        'messages': messages,
        'temperature': temperature,
        'max_tokens': maxTokens,
        'stream': false,
      },
      options: Options(
        headers: _buildHeaders(),
      ),
    );

    final choices = response.data['choices'] as List;
    if (choices.isEmpty) throw Exception('API 返回空响应');

    return choices[0]['message']['content'] as String;
  }

  /// Send a chat completion request with streaming
  Stream<StreamChunk> sendMessageStream(List<Map<String, String>> messages) async* {
    final url =
        '${baseUrl.replaceAll(RegExp(r'/+$'), '')}/chat/completions';

    // 创建新的取消令牌
    _cancelToken = CancelToken();

    try {
      final response = await _dio.post<ResponseBody>(
        url,
        data: {
          'model': model,
          'messages': messages,
          'temperature': temperature,
          'max_tokens': maxTokens,
          'stream': true,
        },
        options: Options(
          headers: _buildHeaders(),
          responseType: ResponseType.stream,
        ),
        cancelToken: _cancelToken,
      );

      // Convert ResponseBody byte stream to lines
      final lineStream = response.data!.stream
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      await for (final line in lineStream) {
        if (line.startsWith('data: ')) {
          final data = line.substring(6).trim();
          if (data == '[DONE]') return;
          if (data.isEmpty) continue;
          try {
            final json = jsonDecode(data) as Map<String, dynamic>;
            final choices = json['choices'] as List?;
            if (choices != null && choices.isNotEmpty) {
              final delta = choices[0]['delta'] as Map?;
              if (delta != null) {
                final content = delta['content'] as String? ?? '';
                final reasoningContent = delta['reasoning_content'] as String?;
                if (content.isNotEmpty || reasoningContent != null) {
                  yield StreamChunk(
                    content: content,
                    reasoningContent: reasoningContent,
                  );
                }
              }
            }
          } catch (_) {
            // Skip malformed JSON chunks
          }
        }
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) {
        // 用户取消了请求，静默结束流
        return;
      }
      throw Exception('流式请求失败: $e');
    } catch (e) {
      throw Exception('流式请求失败: $e');
    } finally {
      _cancelToken = null;
    }
  }

  Map<String, String> _buildHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };
    if (apiKey.isNotEmpty) {
      headers['Authorization'] = 'Bearer $apiKey';
    }
    return headers;
  }

  /// Validate API connection by sending a minimal request
  Future<bool> validateConnection() async {
    try {
      final url =
          '${baseUrl.replaceAll(RegExp(r'/+$'), '')}/chat/completions';
      await _dio.post(
        url,
        data: {
          'model': model,
          'messages': [
            {'role': 'user', 'content': 'Hi'}
          ],
          'max_tokens': 5,
          'stream': false,
        },
        options: Options(headers: _buildHeaders()),
      );
      return true;
    } catch (e) {
      return false;
    }
  }
}
