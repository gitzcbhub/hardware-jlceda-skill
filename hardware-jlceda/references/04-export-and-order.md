# 导出制造文件 / 下单 / 文件保存

## 保存产物的通用写法

```javascript
const dir = 'C:/Users/<你>/WorkBuddy/<任务>/outputs/';
await eda.sys_FileSystem.createDirectoryInFileSystem(dir);     // 必须，save 不建目录
const ok = await eda.sys_FileSystem.saveFileToFileSystem(dir, file, file.name);  // uri 以 / 结尾 → fileName 必填
if (!ok) throw new Error('写入失败: ' + file.name);
```

- 同名文件**静默覆盖**；要保留旧版就换目录，或先 `existsPathInFileSystem(uri)`。
- `file.name` 可能不带扩展名，自己补（如 `.gerber`、`.xlsx`）。
- 路径**一律正斜杠**。CLI 打开的会话不受路径白名单限制，用户 GUI 窗口受白名单约束。
- 返回布尔值必须检查；`false` = 没写进去。

## 制造文件导出

```javascript
// 原理图侧
const bom  = await eda.sch_ManufactureData.getBomFile('Board-BOM', 'xlsx');       // 'csv' | 'xlsx'
const net  = await eda.sch_ManufactureData.getNetlistFile('Board-NET', 'Protel2');
const png  = await eda.sch_ManufactureData.getPngFile('Schematic', { width: 1400 });

// PCB 侧
const gerber = await eda.pcb_ManufactureData.getGerberFile('Board-Gerber');
const bomPcb = await eda.pcb_ManufactureData.getBomFile('Board-BOM', 'xlsx');
const pnp    = await eda.pcb_ManufactureData.getPickAndPlaceFile('Board-PnP', 'csv');
const step   = await eda.pcb_ManufactureData.get3DFile('Board', 'step', ['Component Model'], 'Outfit', true);
const pdf    = await eda.pcb_ManufactureData.getPdfFile('Board', /* 参数按 doc api */);
const ibom   = await eda.pcb_ManufactureData.getInteractiveBomFile('Board-iBOM' /* 按 doc api */);
```

- 导出返回 `File` 或 `Blob`；要经 JSON 回传就转 Base64（`FileReader.readAsDataURL` 取逗号后部分）。
- **BOM / 坐标文件是 UTF-16 LE + TSV**：AI 自己读时按 utf-16 解码、按 `\t` 切；不是 UTF-8 逗号。
- 方法名以 `doc api --class-name PCB_ManufactureData` / `SCH_ManufactureData` 为准。

## 下单（必须先得到用户点头）

| 类型 | API |
|---|---|
| PCB 制板 | `eda.pcb_ManufactureData.getPcbOrderUrl()` |
| BOM / 元器件 | `eda.sch_ManufactureData.getComponentsOrderUrl()` 或 `eda.pcb_ManufactureData.getComponentsOrderUrl()` |
| SMT 贴片 | `getSmtComponentsOrderUrl()`（PCB 或 SCH） |
| Layout 服务 | `getLayoutOrderUrl()` |
| 3D 外壳 | `get3DShellOrderUrl()` |

- 这些 API **静默运行**：不弹窗、跳过 DRC、自动确认、生成订单数据，返回订单 URL；不满足条件返回 `undefined`。
- 打开方式：`eda.sys_Window.open(url, '_blank')`（同步、无返回）。
- **不要用 `place*Order` 系列**（交互式、beta）。
- 流程：先导出 → 展示 DRC/BOM 摘要给用户确认 → 用户明确同意后再生成/打开链接。
- 不操作账号时，交付 Gerber + BOM + 坐标文件本身就是完整交付。

## 交付清单建议

1. `outputs/`：Gerber 压缩/目录、BOM.xlsx、PickAndPlace.csv、（可选）STEP、原理图 PDF/PNG、PCB 渲染 PNG
2. `outputs/design-report.md`：DRC 结论、层数/尺寸、关键网络线宽、器件清单摘要、已知风险
3. 对话里给出关键结论和文件路径，不要只贴原始 JSON
