import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../providers/settings_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _baseUrlController;
  late TextEditingController _apiKeyController;
  late TextEditingController _modelController;
  late TextEditingController _temperatureController;
  late TextEditingController _maxTokensController;
  late TextEditingController _systemPromptController;
  bool _obscureApiKey = true;
  bool _isTesting = false;
  bool _hasUnsavedChanges = false;
  Timer? _autoSaveTimer;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _baseUrlController = TextEditingController(text: settings.baseUrl);
    _apiKeyController = TextEditingController(text: settings.apiKey);
    _modelController = TextEditingController(text: settings.model);
    _temperatureController =
        TextEditingController(text: settings.temperature.toString());
    _maxTokensController =
        TextEditingController(text: settings.maxTokens.toString());
    _systemPromptController =
        TextEditingController(text: settings.systemPrompt);

    // 自动保存：任何输入变化后延迟 1.5 秒保存
    _baseUrlController.addListener(_onFieldChanged);
    _apiKeyController.addListener(_onFieldChanged);
    _modelController.addListener(_onFieldChanged);
    _temperatureController.addListener(_onFieldChanged);
    _maxTokensController.addListener(_onFieldChanged);
    _systemPromptController.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    // 离开页面时自动保存未保存的内容
    if (_hasUnsavedChanges) {
      _doSaveSettings();
    }
    _baseUrlController.removeListener(_onFieldChanged);
    _apiKeyController.removeListener(_onFieldChanged);
    _modelController.removeListener(_onFieldChanged);
    _temperatureController.removeListener(_onFieldChanged);
    _maxTokensController.removeListener(_onFieldChanged);
    _systemPromptController.removeListener(_onFieldChanged);
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    _temperatureController.dispose();
    _maxTokensController.dispose();
    _systemPromptController.dispose();
    super.dispose();
  }

  // 自动保存防抖：停止输入 1.5 秒后自动保存
  void _onFieldChanged() {
    _hasUnsavedChanges = true;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(seconds: 1), _doSaveSettings);
  }

  /// 静默保存（不弹提示，供 dispose 和防抖使用）
  Future<void> _doSaveSettings() async {
    _hasUnsavedChanges = false;
    final settings = context.read<SettingsProvider>();
    await settings.saveSettings(
      baseUrl: _baseUrlController.text.trim(),
      apiKey: _apiKeyController.text.trim(),
      model: _modelController.text.trim(),
      temperature: double.tryParse(_temperatureController.text) ?? 0.7,
      maxTokens: int.tryParse(_maxTokensController.text) ?? 2048,
      systemPrompt: _systemPromptController.text.trim(),
    );
  }

  Future<void> _saveSettings() async {
    final settings = context.read<SettingsProvider>();
    await settings.saveSettings(
      baseUrl: _baseUrlController.text.trim(),
      apiKey: _apiKeyController.text.trim(),
      model: _modelController.text.trim(),
      temperature: double.tryParse(_temperatureController.text) ?? 0.7,
      maxTokens: int.tryParse(_maxTokensController.text) ?? 2048,
      systemPrompt: _systemPromptController.text.trim(),
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('设置已保存'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _testConnection() async {
    // Save first
    await _saveSettings();

    setState(() => _isTesting = true);

    // Access the API service via provider
    try {
      final apiService = context.read<ApiService>();
      final success = await apiService.validateConnection();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? '连接成功！' : '连接失败，请检查配置'),
          backgroundColor: success ? Colors.green : Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('连接测试失败: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    setState(() => _isTesting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('API 设置'),
        actions: [
          TextButton(
            onPressed: _saveSettings,
            child: const Text('保存'),
          ),
        ],
      ),
      body: Consumer<SettingsProvider>(
        builder: (context, settings, _) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ═══ 预设管理 ═══
            _buildSectionHeader('预设管理'),
            const SizedBox(height: 8),
            // 预设切换行
            _buildPresetSelector(settings),
            const SizedBox(height: 8),
            // 预设操作按钮
            _buildPresetActions(settings),
            const SizedBox(height: 20),

            // ═══ API 配置 ═══
            _buildSectionHeader('API 配置'),
            const SizedBox(height: 8),

            // Base URL
            _buildLabel('API 地址 (Base URL)'),
            const SizedBox(height: 4),
            _buildWhiteInput(_baseUrlController,
                hint: 'https://api.openai.com/v1',
                prefix: Icons.link,
                helper: '支持 OpenAI 兼容接口'),
            const SizedBox(height: 16),

            // API Key
            _buildLabel('API 密钥 (API Key)'),
            const SizedBox(height: 4),
            _buildWhiteInput(_apiKeyController,
                hint: 'sk-...',
                prefix: Icons.key,
                obscure: _obscureApiKey,
                suffix: IconButton(
                  icon: Icon(
                    _obscureApiKey
                        ? Icons.visibility_off
                        : Icons.visibility,
                  ),
                  onPressed: () =>
                      setState(() => _obscureApiKey = !_obscureApiKey),
                )),
            const SizedBox(height: 16),

            // Model
            _buildLabel('模型名称 (Model)'),
            const SizedBox(height: 4),
            _buildWhiteInput(_modelController,
                hint: 'gpt-3.5-turbo',
                prefix: Icons.smart_toy,
                helper: '例如: gpt-4, gpt-3.5-turbo, deepseek-chat'),
            const SizedBox(height: 24),

            // System Prompt
            _buildSectionHeader('系统提示词'),
            const SizedBox(height: 4),
            _buildWhiteInput(_systemPromptController,
                hint: '输入系统提示词，指导 AI 的写作风格...',
                prefix: Icons.psychology,
                helper: '每次发送消息时自动附加，用于设定 AI 角色和写作风格',
                maxLines: 4),
            const SizedBox(height: 24),

            // Parameters Section
            _buildSectionHeader('生成参数'),
            const SizedBox(height: 8),

            // Temperature
            _buildLabel('温度 (Temperature): ${_temperatureController.text}'),
            const SizedBox(height: 4),
            _buildWhiteInput(_temperatureController,
                hint: '0.7',
                prefix: Icons.thermostat,
                helper: '0.0 - 2.0，越高越有创造力',
                numberPad: true),
            const SizedBox(height: 16),

            // Max Tokens
            _buildLabel('最大 Token 数 (Max Tokens)'),
            const SizedBox(height: 4),
            _buildWhiteInput(_maxTokensController,
                hint: '2048',
                prefix: Icons.data_array,
                helper: '单次响应最大长度',
                numberPad: true),
            const SizedBox(height: 32),

            // Action Buttons
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _isTesting ? null : _testConnection,
                icon: _isTesting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.wifi_find),
                label: Text(_isTesting ? '测试中...' : '测试连接'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF9CDCFE),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _saveSettings,
                icon: const Icon(Icons.save),
                label: const Text('保存设置'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF9CDCFE),
                  side: const BorderSide(color: Color(0xFF9CDCFE)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  }

  /// 预设选择器（Dropdown 切换）
  Widget _buildPresetSelector(SettingsProvider settings) {
    final presets = settings.presets;

    return Row(
      children: [
        const Icon(Icons.swap_horiz, size: 18),
        const SizedBox(width: 8),
        if (presets.isEmpty)
          Expanded(
            child: Text(
              '暂无预设，填写下方配置后另存',
              style: TextStyle(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.4),
                fontSize: 13,
              ),
            ),
          )
        else
          Expanded(
            child: DropdownButton<String>(
              value: settings.activePresetId,
              isExpanded: true,
              hint: Text('选择预设'),
              underline: const SizedBox(),
              items: [
                ...presets.map((p) => DropdownMenuItem(
                      value: p.id,
                      child: Text(p.name,
                          overflow: TextOverflow.ellipsis),
                    )),
                if (settings.activePresetId != null)
                  const DropdownMenuItem(
                    value: null,
                    child: Text('自定义',
                        style: TextStyle(color: Colors.grey)),
                  ),
              ],
              onChanged: (val) {
                if (val != null) {
                  settings.applyPreset(val);
                  // 同步到输入框
                  _baseUrlController.text = settings.baseUrl;
                  _apiKeyController.text = settings.apiKey;
                  _modelController.text = settings.model;
                  _temperatureController.text =
                      settings.temperature.toString();
                  _maxTokensController.text =
                      settings.maxTokens.toString();
                  _systemPromptController.text = settings.systemPrompt;
                }
              },
            ),
          ),
      ],
    );
  }

  /// 预设操作按钮行
  Widget _buildPresetActions(SettingsProvider settings) {
    final hasActive = settings.activePresetId != null;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _actionChip(Icons.save_as, '另存为新预设', () => _showSaveAsDialog()),
          if (hasActive) ...[
            const SizedBox(width: 8),
            _actionChip(Icons.save, '覆盖保存', () async {
              await settings.updatePreset(settings.activePresetId!);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('预设已更新'),
                    behavior: SnackBarBehavior.floating),
              );
            }),
            const SizedBox(width: 8),
            _actionChip(Icons.edit, '重命名', () =>
                _showRenameDialog(settings)),
            const SizedBox(width: 8),
            _actionChip(Icons.delete_outline, '删除', () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('删除预设'),
                  content: const Text('确定要删除这个预设吗？'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('取消')),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: TextButton.styleFrom(
                            foregroundColor: Colors.red),
                        child: const Text('删除')),
                  ],
                ),
              );
              if (confirm == true) {
                await settings.deletePreset(settings.activePresetId!);
              }
            }),
          ],
        ],
      ),
    );
  }

  Widget _actionChip(IconData icon, String label, VoidCallback onTap) {
    return ActionChip(
      avatar: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      onPressed: onTap,
    );
  }

  /// 另存为对话框
  Future<void> _showSaveAsDialog() async {
    final nameController = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('另存为预设'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '输入预设名称',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消')),
          TextButton(
              onPressed: () =>
                  Navigator.pop(ctx, nameController.text.trim()),
              child: const Text('保存')),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      await context.read<SettingsProvider>().saveCurrentAsPreset(name);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('预设「$name」已保存'),
              behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  /// 重命名对话框
  Future<void> _showRenameDialog(SettingsProvider settings) {
    final activePreset =
        settings.presets.where((p) => p.id == settings.activePresetId).firstOrNull;
    if (activePreset == null) return Future.value();

    final controller = TextEditingController(text: activePreset.name);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重命名预设'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '输入新名称',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消')),
          TextButton(
              onPressed: () =>
                  Navigator.pop(ctx, controller.text.trim()),
              child: const Text('确定')),
        ],
      ),
    ).then((newName) {
      if (newName != null && newName.isNotEmpty) {
        settings.renamePreset(activePreset.id, newName);
      }
    });
  }

  /// 主页面同款白色圆角输入框
  Widget _buildWhiteInput(TextEditingController controller, {
    String hint = '',
    IconData? prefix,
    String? helper,
    bool obscure = false,
    Widget? suffix,
    bool numberPad = false,
    int maxLines = 1,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        maxLines: maxLines,
        minLines: maxLines > 1 ? maxLines : 1,
        keyboardType: numberPad ? TextInputType.number : null,
        decoration: InputDecoration(
          hintText: hint,
          helperText: helper,
          prefixIcon: prefix != null ? Icon(prefix, size: 20) : null,
          suffixIcon: suffix,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: const Color(0xFF5B9BD5),
          ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
          ),
    );
  }
}

