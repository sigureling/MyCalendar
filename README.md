<div align="center">

<img src="docs/screenshots/icon.png" width="104" alt="MyCalendar 图标" />

# MyCalendar

**极简、本地优先的 macOS 桌面日历与个人工作台**

月视图看清全局，日视图安放一天；书房、科研与旅行按需打开。除内嵌 Notion 笔记外，无账号、无云同步、无遥测。

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-111827?style=flat-square&logo=apple&logoColor=white)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white)
![Zero Dependencies](https://img.shields.io/badge/dependencies-0-2F855A?style=flat-square)
![Local First](https://img.shields.io/badge/local--first-0969DA?style=flat-square)

<img src="docs/screenshots/calendar-month.jpg" alt="MyCalendar 月视图：每日习惯、待办清单、月历与随记" width="100%" />

<sub>月视图 · 胶片主题</sub>

</div>

## 一眼看月，一天有序

<p align="center">
  <img src="docs/screenshots/calendar-day.jpg" alt="MyCalendar 日视图：24 小时时间轴、当日随记、沙漏与模块入口" width="100%" />
</p>

<p align="center"><sub>日视图 · 胶片主题</sub></p>

- **月视图** — 节假日、生日、天气与随记一屏扫完，圆点或对勾提示当天日程。
- **日视图** — 24 小时双列时间轴：双击新建、拖动改时间、拖边缘调时长；右侧是随记、沙漏与雨声。
- **日常节奏** — 每日习惯 7 日打卡、待办清单、到点提醒与撤销/重做。
- **四套主题** — 胶片、粗犷、松雾、夜航；书房与科研跟随日历配色。

## 三个模块，各归其位

科研、旅行与书房各自作为独立应用运行，拥有独立窗口与 Dock 图标；数据留在本地，互不写入。

<table>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/research.jpg"><img src="docs/screenshots/research.jpg" alt="科研：论文库、分类与 PDF 配图预览" width="100%" /></a>
<p align="center"><sub><b>科研</b> · Notion 笔记、论文发现与本地 PDF 库</sub></p>
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/travel.png"><img src="docs/screenshots/travel.png" alt="旅行：地图路线与行程规划" width="100%" /></a>
<p align="center"><sub><b>旅行</b> · 地图路线、站点安排与行程 PDF</sub></p>
</td>
</tr>
</table>

- **科研** — 内嵌 Notion 笔记；今日推荐与 arXiv 发现；本地管理论文分类和 PDF，列表直接显示论文配图，应用内全屏阅读。
- **旅行** — 地图搜索地点、拖拽安排每天到达与住宿、站间交通与路线；支持导出 PDF，也可用 `scripts/travel.sh` 让 AI 助手规划行程。
- **书房** — 本地 PDF 书架与阅读进度，宽窗对开、窄窗单页；双击即可全屏阅读。

<p align="center">
  <a href="docs/screenshots/bookshelf.jpg"><img src="docs/screenshots/bookshelf.jpg" alt="书房：本地 PDF 书架与阅读进度" width="100%" /></a>
</p>

<p align="center"><sub>书房 · 本地 PDF 书架</sub></p>

## 本地优先

- 无账号、无云同步、无遥测；除 Notion 网页版外，数据都留在本机。
- 日历是可读的 JSON，论文库是本地 SQLite；每日快照，损坏文件先隔离再恢复。
- 只有天气、地图、论文检索和你主动打开的 Notion 需要联网。

## 快速开始

需要 macOS 14+ 与 Swift 6 工具链，零第三方依赖。

```bash
git clone https://github.com/sigureling/MyCalendar.git
cd MyCalendar
./scripts/build.sh --no-install
open MyCalendar.app
```

默认 SDK 路径不匹配时，可运行 `SDKROOT="$(xcrun --show-sdk-path)" ./scripts/build.sh --no-install`；`./scripts/run.sh` 会构建并软链到 `/Applications` 后启动。

## 更多

- [使用说明](docs/usage.md) · [产品取舍](docs/design.md) · [数据格式](docs/data.md) · [开发与测试](docs/development.md) · [旅行 AI 规划](docs/travel-ai.md)
- 欢迎提交 Issue 与 PR；动手前请阅读 [AGENTS.md](AGENTS.md)，保持零第三方依赖与克制设计。
