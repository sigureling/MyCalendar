# AGENTS.md — 开发约束

项目说明在 `docs/`（索引见 README）。规划或修改旅行时只按 `docs/travel-ai.md` 操作，不改代码。

## 原则

1. **更少**：删一行代码优先于加一个功能；一个能力一个机制，能组合就不新写，不为边缘情况加功能。
2. **零第三方依赖**：只用 Swift 与 Apple 系统框架。
3. **代码零注释**（含 `///`），仅留 `Package.swift` 首行与 shebang。
4. **零引导字**：界面不写教用户怎么操作的文字，操作方式只写进 `docs/usage.md`。
5. **零右键菜单**：功能直接铺在界面上（行尾或悬停按钮、栏头按钮、快捷键），不藏进右键；已有别的入口的功能不再重复提供；进入编辑统一用双击。
6. **不向后兼容、不记版本**：数据格式随代码演进，不写兼容分支；数据文件、数据库与应用都不记录版本号，也不做版本校验；格式变了经用户同意后直接迁移真实数据。
7. **一文件一职责**；行为改动同步更新 `docs/`。

## 禁止

- 开发与测试不得写、删或读取真实数据：`data/`、`backups/`、`modules/`、`~/Pictures`；测试只用临时目录。例外只有三种：`--verify-data` 只读、用户同意的数据迁移、按 `docs/simplify.md` 清理 `backups/`。
- 不用真实输入事件测试（CGEvent/HID、AppleScript、辅助功能），只用纯逻辑测试与离屏 `NSWindow.sendEvent`；测试不截图。
- 不裸跑 `swift build` / `swift test`，只走 `scripts/build.sh` / `scripts/test.sh`（固定 SDK 并按源码哈希增量）。

## 分层

- 依赖只向下：`src/App`、`src/Views` → `src/State` → `src/Logic`；纯逻辑只 import `Foundation`/`CoreGraphics`，不做 IO/UI。模块 `features/*` 同样分 `Logic/`、`Engine/`、`Views/`，只经 `CalendarIntegrations` 接入；共享设施只用 `features/FeatureKit/`。
- 日历数据变换只在 `TaskMutation`，写盘只走 `SavePipeline`。
- `ArchitectureTests` 检查分层、颜色字面量位置、引导字、定时器与滚动条约束、测试不碰真实数据。

## 验收

- 只改文档不跑测试；局部改动跑 `build.sh` 与相关 `test.sh --filter`；改逻辑或跨文件跑全量 `test.sh`；动文件、窗口、启动、定时器加 `test/acceptance.sh`；大改跑 `test/run-all.sh`。
- 测试只覆盖必要功能与数据安全，一项能力一个测试。按单一动机提交。
