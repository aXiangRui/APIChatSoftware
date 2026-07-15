import 'package:uuid/uuid.dart';

/// API 配置预设
class ApiPreset {
  final String id;
  String name;
  String baseUrl;
  String apiKey;
  String model;
  double temperature;
  int maxTokens;
  String systemPrompt;

  ApiPreset({
    String? id,
    this.name = '默认配置',
    this.baseUrl = 'https://api.openai.com/v1',
    this.apiKey = '',
    this.model = 'gpt-3.5-turbo',
    this.temperature = 0.7,
    this.maxTokens = 2048,
    this.systemPrompt = '你是一位专业的写作助手。请帮助用户进行各类写作任务，包括但不限于：文章创作、文案撰写、内容润色、大纲规划等。注重语言表达的质量、逻辑清晰度和文采。',
  }) : id = id ?? const Uuid().v4();

  /// 复制并修改部分字段
  ApiPreset copyWith({
    String? name,
    String? baseUrl,
    String? apiKey,
    String? model,
    double? temperature,
    int? maxTokens,
    String? systemPrompt,
  }) {
    return ApiPreset(
      id: id,
      name: name ?? this.name,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      temperature: temperature ?? this.temperature,
      maxTokens: maxTokens ?? this.maxTokens,
      systemPrompt: systemPrompt ?? this.systemPrompt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'model': model,
        'temperature': temperature,
        'maxTokens': maxTokens,
        'systemPrompt': systemPrompt,
      };

  factory ApiPreset.fromJson(Map<String, dynamic> json) => ApiPreset(
        id: json['id'] as String,
        name: json['name'] as String? ?? '未命名',
        baseUrl: json['baseUrl'] as String? ?? 'https://api.openai.com/v1',
        apiKey: json['apiKey'] as String? ?? '',
        model: json['model'] as String? ?? 'gpt-3.5-turbo',
        temperature: (json['temperature'] as num?)?.toDouble() ?? 0.7,
        maxTokens: json['maxTokens'] as int? ?? 2048,
        systemPrompt: json['systemPrompt'] as String? ?? '',
      );
}
