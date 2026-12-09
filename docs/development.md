# 开发

开发约束见 [AGENTS.md](../AGENTS.md)。

## 代码结构

- `src/`（`MyCalCore`：`Logic/`、`State/`、`App/`、`Views/`），入口 `app/main.swift`。
- 模块 `features/<名>Feature/`（科研窗口由 `PaperRecFeature` 承载，内嵌 `NotesFeature` 的笔记），各分 `Logic/`、`Engine/`、`Views/`；`features/FeatureKit/` 为共享设施（`ModuleWindow`、`HostedView`、`Offscreen`、`FileWatcher`、`CorruptFile`、`DebugLog`、`OneShotTimer`，以及 PDF 管线 `PDF/`：`PDFFile`、`PDFReading`、`PDFReaderView`、`PDFStage`、`ScrollStage`）。
- 单一入口（数据变换与写盘见 AGENTS.md）：页面状态 `Navigation`、一次性定时器 `OneShotTimer`、结束编辑并落盘 `DataStore.flush()`、暗房快捷键 `ModuleWindow.onKeyEquivalent`。
- **视觉风格**：`VisualStyle` 是唯一来源（`film` / `brutal`），每套一个 `src/App/Themes/Theme<名>.swift`（含 `Theme` 与 `PaperTheme`），书房用 `BookTheme(brutal:)`，暗房用独立 `AlbumTheme`；`src/` 内颜色字面量只在 `src/App/Themes/` 与 `Theme.swift`。
- 测试套件：`test/unit/`（主）、`test/paperrec/`、`test/album/`、`test/travel/`、`test/books/`、`test/notes/`；种子数据在 `test/fixtures/`。

## 命令

```bash
./scripts/build.sh               # 构建、strip，并软链到 /Applications
./scripts/run.sh                 # 构建并启动
./scripts/test.sh [--filter X]   # 串行单元测试
./test/acceptance.sh             # 端到端验收
./test/run-all.sh                # 全量，源码未变时约 5 秒；明显变慢先查 SDKROOT
```

- `MyCalendar --verify-data`
- `MyCalendar travel --export-pdf <pdf> [--real-data]` / `--verify-data`

## 已知边界

- 日期只存本地天键，跨时区后重启；节假日依赖系统日历订阅。
- 本机只有 Command Line Tools，脚本固定 `MacOSX26.sdk`（`SDKROOT` 可覆盖）。App 内二进制已 strip，完整符号用 `.build/release/MyCalendar`。窗口验收要求桌面 Space 可见。

## 手工验收

交互改动需在真实应用中目视确认：时间表建/改/拖/拉、随记同步月格、沙漏联动雨声、到点提醒；旅行拖动改日子与 `travel.sh plan` 实时刷新；书房导入、风格切换与翻页进度；科研里论文与 arXiv PDF 全屏阅读、笔记实时换肤、块菜单、快捷输入、拖块、表格、贴图与 PDF 卡片；暗房方向键/预览/拖放整理；外部改 JSON 自动重载、改坏隔离；关窗后 CPU 近 0。
