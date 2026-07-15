#include "eui_neo.h"
#include "components/input.h"
#include "components/scrollview.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <functional>
#include <string>
#include <vector>

namespace app {
namespace {

// ══════════════════════════════════════════════════════════════
//  App state
// ══════════════════════════════════════════════════════════════

struct Chapter { std::string name; std::string content; };
struct Volume { std::string name; std::vector<Chapter> chapters; };
std::vector<Volume> project = {
    {"第一卷", {{"第一章 开端", ""}, {"第二章 发展", ""}, {"第三章 高潮", ""}}},
    {"第二卷", {{"第四章 转折", ""}}},
};

int currentVolume = 0;
int currentChapter = 0;
int currentTab = 0;
bool sidebarOpen = true;
bool aiPanelOpen = true;

struct EditorTab { int vol; int ch; };
std::vector<EditorTab> openTabs = {{0, 0}};
constexpr int kMaxTabs = 8;

std::vector<std::string> aiMessages;
std::string aiInput;
bool saved = true;
int wordCount = 0;

// Theme
constexpr eui::Color kBg         {0.07f, 0.08f, 0.10f, 1.0f};
constexpr eui::Color kSurface    {0.11f, 0.12f, 0.14f, 1.0f};
constexpr eui::Color kSurface2   {0.14f, 0.15f, 0.17f, 1.0f};
constexpr eui::Color kBorder     {0.18f, 0.19f, 0.21f, 1.0f};
constexpr eui::Color kText       {0.88f, 0.89f, 0.90f, 1.0f};
constexpr eui::Color kMuted      {0.50f, 0.52f, 0.54f, 1.0f};
constexpr eui::Color kDim        {0.30f, 0.32f, 0.34f, 1.0f};
constexpr eui::Color kAccent     {0.36f, 0.62f, 0.85f, 1.0f};
constexpr eui::Color kStatusBg   {0.05f, 0.06f, 0.08f, 1.0f};
constexpr eui::Color kClear      {0.0f, 0.0f, 0.0f, 0.0f};

eui::Color alpha(eui::Color c, float a) { return {c.r, c.g, c.b, a}; }

std::string tabLabel(int vi, int ci) {
    return project[vi].name.substr(0, 4) + "-" + project[vi].chapters[ci].name;
}

int calcWordCount(const std::string& s) {
    if (s.empty()) return 0;
    int n = 0; bool inWord = false;
    for (char ch : s) {
        bool isSpace = (ch == ' ' || ch == '\n' || ch == '\t');
        if (!isSpace && !inWord) { ++n; inWord = true; }
        else if (isSpace) inWord = false;
    }
    return n;
}

// ══════════════════════════════════════════════════════════════
//  Menu bar
// ══════════════════════════════════════════════════════════════

void composeMenuBar(eui::Ui& ui, float w, float h) {
    ui.rect("menubar.bg")
        .size(w, h)
        .color(kSurface)
        .border(1.0f, kBorder)
        .build();

    const char* menus[] = {"文件", "编辑", "视图", "工具", "AI", "帮助"};
    for (int i = 0; i < 6; ++i) {
        float x = 8.0f + (float)i * 68.0f;
        ui.text("menu." + std::to_string(i))
            .text(menus[i])
            .x(x).y(0.0f).size(64.0f, h)
            .fontSize(13.0f).color(kMuted)
            .horizontalAlign(eui::HorizontalAlign::Center)
            .verticalAlign(eui::VerticalAlign::Center)
            .build();
        ui.rect("menu.hit." + std::to_string(i))
            .x(x).size(64.0f, h)
            .states(kClear, alpha(kAccent, 0.10f), alpha(kAccent, 0.16f))
            .radius(6.0f)
            .build();
    }
    ui.text("app.title")
        .x(w - 180.0f).size(160.0f, h)
        .text("写作助手")
        .fontSize(12.0f).color(kDim)
        .horizontalAlign(eui::HorizontalAlign::Right)
        .verticalAlign(eui::VerticalAlign::Center)
        .build();
}

// ══════════════════════════════════════════════════════════════
//  Project tree (sidebar)
// ══════════════════════════════════════════════════════════════

void composeProjectTree(eui::Ui& ui, float w, float h) {
    ui.rect("sidebar.bg").size(w, h).color(kSurface).border(1.0f, kBorder).build();

    ui.text("sidebar.title")
        .x(16.0f).y(12.0f).size(w - 32.0f, 28.0f)
        .text("📁 项目")
        .fontSize(14.0f).fontWeight(600).color(kText)
        .build();

    float yOff = 48.0f;
    const float rowH = 26.0f;

    for (int vi = 0; vi < (int)project.size(); ++vi) {
        bool active = (vi == currentVolume);
        ui.rect("tree.vol." + std::to_string(vi))
            .x(0.0f).y(yOff).size(w, rowH)
            .states(kClear, alpha(kAccent, 0.08f), alpha(kAccent, 0.12f))
            .onClick([vi] { currentVolume = vi; })
            .build();
        ui.text("tree.vol.txt." + std::to_string(vi))
            .x(16.0f).y(yOff).size(w - 20.0f, rowH)
            .text("📂 " + project[vi].name)
            .fontSize(13.0f).color(active ? kAccent : kText)
            .verticalAlign(eui::VerticalAlign::Center)
            .build();
        yOff += rowH;

        for (int ci = 0; ci < (int)project[vi].chapters.size(); ++ci) {
            bool chActive = (vi == currentVolume && ci == currentChapter);
            ui.rect("tree.ch." + std::to_string(vi) + "." + std::to_string(ci))
                .x(20.0f).y(yOff).size(w - 20.0f, rowH)
                .states(kClear, alpha(kAccent, 0.08f), alpha(kAccent, 0.12f))
                .radius(4.0f)
                .onClick([vi, ci] {
                    currentVolume = vi; currentChapter = ci;
                    for (int t = 0; t < (int)openTabs.size(); ++t)
                        if (openTabs[t].vol == vi && openTabs[t].ch == ci)
                            { currentTab = t; return; }
                    if ((int)openTabs.size() < kMaxTabs) {
                        openTabs.push_back({vi, ci});
                        currentTab = (int)openTabs.size() - 1;
                    }
                })
                .build();
            ui.text("tree.ch.txt." + std::to_string(vi) + "." + std::to_string(ci))
                .x(28.0f).y(yOff).size(w - 36.0f, rowH)
                .text("📝 " + project[vi].chapters[ci].name)
                .fontSize(12.0f).color(chActive ? kAccent : kDim)
                .verticalAlign(eui::VerticalAlign::Center)
                .build();
            yOff += rowH;
        }
    }
    yOff += 8.0f;
    const char* settings[] = {"👤 人物设定", "🌍 世界观", "📋 剧情大纲"};
    for (int i = 0; i < 3; ++i) {
        ui.text("tree.setting." + std::to_string(i))
            .x(16.0f).y(yOff).size(w - 32.0f, rowH)
            .text(settings[i]).fontSize(12.0f).color(kDim)
            .verticalAlign(eui::VerticalAlign::Center).build();
        yOff += rowH;
    }
}

// ══════════════════════════════════════════════════════════════
//  Tab bar
// ══════════════════════════════════════════════════════════════

void composeTabBar(eui::Ui& ui, float w, float h) {
    ui.rect("tabs.bg").size(w, h).color(kSurface2).border(1.0f, kBorder).build();
    float xOff = 0.0f;
    const float tabW = 140.0f;

    for (int t = 0; t < (int)openTabs.size(); ++t) {
        bool active = (t == currentTab);
        auto& tab = openTabs[t];
        std::string label = tabLabel(tab.vol, tab.ch);
        if (label.size() > 12) label = label.substr(0, 11) + "…";

        ui.rect("tab." + std::to_string(t))
            .x(xOff).size(tabW, h)
            .color(active ? kSurface : kClear)
            .onClick([t] { currentTab = t; })
            .build();

        ui.text("tab.txt." + std::to_string(t))
            .x(xOff + 12.0f).size(tabW - 24.0f, h)
            .text(label).fontSize(12.0f)
            .color(active ? kText : kMuted)
            .verticalAlign(eui::VerticalAlign::Center)
            .build();

        // Close button
        ui.rect("tab.close." + std::to_string(t))
            .x(xOff + tabW - 24.0f).y(6.0f).size(18.0f, h - 12.0f)
            .states(kClear, alpha(kAccent, 0.12f), alpha(kAccent, 0.20f))
            .radius(4.0f)
            .onClick([t] {
                if ((int)openTabs.size() <= 1) return;
                openTabs.erase(openTabs.begin() + t);
                if (currentTab >= (int)openTabs.size())
                    currentTab = (int)openTabs.size() - 1;
            })
            .build();
        ui.text("tab.close.x." + std::to_string(t))
            .x(xOff + tabW - 24.0f).y(6.0f).size(18.0f, h - 12.0f)
            .text("×").fontSize(14.0f).color(kDim)
            .horizontalAlign(eui::HorizontalAlign::Center)
            .verticalAlign(eui::VerticalAlign::Center)
            .build();
        xOff += tabW;
    }
}

// ══════════════════════════════════════════════════════════════
//  Editor
// ══════════════════════════════════════════════════════════════

struct EditorState {
    std::string text;
};

void composeEditor(eui::Ui& ui, float w, float h) {
    ui.rect("editor.bg").size(w, h).color(kBg).build();

    auto& state = ui.state<EditorState>("editor.state");
    state.text = project[openTabs[currentTab].vol]
                     .chapters[openTabs[currentTab].ch].content;

    auto input = components::input(ui, "editor.input");
    input.size(w - 2.0f, h - 2.0f)
        .text(state.text)
        .placeholder("开始写作…")
        .fontSize(16.0f)
        .multiline(true)
        .inset(20.0f)
        .onChange([&](const std::string& val) {
            state.text = val;
            auto& tab = openTabs[currentTab];
            project[tab.vol].chapters[tab.ch].content = val;
            wordCount = calcWordCount(val);
            saved = false;
        });
    input.build();

    char wcBuf[32];
    std::snprintf(wcBuf, sizeof(wcBuf), "字数: %d", wordCount);
    ui.text("editor.wc")
        .x(w - 140.0f).y(h - 32.0f).size(120.0f, 24.0f)
        .text(wcBuf).fontSize(12.0f).color(alpha(kMuted, 0.5f))
        .horizontalAlign(eui::HorizontalAlign::Right)
        .verticalAlign(eui::VerticalAlign::Center)
        .build();
}

// ══════════════════════════════════════════════════════════════
//  AI Panel
// ══════════════════════════════════════════════════════════════

void composeAIPanel(eui::Ui& ui, float w, float h) {
    const float headerH = 40.0f;
    const float inputH = 60.0f;

    ui.rect("ai.bg").size(w, h).color(kSurface).border(1.0f, kBorder).build();

    // Header
    ui.rect("ai.header").size(w, headerH).color(kSurface2).border(1.0f, kBorder).build();
    ui.text("ai.header.txt")
        .x(16.0f).size(w - 48.0f, headerH)
        .text("🤖 AI 助手").fontSize(13.0f).fontWeight(600).color(kText)
        .verticalAlign(eui::VerticalAlign::Center)
        .build();
    ui.rect("ai.toggle")
        .x(w - 36.0f).y(6.0f).size(28.0f, headerH - 12.0f)
        .states(kClear, alpha(kAccent, 0.10f), alpha(kAccent, 0.18f))
        .radius(6.0f)
        .onClick([] { aiPanelOpen = !aiPanelOpen; })
        .build();
    ui.text("ai.toggle.txt")
        .x(w - 36.0f).y(6.0f).size(28.0f, headerH - 12.0f)
        .text(aiPanelOpen ? "▶" : "◀").fontSize(12.0f).color(kMuted)
        .horizontalAlign(eui::HorizontalAlign::Center)
        .verticalAlign(eui::VerticalAlign::Center)
        .build();

    if (!aiPanelOpen) return;

    // Chat messages area
    float yPos = headerH + 8.0f;
    for (size_t i = 0; i < aiMessages.size(); ++i) {
        bool isUser = (i % 2 == 0);
        float msgW = w - 40.0f;
        ui.rect("ai.msg." + std::to_string(i))
            .x(isUser ? w - msgW - 16.0f : 16.0f).y(yPos)
            .size(msgW, 32.0f).radius(8.0f)
            .color(isUser ? alpha(kAccent, 0.15f) : kSurface2)
            .build();
        ui.text("ai.msg.txt." + std::to_string(i))
            .x(isUser ? w - msgW - 12.0f : 20.0f).y(yPos)
            .size(msgW - 8.0f, 32.0f)
            .text(aiMessages[i]).fontSize(12.0f).color(kText)
            .verticalAlign(eui::VerticalAlign::Center)
            .build();
        yPos += 40.0f;
    }

    // Input area at the bottom
    float iy = h - inputH;
    ui.rect("ai.input.bg")
        .y(iy).size(w, inputH)
        .color(kSurface2).border(1.0f, kBorder)
        .build();

    // Wrap input in a stack for positioning
    ui.stack("ai.input.wrap")
        .x(12.0f).y(iy + 12.0f).size(w - 80.0f, 36.0f)
        .content([&] {
            auto f = components::input(ui, "ai.input.field");
            f.size(w - 80.0f, 36.0f)
                .text(aiInput)
                .placeholder("问 Grok 任何问题…")
                .fontSize(13.0f)
                .multiline(false)
                .inset(12.0f)
                .onChange([&](const std::string& val) { aiInput = val; })
                .onEnter([&] {
                    if (aiInput.empty()) return;
                    aiMessages.push_back("我: " + aiInput);
                    aiMessages.push_back("Grok: 收到，正在分析…");
                    aiInput.clear();
                });
            f.build();
        })
        .build();

    // Send button
    ui.rect("ai.send")
        .x(w - 60.0f).y(iy + 14.0f).size(48.0f, 32.0f)
        .color(kAccent).radius(8.0f)
        .states(kAccent, alpha(kAccent, 1.2f), alpha(kAccent, 0.8f))
        .onClick([&] {
            if (aiInput.empty()) return;
            aiMessages.push_back("我: " + aiInput);
            aiMessages.push_back("Grok: 收到，正在分析…");
            aiInput.clear();
        })
        .build();
    ui.text("ai.send.txt")
        .x(w - 60.0f).y(iy + 14.0f).size(48.0f, 32.0f)
        .text("发送").fontSize(12.0f)
        .color(eui::Color{1.0f, 1.0f, 1.0f, 0.9f})
        .horizontalAlign(eui::HorizontalAlign::Center)
        .verticalAlign(eui::VerticalAlign::Center)
        .build();
}

// ══════════════════════════════════════════════════════════════
//  Status bar
// ══════════════════════════════════════════════════════════════

void composeStatusBar(eui::Ui& ui, float w, float h) {
    ui.rect("status.bg").size(w, h).color(kStatusBg).border(1.0f, kBorder).build();
    auto& tab = openTabs[currentTab];
    std::string loc = project[tab.vol].name + " / " + project[tab.vol].chapters[tab.ch].name;

    ui.text("status.loc")
        .x(16.0f).size(w * 0.4f, h)
        .text(loc).fontSize(11.0f).color(kDim)
        .verticalAlign(eui::VerticalAlign::Center).build();

    char wc[32];
    std::snprintf(wc, sizeof(wc), "字数: %d", wordCount);
    ui.text("status.wc")
        .x(w * 0.4f).size(w * 0.2f, h)
        .text(wc).fontSize(11.0f).color(kDim)
        .horizontalAlign(eui::HorizontalAlign::Center)
        .verticalAlign(eui::VerticalAlign::Center).build();

    ui.text("status.save")
        .x(w * 0.6f).size(w * 0.4f - 16.0f, h)
        .text(saved ? "✓ 已保存" : "○ 未保存")
        .fontSize(11.0f)
        .color(saved ? alpha(kAccent, 0.6f) : alpha(eui::Color{0.9f, 0.6f, 0.3f, 1.0f}, 0.8f))
        .horizontalAlign(eui::HorizontalAlign::Right)
        .verticalAlign(eui::VerticalAlign::Center).build();
}

} // namespace

// ══════════════════════════════════════════════════════════════
//  Entry point
// ══════════════════════════════════════════════════════════════

const DslAppConfig& dslAppConfig() {
    static const DslAppConfig config = DslAppConfig{}
        .title("写作助手 Writer")
        .pageId("writer")
        .clearColor(kBg)
        .windowSize(1400, 900)
        .fps(60.0);
    return config;
}

void compose(eui::Ui& ui, const eui::Screen& screen) {
    const float menuH = 36.0f;
    const float statusH = 28.0f;
    const float tabH = 32.0f;
    const float sidebarW = sidebarOpen ? 200.0f : 0.0f;
    const float aiW = aiPanelOpen ? 300.0f : 32.0f;
    const float bodyH = screen.height - menuH - tabH - statusH;
    const float editorW = screen.width - sidebarW - aiW;

    ui.column("root")
        .size(screen.width, screen.height)
        .content([&] {
            composeMenuBar(ui, screen.width, menuH);

            ui.row("body")
                .size(screen.width, bodyH + tabH)
                .content([&] {
                    if (sidebarOpen)
                        composeProjectTree(ui, sidebarW, bodyH + tabH);

                    ui.column("center")
                        .size(editorW, bodyH + tabH)
                        .content([&] {
                            composeTabBar(ui, editorW, tabH);
                            composeEditor(ui, editorW, bodyH);
                        });

                    composeAIPanel(ui, aiW, bodyH + tabH);
                });

            composeStatusBar(ui, screen.width, statusH);
        })
        .build();
}

} // namespace app
