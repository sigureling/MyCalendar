# 旅行 AI 规划

规划或修改旅行时不改代码、不构建、不直接编辑 `modules/Travel/data.json`，只用 `./scripts/travel.sh`：

- `list`（旅行与地点 ID）、`show <旅行>`（输出计划 JSON）只读；`plan <计划.json>` 新建、`modify <旅行ID或名称> <计划.json>` 改写。先 `--dry-run` 给用户看，再写入；计划文件放 `$TMPDIR`。
- 命令强制：只追加新地点，不改删已有地点与其他旅行。改局部时以 `show` 输出为底稿原样提交其余字段。已打开的旅行窗口立即刷新。

```json
{
  "name": "苏格兰高地 7 日",
  "startDate": "2027-06-01",
  "endDate": "2027-06-07",
  "stops": [
    { "placeID": "EE2658D7-…", "nights": 1, "notes": "…",
      "transportToNext": { "mode": "train", "notes": "ScotRail 爱丁堡 → Fort William，约 5 小时" } },
    { "place": { "name": "Glencoe", "latitude": 56.6826, "longitude": -5.1023,
                 "address": "Glencoe, Highland, Scotland", "countryCode": "GB", "region": "Scotland" },
      "nights": 2, "notes": "Pap of Glencoe 徒步 4 小时（中等）\n雨天备用：游客中心" }
  ],
  "lodging": { "1": "Edinburgh Old Town 公寓", "2": "Clachaig Inn", "3": "Clachaig Inn" }
}
```

- 每站三选一：`stopID`（本旅行已有站，仅 modify）、`placeID`（已有地点）、`place`（新地点，同名且 2 km 内自动复用）。坐标查 Wikipedia 或 OpenStreetMap，不估；`countryCode` 为 ISO 两位，英国另填 `region`（England / Scotland / Wales / Northern Ireland）。
- 日期 `yyyy-MM-dd` 可省，结束不早于出发；`nights` 0–90（默认 1），总和尽量等于天数差。`lodging` 键为第几晚（`"1"` = 出发当晚），省略即清空，改晚数或顺序后须核对。`mode`：train / flight / bus / car / walk / bike，省略为未定。多余字段报错。
- **偏好**：自然景观优先（山湖海岸、国家公园、徒步），城市只作枢纽；节奏宽松，留天气备用日。备注写清看点、步道长度与难度、住宿、装备、最佳时间、雨天备用。
- **来源**：官方旅游局与国家公园网站、Walkhighlands、AllTrails、Komoot、Wikivoyage；交通 Seat 61、Rome2Rio；天气 Met Office、yr.no。季节、票价、时刻注明来源并提醒出行前核实。
