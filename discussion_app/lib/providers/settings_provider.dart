import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/api_preset.dart';
import '../services/api_service.dart';

class SettingsProvider extends ChangeNotifier {
  final ApiService _apiService;

  // API Settings（当前正在编辑的配置）
  String _baseUrl = 'https://api.openai.com/v1';
  String _apiKey = '';
  String _model = 'gpt-3.5-turbo';
  double _temperature = 0.7;
  int _maxTokens = 2048;
  String _systemPrompt = '你是一位专业的写作助手。请帮助用户进行各类写作任务，包括但不限于：文章创作、文案撰写、内容润色、大纲规划等。注重语言表达的质量、逻辑清晰度和文采。';

  // 预设管理
  List<ApiPreset> _presets = [];
  String? _activePresetId;

  // Getters
  String get baseUrl => _baseUrl;
  String get apiKey => _apiKey;
  String get model => _model;
  double get temperature => _temperature;
  int get maxTokens => _maxTokens;
  String get systemPrompt => _systemPrompt;
  List<ApiPreset> get presets => List.unmodifiable(_presets);
  String? get activePresetId => _activePresetId;

  /// 当前激活的预设名称（如果没有则返回"自定义"）
  String get activePresetName {
    if (_activePresetId == null) return '自定义';
    final preset = _presets.where((p) => p.id == _activePresetId).firstOrNull;
    return preset?.name ?? '自定义';
  }

  SettingsProvider({required ApiService apiService})
      : _apiService = apiService {
    _syncToApiService();
  }

  /// Load settings from SharedPreferences
  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _baseUrl = prefs.getString('baseUrl') ?? 'https://api.openai.com/v1';
    _apiKey = prefs.getString('apiKey') ?? '';
    _model = prefs.getString('model') ?? 'gpt-3.5-turbo';
    _temperature = prefs.getDouble('temperature') ?? 0.7;
    _maxTokens = prefs.getInt('maxTokens') ?? 2048;
    _systemPrompt = prefs.getString('systemPrompt') ?? '你是一位专业的写作助手。请帮助用户进行各类写作任务，包括但不限于：文章创作、文案撰写、内容润色、大纲规划等。注重语言表达的质量、逻辑清晰度和文采。';

    // 加载预设列表
    _loadPresetsFromPrefs(prefs);

    // 如果存在激活的预设，覆盖当前值
    if (_activePresetId != null) {
      final active = _presets.where((p) => p.id == _activePresetId).firstOrNull;
      if (active != null) {
        _applyPresetValues(active);
      }
    }

    _syncToApiService();
    notifyListeners();
  }

  /// Save settings to SharedPreferences and sync
  Future<void> saveSettings({
    required String baseUrl,
    required String apiKey,
    required String model,
    required double temperature,
    required int maxTokens,
    String? systemPrompt,
  }) async {
    _baseUrl = baseUrl;
    _apiKey = apiKey;
    _model = model;
    _temperature = temperature;
    _maxTokens = maxTokens;
    if (systemPrompt != null) _systemPrompt = systemPrompt;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('baseUrl', _baseUrl);
    await prefs.setString('apiKey', _apiKey);
    await prefs.setString('model', _model);
    await prefs.setDouble('temperature', _temperature);
    await prefs.setInt('maxTokens', _maxTokens);
    await prefs.setString('systemPrompt', _systemPrompt);

    _syncToApiService();
    notifyListeners();
  }

  // ══════════════════════════════════════════════
  //  预设管理
  // ══════════════════════════════════════════════

  /// 从 SharedPreferences 加载预设列表
  void _loadPresetsFromPrefs(SharedPreferences prefs) {
    final jsonStr = prefs.getString('api_presets');
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final list = jsonDecode(jsonStr) as List;
        _presets = list
            .map((e) => ApiPreset.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        _presets = [];
      }
    }
    _activePresetId = prefs.getString('activePresetId');
  }

  /// 持久化预设列表到 SharedPreferences
  Future<void> _savePresets() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr =
        jsonEncode(_presets.map((p) => p.toJson()).toList());
    await prefs.setString('api_presets', jsonStr);
    if (_activePresetId != null) {
      await prefs.setString('activePresetId', _activePresetId!);
    } else {
      await prefs.remove('activePresetId');
    }
  }

  /// 应用预设的配置值到当前编辑区
  void _applyPresetValues(ApiPreset preset) {
    _baseUrl = preset.baseUrl;
    _apiKey = preset.apiKey;
    _model = preset.model;
    _temperature = preset.temperature;
    _maxTokens = preset.maxTokens;
    _systemPrompt = preset.systemPrompt;
  }

  /// 切换到指定预设
  Future<void> applyPreset(String presetId) async {
    final preset = _presets.where((p) => p.id == presetId).firstOrNull;
    if (preset == null) return;

    _activePresetId = presetId;
    _applyPresetValues(preset);
    await _savePresets();
    _syncToApiService();
    notifyListeners();
  }

  /// 将当前配置另存为新的预设
  Future<void> saveCurrentAsPreset(String name) async {
    final preset = ApiPreset(
      name: name,
      baseUrl: _baseUrl,
      apiKey: _apiKey,
      model: _model,
      temperature: _temperature,
      maxTokens: _maxTokens,
      systemPrompt: _systemPrompt,
    );
    _presets.add(preset);
    _activePresetId = preset.id;
    await _savePresets();
    notifyListeners();
  }

  /// 更新已有预设（覆盖保存）
  Future<void> updatePreset(String presetId) async {
    final idx = _presets.indexWhere((p) => p.id == presetId);
    if (idx == -1) return;

    _presets[idx] = _presets[idx].copyWith(
      baseUrl: _baseUrl,
      apiKey: _apiKey,
      model: _model,
      temperature: _temperature,
      maxTokens: _maxTokens,
      systemPrompt: _systemPrompt,
    );
    _activePresetId = presetId;
    await _savePresets();
    notifyListeners();
  }

  /// 重命名预设
  Future<void> renamePreset(String presetId, String newName) async {
    final idx = _presets.indexWhere((p) => p.id == presetId);
    if (idx == -1) return;
    _presets[idx].name = newName;
    await _savePresets();
    notifyListeners();
  }

  /// 删除预设
  Future<void> deletePreset(String presetId) async {
    _presets.removeWhere((p) => p.id == presetId);
    if (_activePresetId == presetId) {
      _activePresetId = null;
    }
    await _savePresets();
    notifyListeners();
  }

  /// Sync settings to API service
  void _syncToApiService() {
    _apiService.updateConfig(
      baseUrl: _baseUrl,
      apiKey: _apiKey,
      model: _model,
      temperature: _temperature,
      maxTokens: _maxTokens,
    );
  }
}
