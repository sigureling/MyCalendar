# PaperRec（论文文献库）

MyCalendar 的独立 PDF 文献库：导入、分类、推荐与撤销。界面与后台都在 `features/PaperRecFeature/`，在 App 进程内运行，只用 Apple 系统框架，不依赖任何外部文献软件。

本目录的数据（真实数据，不进 git，不作测试输入）：

- `library/library.sqlite`：文献、分类、成员关系与撤销日志（结构版本 4）。
- `library/files/<md5>.pdf`：PDF，按内容哈希存放，相同内容只存一份。
- `library/trash/<id>.pdf`：删除文献时移入的 PDF，撤销时移回。
- `library/.lock`：单实例锁。
- `library/migration-report.json`：从旧文献软件迁入时的核对报告。

用法见 [README](../../README.md#数据与论文)，模块边界与写入规则见 [AGENTS](../../AGENTS.md#论文)，存储结构见 [DATA_FORMAT](../../docs/DATA_FORMAT.md)。
