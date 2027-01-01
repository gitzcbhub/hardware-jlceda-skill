---
name: hardware-jlceda
description: 用嘉立创EDA专业版（EasyEDA Pro / lceda-pro）完成硬件设计：新建工程、查库选型、画原理图、PCB 布局布线、DRC、导出 Gerber/BOM/坐标文件、生成下单链接。当用户提到 嘉立创、立创EDA、EasyEDA、画板、原理图、PCB、封装、布线、DRC、Gerber、BOM、贴片坐标、打样下单 时使用。基于桌面客户端内置 CLI（lceda-pro）驱动运行中的编辑器，无需扩展桥接。
---

# 硬件设计 · 嘉立创EDA专业版

通过嘉立创EDA专业版**桌面客户端内置 CLI**（`lceda-pro`，V4.1.70+）驱动正在运行的编辑器。底层是 `invoke` 在编辑器里执行一段 async JavaScript，可调用完整的 `eda` 扩展 API。

> 浏览器版 / 在线版不支持本流程；只有桌面客户端有本地 bridge。

## 0. 先做环境自检（每次任务开头）

```bash
# 1) 定位可执行文件：常见 D:\softwore\lceda-pro\lceda-pro.exe 或 C:\Program Files\lceda-pro\lceda-pro.exe
which lceda-pro || ls "/d/softwore/lceda-pro/lceda-pro.exe" "/c/Program Files/lceda-pro/lceda-pro.exe" 2>/dev/null

# 2) 端点探测：connected=true 表示已有编辑器窗口在运行
"$L" doctor

# 3) 找现成会话（GUI 用户自己开的窗口 origin=user，直接复用，不要新开）
"$L" session list
```

- `connected:false` → 编辑器没开。让用户手动打开客户端，或由你 `open` 一个新会话。
- 复用会话：`S=<sessionId>`，之后所有命令带 `--session $S`。
- **绝不关闭/abort 用户自己开的会话**（`origin:user`）。只有自己 `open` 的才可 `session close --destroy`。

## 1. 铁律（违反就地翻车）

1. **不猜 API**。写任何代码前先查：`"$L" doc api --search <英文关键词>` → `--class-name <类>` → `--method-name <方法>`。旧文档/示例可能过时，以本机为准。
2. **不猜引脚坐标**。一律 `eda.sch_SourcePin.getGeometry()` 读回。
3. **检查返回值**。每条命令看顶层 `ok`；`invoke` 的 `ok:true` 只代表"代码跑完了"，必须再看 `value` 里的业务结果（如 `value.ok`、`value.primitiveId`、保存返回的 `true/false`）。
4. **不手写 `.eprj3` 内部文件**做日常编辑（编辑器双向同步会冲突）；只有"批量生成/代码化建工程"才走 `doc format` + `format validate` 路线。
5. **不自行下单**。订单 URL API 会生成真实订单数据，必须先经用户确认；默认只返回 URL。
6. **写文件前确认路径**。`saveFileToFileSystem` 会静默覆盖且不建目录：先 `createDirectoryInFileSystem`，路径用正斜杠，产物优先落在工程目录 / 用户工作区。
7. **批量元件分批**（每批 20–25 个），大代码用 `--code-file`（Windows `--code` 上限约 32KB，超了报 `ENAMETOOLONG` 且无 JSON）。
8. **Shell 用 bash**（Git Bash 可直接跑并捕获 stdout）；PowerShell 捕获不到它的 stdout。
9. **等待用屏障，不用 sleep**（见 §4）。
10. 每一步的返回 JSON 落盘留证（放工作区 `outputs/` 或 `logs/`）。

## 2. 标准流程：需求 → 可下单的板子

```
环境自检 → 建/开工程 → 查库选型 → 画原理图 → 网表+DRC → 开 PCB → 板框 → 导入变更 → 摆件 → 布线 → PCB DRC → 导出制造文件 → (确认后)下单
```

### 2.1 工程与文档
- `DMT_Project.createProject(friendlyName, projectName, ...)`，`projectName` 只能小写字母/数字/连字符；`fileFormat` 传 `EDMT_ProjectFileFormat.EPRJ3`（半离线/离线模式）。
- 然后 `openProject(uuid)` → `waitForReady()` → **轮询** `getCurrentProjectInfo()`，等默认的 Board / 原理图页 / PCB 出现——**首次打开编辑器会自动建好默认文档，别重复创建**。
- 拿到 `projectId`、`schematicName`、`pageName`（是名称不是 UUID）；文档 UUID 用 `getCurrentProjectInfo()` 里对应节点的 uuid。
- 具体代码骨架见 `references/02-schematic-workflow.md`。

