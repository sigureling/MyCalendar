# 数据格式

JSON 均为 UTF-8、缩进、键排序、不转义斜杠，不进 git。

## 日历 `data/mycalendar.json`

```json
{
  "settings": { "referenceDate": "2026-10-01", "windowSize": { "width": 809, "height": 671 } },
  "days": { "2026-10-13": [ 任务 ] },
  "daily": [ 习惯 ],
  "dailyHistory": { "2026-10-12": [ "<习惯 UUID>" ] },
  "backlog": [ 待办 ],
  "birthdays": [ { "name": "金银花", "month": 7, "day": 18 } ],
  "notes": { "2026-10-13": "当日随记" }
}
```

- 日期键 `yyyy-MM-dd`（本地）。`settings` 与 `days` 必须存在；其余缺省为空，空集合不写键，未知键忽略。
- `settings` 各项可省：无 `referenceDate` 不显示周数；`style` 默认 `film` 时省略，粗犷风格写 `"brutal"`；`windowSize` 为整数宽高，无则用默认尺寸。
- `days` 按时间排序、空数组删键；`dailyHistory` 记去重的大写习惯 UUID；`birthdays` 的 2 月 29 日仅闰年显示；`notes` 去首尾空白，清空即删键。
- **任务**：`id`（列表内唯一 UUID，重复视为非法）、`text`（单行，行首时间前缀驱动色块与提醒）、`done`（仅完成时写 `true`，习惯不写）、`created`（仅习惯，创建日期）。

**备份 `backups/`**：`mycalendar-YYYY-MM-DD.json` 每日快照留 30 份；`corrupt-*.json` 损坏文件原样隔离、`conflict-*.json` 仅在有未落盘本地草稿遭遇外部修改时写入，均永久保留。主文件缺失或损坏时从最近快照恢复；无快照则缺失建空文件、损坏保留原样并暂停自动保存直到用户编辑。

## 旅行 `modules/Travel/data.json`

| 字段 | 说明 |
|------|------|
| `places[]` | `id`、`name`、`latitude`、`longitude`，可选 `address`、`countryCode`、`region` |
| `trips[]` | `id`、`name`、可选 `startDate` / `endDate`（`yyyy-MM-dd`）、可选 `stops`、`segments`、`lodging`（空则省） |
| `stops[]` | `id`、`placeID`、`nights`（0–90）、可选 `notes`（空则省） |
| `segments[]` | `fromStopID`、`toStopID`、可选 `mode`、`notes`（空则省）；按相邻站查找，反向复用 |
| `lodging` | 第几晚 → 住宿；此处从 `"0"`（出发当晚）计，`travel.sh` 计划格式从 `"1"` 计 |

修改后 0.5 秒写盘，关窗立即保存；外部改写以外部为准（丢弃 ≤0.5 秒内未写盘的编辑）；无法解析时改名为 `data.corrupt-<时间戳>.json` 后以空数据打开。

## 科研 · 论文 `modules/PaperRec/library/`

- `library.sqlite`（结构版本 5）：`papers`（`id`、`title`、`authors`、`date`、`arxiv`、`pdf`、`added`）、`folders`（同父下名称唯一）、`memberships`（外键级联删除）。
- `files/<md5>.pdf` 按内容去重；`trash/<id>.pdf` 为删除的 PDF；`.lock` 单实例锁。

## 科研 · 笔记 `modules/Notes/`

- `pages/<标题>.md` 一页一个 Markdown 文件；子页面放在同名文件夹 `pages/<标题>/` 里。改名、移动时连带移动子页面并改写各页里的相对链接。
- 格式为 GFM：标题、列表（子块缩进 4 空格）、`- [ ]` 待办、`>` 引用、围栏代码、`---`、表格（首行为表头）、`![](…)` 图片；扩展：折叠 `<details [open]><summary>…</summary> … </details>`，提示 `<aside>图标 文字</aside>`，下划线 `<u>`，块内换行 `<br>`，空段落 `<br>`；单独一行指向 `.pdf` 的链接为 PDF 卡片，指向 `.md` 的为子页面链接。
- `assets/<uuid>.<扩展名>` 存拖入或粘贴的图片、PDF 副本。`order.json` 仅记多于一项的层顺序（父路径 → 名字数组），缺失或无法解析时按名字排序。
- 编辑停 0.5 秒写盘，切页、关窗、退出立即写盘；删除页面移到系统废纸篓。

## 书房 `modules/Books/`

- `shelf.json`：`books[]` 含 `id`、`title`、可选 `author`、`pages`（总页数）、`addedAt`、可选 `openedAt`、可选 `page`（从 0 起，未读省略）；日期 ISO 8601。
- `<id>/book.pdf` 书本身；`<id>/cover.png` 首页缩略图缓存。
- `shelf.json` 无法解析时改名为 `shelf.corrupt-<时间戳>.json` 并以空书架打开；移除一本书删除其 `<id>/` 目录。
