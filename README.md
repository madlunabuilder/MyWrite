# MyWrite

轻量、极速的 **macOS 原生 Markdown 写作软件**，参考 Typora 的单栏沉浸式体验，专为**网文写作**与**微信公众号写作**打磨，并针对老款 Intel Mac 与 Apple Silicon 进行极致性能优化。

> A lightweight, ultra-fast native macOS Markdown editor inspired by Typora, tailored for Chinese web fiction and WeChat Official Account writers.

---

## 核心定位

- **极致轻量与流畅**：纯 macOS 原生（AppKit + TextKit 1 核心），拒绝 Electron 臃肿；目标是冷启动 `< 0.3s`、常驻内存 `30 ~ 60 MB`、静止 `0% CPU`、老款 Intel Mac 也能零延迟打字。
- **专注写作，克制功能**：完整覆盖日常写作所需的 Markdown 语法，主动砍掉数学公式（LaTeX）、Mermaid 图表、复杂插件体系等重型负担。
- **双场景直出**：
  - **网文写作**：文件夹/章节树管理、大纲跳转、打字机模式、专注模式、精准中文字数统计与单章字数目标、**一键复制网文纯文本**（自动去除 Markdown 标记并整理段落）。
  - **微信公众号写作**：内置精选排版主题、**一键复制富文本（内联 CSS HTML）**直接粘贴到公众号后台、按需懒加载预览（关闭即释放内存）。
- **纯本地 `.md` 文件**：无私有数据库，零锁定，天然兼容 iCloud Drive / Git 同步。

## 运行环境

- **平台**：macOS 13.0+（Universal Binary，同时原生支持 Intel `x86_64` 与 Apple Silicon `arm64`）
- **开发语言**：Swift（AppKit + TextKit 1 + 局部轻量 SwiftUI）

## 架构与路线图

详细的产品设计、性能优化原则与分阶段开发计划见 [DESIGN.md](./DESIGN.md)。

- [x] **v0.1 MVP**：单栏 Typora 风格实时编辑（隐形字形 + 段落增量解析 + 中文输入法防卡顿）、文件侧边栏、大纲目录、中文字数统计、打字机/专注模式、基础快捷键
- [ ] **v0.2 双场景导出**：一键复制网文纯文本、一键复制微信公众号内联 CSS 富文本、多套内置公众号排版主题、按需懒加载公众号预览窗口
- [ ] **v0.3 写作打磨**：本地图片拖拽与粘贴管理、单章字数目标、自定义主题/字体设置、Universal Binary 打包发布

## 构建与运行

```bash
# 编译与测试
swift build
swift test

# 打包当前架构的 .app 并运行
./Scripts/build-app.sh
open build/MyWrite.app

# 打包 Universal Binary（x86_64 + arm64）
./Scripts/build-app.sh --universal
open build/MyWrite.app
```

## License

[MIT](./LICENSE)