### 2.2 查库选型
- 系统库 UUID：`LIB_LibrariesList.getSystemLibraryUuid()`。
- 模糊搜索：`LIB_Device.search(keyword)`；**精确按立创商城编号**：`getByLcscIds(['C25804'])`；批量：`batchSearchDevices()`。
- 半离线模式查系统库会联网，带真实封装与 3D 模型。选型时把 立创编号 / 阻容值 / 封装 / 库存 一起报给用户。

### 2.3 原理图（首选 Source API：快、不重绘画布、几何精确）
- 放器件：`eda.sch_SourcePrimitiveComponent.add({...ctx, libraryUuid, name, x, y, designator, rotation, mirror})`
- 网络标志：`sch_SourcePrimitiveComponent.addNetFlag({...ctx, type:'Power'|'Ground', net, x, y, rotation, mirror})`
- 导线：`sch_SourcePrimitiveWire.add({...ctx, line:[x1,y1,x2,y2,...], net:'VCC'})`
  - **每段都必须带 `net`**，否则网表分裂并报 `SHOWDANDLING`；
  - 端点必须与 `getGeometry()` 的连接点**完全相等**，Source 不做吸附；T 形连接先把已有线拆两段；
  - 线只能水平/垂直；导线只是"穿过"引脚不算连接。
- 不要往 `properties` 里塞 `Symbol`/`Device`/`Footprint`/`Unique ID` 等内部键。
- 写完：`waitForPersistReady({projectId})`（`PERSIST_TIMEOUT` 提高 timeoutMs 到 120000 重试），再用 Source `get` 验证。

### 2.4 验证：网表 + DRC（必须打开页面）
```javascript
// 先 DMT_EditorControl.openDocument(pageUuid) + waitForDocumentReady(tabId)
await eda.sch_Document.save();
await eda.sch_Document.waitForAllDocsConsistent({ timeoutMs: 60000 });
const drc = await eda.sch_Drc.check(true, false, true);   // strict=true, ui=false, verbose=true
const net = await eda.sch_ManufactureData.getNetlistFile('NET', 'Protel2');
```
- `passed:false` ≠ 一定连错：看 `violations`（`ATTRMATCHCODE(warn)` 只是属性警告）。
- 没开页面就 DRC → `doctype(0) not support check sch drc`。

### 2.5 PCB
1. `openDocument(pcbUuid)` + `waitForDocumentReady(tabId)`。
2. **板框**：`pcb_MathPolygon.createPolygon([x,y,'L',...])` → `pcb_PrimitivePolyline.create('', 11, poly, 10, false)`（`layerId 11` = 板框层）。
3. **导入原理图变更**：`eda.pcb_Document.importChanges(undefined, true)`（`force=true` 跳过确认框）。仅当 PCB 与同一 Board 下原理图关联时可用。
4. **摆件**：导入后元件落在板框外，必须 `pcb_PrimitiveComponent.getAll()` + `modify(primitiveId, {x, y})`（mil）挪进板内——**元件在板外时自动布线会报 completed 但一条线都不出**。
5. **布线**：`eda.pcb_Document.startAutoRouting({ optimization: 2 })`（ULTRA_FAST），拿到 `jobId` 后轮询 `getAutoJobStatus(jobId)`；只有 `state:'completed'` 才提交几何。也能用 `pcb_Document.routeTracks` 手工走线。ultra-fast 会忽略 `RoutingNets`/`cornerStyle`/`layers`/`ignoreNets`，网络范围走 `engineConfig.classes`/`skipNets`。
6. **PCB DRC**：`eda.pcb_Drc.check(true, false, false)`，失败用 `checkDetailed()`。
7. 截图：`zoomToBoardOutline()` + `getCurrentRenderedAreaImage(pcbTabId)`，把图给用户看。

### 2.6 导出制造文件（落到工作区目录）
```javascript
const dir = 'C:/.../outputs/';
await eda.sys_FileSystem.createDirectoryInFileSystem(dir);
const gerber = await eda.pcb_ManufactureData.getGerberFile('Board-Gerber');
const bom    = await eda.pcb_ManufactureData.getBomFile('Board-BOM', 'xlsx');
const pnp    = await eda.pcb_ManufactureData.getPickAndPlaceFile('Board-PnP', 'csv');
// saveFileToFileSystem(dir, file, file.name) —— uri 以 / 结尾时 fileName 必填；逐个检查布尔返回值
```
- `file.name` 可能没扩展名，自己补；同名静默覆盖。
- 还有 `get3DFile`(STEP)、`getPdfFile`、`getNetlistFile`、`getInteractiveBomFile`。
- 先 `doc api --class-name PCB_ManufactureData` 核实方法名。

