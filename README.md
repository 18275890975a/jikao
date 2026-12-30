# 安规卡盒（an_gui_cardbox）

一款基于截图界面还原的**铁路供电安全规章挖空记忆学习应用**，使用 Flutter 开发，可在 VS Code 中运行、调试与构建。

## 功能

- **卡片盒**：卡片盒列表、云同步标识、排序/筛选、新建/重命名/删除卡片盒。
- **卡盒详情**：总掌握度/待复习/待新学统计、按章节分组展开、卡片网格、搜索与筛选（全部/今日/标星/错题/助记）。
- **挖空学习**：点进卡片即默认遮挡（绿色色块），不必先点「开始学习」；**点击绿色遮挡块显示、再点击文字重新遮挡**；也可用「显示答案/隐藏答案」整体切换；自我评分（忘记/模糊/记住）驱动间隔复习、标星、助记、字号调节。
- **卡片编辑**：编辑/预览切换、撤销/重做、选中文字一键挖空、高级挖空管理（下划线/方框/括号）、模板/图片(图标)/样式/颜色/粘贴。
- **文件导入**：支持 CSV / TSV / XLSX 电子表格与 Anki `.apkg` 卡包导入，可预览、映射「问题/答案」列、选择目标卡盒；支持 `{{c1::…}}` 挖空语法。
- **考试刷题**：底部「社区」改为「考试」，题目**直接由现有卡片盒的卡片自动生成**（不另建独立题库），支持**顺序练习、随机练习、题型练习（单选/多选/判断/填空）、错题/收藏练习、模拟考试**（题量/时长/及格线可配置，默认 20 题 / 15 分钟 / 60% 及格，交卷出分并逐题解析）。
- **练习交互**：练习模式答对后**立即进入下一题**（无延迟）；任意题目都可直接点「下一题」跳过（跳过不计入已练、不记错题），填空题不输入也能跳过；**填空题输入后点击「确认答案」或按回车即可提交**（判分忽略空格、大小写、全半角、标点）；模拟考试保持手动切换。

## 界面风格

整体采用简洁高级风：浅灰背景 `#F5F6F8` + 白色圆角卡片（20–24px）+ 深墨色主按钮 `#14171F` + 低饱和绿色点缀 `#1EAE79`；统一了 AppBar、输入框、底部弹层、对话框、SnackBar、底部悬浮导航与卡片阴影；统计区改为无彩色块的数字排版，减少视觉噪音。

## 内置数据

三套规章卡片（`assets/data/seed_data.json`，共 300 张）：

| 卡片盒 | 卡片数 | 说明 |
| --- | --- | --- |
| 安规（标记） | 116 | 《普速铁路接触网安全工作规则》(TG/GD115-2017) 全文，含总则4/一般规定11/作业制度14 等章节 |
| 维规 | 176 | 《普速铁路接触网运行维修规则》(TG/GD116-2017) 全文（100–109 条为表格/图示占位） |
| 技规供电部分 | 8 | 《铁路技术管理规程》牵引供电部分要点摘录 |

> 数据为公开规章摘录，OCR 转写可能有个别字误差，请以官方出版物为准。

## 考试刷题

- 考试题目直接由现有卡片盒中的卡片实时生成（单选 / 多选 / 判断 / 填空），**不另建独立题库**；「切换题库」即切换现有卡片盒（安规 / 维规 / 技规 / 自建卡片盒）。
- 题型由卡片挖空自动派生：单选 / 填空取挖空内容，多选取多个挖空，判断取原文或改错句；生成规则见 `lib/exam_generator.dart`。
- 考试进度（已练、错题、收藏）按卡片盒保存在 `examProgress` 中，与卡片学习进度分开；修改或新增卡片后考试题自动更新。

## 文件导入说明

- **电子表格**：支持 `.csv`、`.tsv`、`.txt`、`.xlsx`。导入页可切换「首行为表头」、选择工作表、手动指定「问题列 / 答案列」。
- **Anki Apkg**：读取卡包内 `collection.anki2`，自动匹配笔记字段为问题/答案，并转换 `{{c1::答案}}` 为挖空。
- **注意**：旧版二进制 `.xls` 不支持（请在 Excel/WPS 中另存为 `.xlsx`）；Apkg 在 Web 端通过 `web/sqlite3.wasm`（已内置）读取 SQLite。

## 环境要求

- Flutter SDK：已安装于 `D:\dev\flutter`（3.29.3 / Dart 3.7.2）。
- VS Code：已安装 Dart + Flutter 扩展；本仓库的 `.vscode/settings.json` 已指向该 SDK。
- 本机无 Android SDK，默认用 **Web** 目标预览；如需 Android 需自行安装 Android SDK/JDK。
- **iOS**：`ios/` 工程已生成并完成配置（显示名「安规卡盒」、Bundle ID `com.huaji.anGuiCardbox`、最低 iOS 12.0、图标与启动图、Podfile、导出配置模板）。Windows 无法编译 iOS，需在 macOS + Xcode 上打包，详见 [iOS 打包说明](docs/iOS打包说明.md)。没有 Mac 时，可把仓库推到 GitHub 运行内置的 `Build unsigned iOS IPA` 工作流（或使用 `codemagic.yaml`）生成未签名 IPA，再在 Windows 用 Sideloadly / AltStore 以 Apple ID 自签安装。

## 在 VS Code 中运行

1. 用 VS Code 打开本目录（`D:\deepseek\HUAJI`）。
2. 按 `F5` 选择 **安规卡盒 (Chrome)** 或 **安规卡盒 (Web Server)**。
3. 或命令行：

```powershell
$env:Path="D:\dev\flutter\bin;$env:Path"
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
flutter pub get
flutter run -d chrome
```

## 构建与测试

```powershell
flutter analyze          # 静态分析（当前无告警）
flutter test             # 单元测试
flutter build web --release   # 构建 Web 产物到 build/web
```

## 目录结构

```
lib/
  main.dart            入口
  theme.dart           主题与配色
  models.dart          数据模型（Deck / FlashCard / DeckGroup / ClozeRange）
  exam_models.dart     考试模型（ExamQuestion / ExamBank / ExamProgress / MockConfig / 判分）
  exam_generator.dart  由卡片实时生成单选/多选/判断/填空题
  app_state.dart       状态管理 + 本地持久化 + 间隔复习 + 考试进度
  widgets/cloze_text.dart  挖空/下划线文本渲染
  import/              文件导入（CSV/XLSX 解析、Apkg 解析、SQLite 后端）
  pages/               各页面（卡片盒、详情、学习、编辑、今日、考试、考试练习/结果、我的、导入）
assets/data/seed_data.json   卡片种子数据
tools/build_seed_data.py     卡片种子数据生成脚本（含解析/清洗/挖空标注）
tools/generate_ios_icons.py  iOS 图标与启动图生成脚本
ios/                         iOS 工程（Runner、Podfile、图标、启动图、ExportOptions 模板）
web/sqlite3.wasm             Apkg 导入所需的 WebAssembly SQLite
docs/开发流程.md             开发流程文档
docs/iOS打包说明.md          macOS + Xcode 打包 IPA 步骤
```
