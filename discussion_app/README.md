# Discussion — AI 写作助手

一款专注于写作的 AI 对话应用，支持 OpenAI 兼容接口，提供流式对话体验。

![Platform](https://img.shields.io/badge/platform-Android-brightgreen)
![License](https://img.shields.io/badge/license-MIT-blue)

---

## ✨ 功能

- **📝 专注写作** — 内置写作系统提示词，每次对话自动引导 AI 以写作助手身份回应
- **🤖 多 API 兼容** — 支持任何 OpenAI 兼容接口（OpenAI / DeepSeek / Grok 等）
- **💬 流式对话** — 实时展示 AI 输出，所见即所得
- **🧠 思考过程展示** — 支持显示模型的 `reasoning_content`（如 Grok、DeepSeek），可折叠展开
- **📜 对话历史** — 自动保存到本地 SQLite，支持查看、续聊、删除
- **📄 导出 Word** — 一键将对话导出为 `.docx` 文件
- **🌓 深色模式** — 跟随系统主题

## 📱 下载

从 [GitHub Releases](https://github.com/你的用户名/discussion-app/releases) 下载最新 APK 安装到 Android 手机。

或从源码构建（见下方说明）。

## ⚙️ 使用

1. 安装后打开应用
2. 进入 **设置** 页，配置 API：

   | 字段 | 说明 |
   |------|------|
   | API 地址 | 填写你的 API Base URL，如 `https://api.deepseek.com/v1` |
   | API 密钥 | 你的 API Key |
   | 模型 | 如 `deepseek-chat`、`grok-4.5` 等 |
   | 系统提示词 | 可自定义 AI 的写作风格和角色 |

3. 返回对话页开始写作

### 推荐配置

| 服务 | Base URL | 模型 |
|------|----------|------|
| **DeepSeek** | `https://api.deepseek.com/v1` | `deepseek-chat` |
| **krill-ai 代理** | `https://api-slb.krill-ai.com/v1` | `grok-4.5` |

## 🛠️ 自行构建

### 环境要求

- Flutter SDK ≥ 3.x
- Android SDK
- Git

### 构建步骤

```bash
# 克隆仓库
git clone https://github.com/你的用户名/discussion-app.git
cd discussion-app

# 获取依赖
flutter pub get

# 构建 debug APK
flutter build apk --debug

# APK 输出在: build/app/outputs/flutter-apk/app-debug.apk
```

## 🏗️ 技术栈

| 技术 | 用途 |
|------|------|
| **Flutter** | UI 框架 |
| **Provider** | 状态管理 |
| **Dio** | HTTP 客户端 |
| **sqflite** | 本地对话持久化 |
| **shared_preferences** | 设置存储 |
| **docs_gee** | Word 文档导出 |