### 2.7 下单（需用户确认）
`eda.pcb_ManufactureData.getPcbBoardOrderUrl()` / `getSmtComponentsOrderUrl()` / `getComponentsOrderUrl()` / `getLayoutOrderUrl()`。这些**静默**生成真实订单数据、跳过 DRC 确认；返回 URL 后用 `eda.sys_Window.open(url,'_blank')` 打开（同步、无返回）。**不要用 `place*Order` 系列**（交互式 beta）。

## 3. 最小调用模板

```bash
L="/d/softwore/lceda-pro/lceda-pro.exe"        # 按实际路径替换
S=$( "$L" session list | python -c "import sys,json;print(json.load(sys.stdin)['value'][0]['sessionId'])" )
# 轻量代码内联；长代码写文件后 --code-file
"$L" invoke --session "$S" --code-file ./step.js --args '{"k":1}'
```

```javascript
// step.js —— 注意：整体是一个 async 函数体，用 return 输出；变量不跨调用保留
const a = __CLI__.args;
const info = await eda.dmt_Project.getCurrentProjectInfo();
return { project: info ? info.uuid : null, got: a.k };
```

- 查 API：`"$L" doc api --search component` → `"$L" doc api --class-name SCH_Document` → `... --method-name save`
- 查文件格式：`"$L" doc format --class-name TMSchComponent`
- 校验手写源码：`"$L" format validate --file x.esch2`
- 超时：`--timeout 120000`（超时**不中断**已跑的代码，只丢结果）

## 4. 等待屏障（四个别混用）

| 屏障 | 等什么 | 何时用 |
|---|---|---|
| `SCH_SourceDocument.waitForPersistReady({projectId})` | Source 写入磁盘 | 写完 Source 后、读盘/关工程/交接文件前 |
| `SCH_Document.waitForAllDocsConsistent()` | 画布/拓扑重建 | 原理图 DRC、网表、查询前；PCB 激活时返回 ok:false（不可用） |
| `DMT_Project.waitForReady()` | 项目树填充 | create/openProject 之后 |
| `DMT_EditorControl.waitForDocumentReady(tabId)` | 某文档打开 | openDocument 之后、交互前 |

## 5. 常见错误速查

| 现象 | 原因/处理 |
|---|---|
| `EXECUTION_ERROR` | 看 `error.message` |
| `ENAMETOOLONG` | `--code` 太长 → `--code-file` |
| `PERSIST_TIMEOUT` | 超时调到 120000 重试；`PERSIST_FAILED` 不重试 |
| `doctype(0) not support check sch drc` | 没开原理图页 → openDocument + waitForDocumentReady |
| `SHOWDANDLING` | 导线没传 `net` → 同网络每段都传 |
| `WINDOW_REQUIRED` / 会话混了 | 多窗口时明确 `--session`；`session list` 核对 |
| 自动布线 completed 但无走线 | 元件不在板框内 |
| 保存返回 false | 目录不存在 / 以 `/` 结尾没传 fileName / 路径不可写 |
| `invoke` 返回 ok:true 但没结果 | 查 `value`；确认项目/文档已打开、session 正确 |

## 6. 参考文件

- `references/01-commands.md` —— CLI 命令全集与参数
- `references/02-schematic-workflow.md` —— 原理图 Source API 完整代码骨架
- `references/03-pcb-workflow.md` —— PCB 布局布线与验证骨架
- `references/04-export-and-order.md` —— 导出 / 下单 / 文件保存
- `references/05-format-and-troubleshoot.md` —— 直接写 .eprj3 格式（进阶）与排障
- `references/06-ecosystem.md` —— GitHub 生态调研（哪些现成 skill / MCP 可复用）

## 7. 与 Run API Gateway 扩展的关系

装了 `Run API Gateway` 扩展（MCP 端口 49800–49809、`easyeda-gateway` 技能）也能用，但**桌面客户端优先用本技能的内置 CLI**：更快、更稳、更省 token。两者别同时驱动同一个工程。扩展的排障关键词：`%LOCALAPPDATA%\easyeda-gateway`、`bridge.mjs status`、`eda_context`。

## 8. 与用户协作

- 开工前只问必要信息：要做什么板、目标功能/接口、是否新建工程、尺寸/层数约束、是否要下单。**不要虚构器件型号和参数**。
- 大改动前先告诉用户"接下来会改哪些文档"；长耗时（自动布线、大量摆件）先说明。
- 交付时给出：原理图/PCB 截图、DRC 结论、BOM 摘要、导出文件路径清单。
