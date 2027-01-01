# 进阶：直接生成 .eprj3 文件 & 排障

## A. 什么时候走"直接写文件"路线

- 用 API 建工程骨架 + 写业务记录，适合批量生成/代码评审/版本管理；
- **日常编辑一律走 API**（编辑器对 `.eprj3` 双向同步，并发改盘会冲突/损坏）。

## B. `.eprj3` 目录结构

```
MyBoard/
├── MyBoard.eprj3                 # 索引/元数据
├── sch/<原理图名>/<页名>.esch2    # 页面源码
│   ├── <原理图名>.ecfg / .evar
├── pcb/<PCB名>.epcb2
└── panel/<面板名>.epan2
```
文件名 = 文档名。`createProject()` 不创建文档，默认文档由编辑器首次打开时生成。

## C. 记录格式

```
{"type":"<type>","ticket":<逻辑时钟>,"id":"<id>"}||{<payload>}|
```
- 外壳与 payload 用 `||`；行尾是 `|` + `LF`（不是 CRLF）。
- 一个 `.esch2` 内含多个文档，每个以 `DOCHEAD` 开头：`SYMBOL → FOOTPRINT → DEVICE → BLOB → SCH_PAGE`，写入顺序与编辑器一致。
- 查字段：`lceda-pro doc format --class-name TMSchComponent`（必须逐字段读，很多 `required:true`）。

常见类型映射：

| 内容 | 类型 |
|---|---|
| 原理图元件 | `TMSchComponent` |
| 原理图属性 | `TSchAttr` |
| 导线组 / 单段 | `TWire` / `TSchLine` |
| PCB 元件 / 属性 | `TMPcbComponent` / `TPcbAttr` |
| 焊盘网络 | `TPadNetWire` |
| PCB 走线 / 板框 | `TPcbLine` / `TPcbPoly` |
| 各类 id | `TElementId` / `TSingletonElementId` / `TKeyedElementId` / `TCompositeElementId` |

PCB 业务记录：`NET`（id 形如 `["NET","VCC"]`）、`COMPONENT`（`layerId 1` 顶层）、`ATTR`、`PAD_NET`（id `["PAD_NET",组件id,焊盘号,焊盘局部id]`，最后一段必须匹配 FOOTPRINT 中 PAD 行 id）、`POLY`（板框 `layerId:11`）、`LINE`（走线，带 `netName/layerId/startX/endX/width`）。

## D. 三条硬规则 + 校验

1. `COMPONENT.partId` 必须指向某 `SYMBOL` 文档里的 `PART` 行 id（如 `0603WAF1001T5E.1`）
2. `id` 文档内唯一（普通图元 16 位小写十六进制，但也有键式/单例/复合形式）
3. `ticket` 文档内唯一，且**元件 ticket < 其属性 ticket**

其他：
- 库文档（SYMBOL/FOOTPRINT/DEVICE）**必须从编辑器导出后复用**，不要手写；
- 文件角度：`rotation = (360 - API angle) % 360`；
- `TMSchComponent.attrs` 恰好 6 个键，每个键在磁盘上是一个 JSON 字符串，不含 `pinClass`/`differentialPairClass`；
- 写盘前必跑：`lceda-pro format validate --file x.esch2`（看 `value.ok` / `value.problems`；有 ERROR 时顶层 ok 仍可能 true）。

写后验证：等编辑器重载 → 读对象数量、网表、DRC、截图；数量不符就重写。

## E. 排障表

| 症状 | 处理 |
|---|---|
| 命令找不到 | 用绝对路径，或把安装目录加进 PATH |
| `doctor` connected:false | 没运行中的编辑器；让用户打开客户端，或 `open` |
| `versionMatch:false` | 重启编辑器；持续出现则升级客户端 |
| `invoke` ok:true 但没数据 | 看 `value`；核对 session 是否指向正确工程/文档 |
| `ENAMETOOLONG` | 改 `--code-file` |
| `PERSIST_TIMEOUT` | timeoutMs 提到 120000 重试；`PERSIST_FAILED` 不重试；`INTERNAL_ERROR` 真错 |
| `SESSION_RELOADING` | mode switch 重载中，等就绪 / 重开工程 |
| `MODE_SWITCH_LOCKED` | 用户 GUI 窗口不能切模式；用 CLI `open` 新会话 |
| `NEED_SESSION` | 补 `--session` |
| `INVALID_PARAM` | 用 `doc api` 核对参数（如 ultra-fast 的 layer 字段） |
| `doctype(0) not support check sch drc` | 没开原理图页 |
| `SHOWDANDLING` | 导线漏传 `net` |
| 自动布线 completed 但无走线 | 元件不在板框内 |
| 保存 bool false | 目录未建 / 缺 fileName / 路径不可写 / 超出用户窗口白名单 |
| PowerShell 拿不到 stdout | 用 bash（Git Bash），或 `| Out-String` / `Start-Process -Wait -RedirectStandardOutput` |
| `--help` 与在线文档不一致 | 以本机 `--help` 与 `doc api` 为准 |

## F. Shell 注意

- 优先 bash；路径含空格加引号；JSON 参数用单引号包裹。
- `--args` 传 JSON 对象，非对象被拒。
- 大参数写临时文件，`--args-file` 仅 Run API Gateway 的 bridge.mjs 有，内置 CLI 用 `--args`。
