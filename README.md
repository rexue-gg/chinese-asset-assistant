\# 中文资产助手 (AssetZH)



> AssetZH 将 Godot 官方资产库的英文信息自动翻译为中文，借助 AI 分析功能特性并生成使用解读，支持搜索/下载/安装/卸载。

> AssetZH auto-translates Godot Asset Library listings into Chinese, uses AI for feature analysis and usage interpretation, and supports search, download, install and uninstall.



\[中文](#中文) | \[English](#english)



\---



\## 中文



\*\*中文资产助手\*\* 是一款 Godot 编辑器插件，为官方资产库（Asset Library）提供中文本地化支持。



\### ✨ 主要功能



\- \*\*🌐 资产浏览\*\* — 直接在编辑器底部面板浏览 Godot 资产库的全部资产，支持翻页、搜索

\- \*\*🈶 自动翻译\*\* — 支持百度翻译 / AI 模型翻译，自动将英文资产名称和说明翻译为中文，并缓存翻译结果

\- \*\*📊 特性分析\*\* — 借助 AI 为每个资产生成中文关键词标签和简要功能说明，快速了解插件用途

\- \*\*🧠 智能解读\*\* — 对资产描述文本进行 AI 深度解读，给出详细功能介绍、使用说明及潜在应用场景

\- \*\*🔍 本地搜索\*\* — 收集全部资产后本地关键词过滤，不依赖 API 搜索

\- \*\*📦 下载安装\*\* — 一键下载资产 ZIP 并安装到项目目录，支持重装和卸载

\- \*\*📋 已安装管理\*\* — 独立「已安装」标签页，浏览已安装资产并可卸载

\- \*\*📚 术语管理\*\* — 内置 60+ Godot 专业术语保护表，可自定义添加



\### 🚀 快速开始



1\. 从 Godot 资产库或 GitHub 下载插件，放入项目的 `addons/asset\_zh/` 目录

2\. 启用插件：`项目 → 项目设置 → 插件`，勾选 \*\*AssetZH\*\*

3\. 点击主界面右上角 \*\*⚙ 设置\*\*，配置翻译 API：

&#x20;  - \*\*百度翻译\*\*：注册获取 \[APP ID 和密钥](https://fanyi-api.baidu.com/?ext\_channel=pcPinzhuan\&fr=pcHeader)（大量免费额度）

&#x20;  - \*\*AI 模型\*\*：填写 OpenAI / DeepSeek / 通义千问等兼容接口的 API 地址和 Key

4\. 点击「测试连接」确认 API 可用

5\. 返回主界面即可浏览、搜索和翻译资产



\### 📸 截图



> 待补充



\### 🛠️ 技术栈



\- Godot 4.4+

\- GDScript

\- 百度翻译 API / OpenAI-compatible Chat Completion API

\- Godot Asset Library API



\### 📄 许可



MIT License



\---



\## English



\*\*Chinese Asset Assistant (AssetZH)\*\* is a Godot editor plugin that provides Chinese localization support for the official Godot Asset Library.



\### ✨ Key Features



\- \*\*🌐 Asset Browser\*\* — Browse all assets from the Godot Asset Library directly in the editor's bottom panel, with pagination and search

\- \*\*🈶 Automatic Translation\*\* — Supports Baidu Translate / AI model translation. Automatically translates English asset titles and descriptions into Chinese, with persistent caching

\- \*\*📊 Feature Analysis\*\* — Uses AI to generate Chinese keyword tags and brief feature descriptions for each asset

\- \*\*🧠 Smart Interpretation\*\* — Deep AI analysis of asset descriptions, providing detailed feature introductions, usage instructions, and potential use cases

\- \*\*🔍 Local Search\*\* — Collects all assets then filters locally by keyword, independent of API search

\- \*\*📦 Download \& Install\*\* — One-click ZIP download and installation to the project directory, with reinstall and uninstall support

\- \*\*📋 Installed Manager\*\* — Dedicated "Installed" tab to browse and manage installed assets

\- \*\*📚 Glossary Management\*\* — Built-in 60+ Godot technical term protection list, fully customizable



\### 🚀 Quick Start



1\. Download the plugin from the Godot Asset Library or GitHub, place it in `addons/asset\_zh/`

2\. Enable the plugin: `Project → Project Settings → Plugins`, check \*\*AssetZH\*\*

3\. Click \*\*⚙ Settings\*\* in the top-right corner to configure your translation API:

&#x20;  - \*\*Baidu Translate\*\*: Register for \[APP ID and Secret Key](https://fanyi-api.baidu.com/?ext\_channel=pcPinzhuan\&fr=pcHeader) (generous free quota)

&#x20;  - \*\*AI Model\*\*: Enter API URL and Key for OpenAI / DeepSeek / Qwen or any compatible endpoint

4\. Click "Test Connection" to verify

5\. Return to the main panel to browse, search, and translate assets



\### 📸 Screenshots



> TBD



\### 🛠️ Tech Stack



\- Godot 4.4+

\- GDScript

\- Baidu Translate API / OpenAI-compatible Chat Completion API

\- Godot Asset Library API



\### 📄 License



MIT License

