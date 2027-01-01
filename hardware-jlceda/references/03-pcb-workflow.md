# PCB 布局布线工作流

> 方法名与字段以 `lceda-pro doc api --class-name PCB_Document` 等为准；下面是经过验证的骨架。

## 0. 打开 PCB 文档

```javascript
const info = await eda.dmt_Project.getCurrentProjectInfo();
const board = info.data[0];
const pcbUuid = board.pcb.uuid;          // 字段名按 getCurrentProjectInfo 实际结构取
const tab = await eda.dmt_EditorControl.openDocument(pcbUuid);
await eda.dmt_EditorControl.waitForDocumentReady(tab);
return { pcbUuid, tab };
```

## 1. 板框（折线最稳）

```javascript
// 矩形 60mm × 40mm → 1mm = 39.3701 mil；坐标单位 mil
const w = 60 * 39.3701, h = 40 * 39.3701;
const poly = await eda.pcb_MathPolygon.createPolygon([0, 0, w, 0, w, h, 0, h, 0, 0, 'L']);
// 或者 createPolygon([x,y,'L', x,y,'L', ...]) 形式，按 doc api 返回值取几何
await eda.pcb_PrimitivePolyline.create('', 11, poly, 10, false);   // layerId 11 = 板框层
```
- 修改已有板框前先 `getAll` 读现状，不要假设 PCB 为空。

## 2. 导入原理图变更

```javascript
const r = await eda.pcb_Document.importChanges(undefined, true);   // force=true 跳过确认框
// 仅当 PCB 与同一 Board 下原理图关联时可用
```

## 3. 摆件：导入后必须挪进板框

```javascript
const comps = await eda.pcb_PrimitiveComponent.getAll();     // 读现状
// 逐个 modify(primitiveId, { x, y })，坐标单位 mil，坐标是元件锚点
await eda.pcb_PrimitiveComponent.modify(comps[0].primitiveId, { x: 1000, y: 800 });
```

- **陷阱**：元件留在板框外时自动布线照样报 `completed`，但一条走线都不会生成 → 必须回读走线数量确认。
- 布局原则见 `references/06-ecosystem.md` 里的 layout skill 可借鉴：按功能模块分区、接插件靠边、去耦电容贴电源脚、晶振/高速信号短路径、热敏感器件避热源。
- 批量移动记得包 `beginCommandGroup` / `commitCommandGroup`，失败可整体回滚。

## 4. 布线

### 自动布线（ultra-fast）

```javascript
const job = await eda.pcb_Document.startAutoRouting({ optimization: 2 });  // 2 = ULTRA_FAST
// 轮询
let st;
for (let i = 0; i < 60; i++) {
  st = await eda.pcb_Document.getAutoJobStatus(job.jobId);
  if (st.state === 'completed' || st.state === 'failed' || st.state === 'canceled') break;
  await new Promise(r => setTimeout(r, 1000));
}
const log = await eda.pcb_Document.getAutoJobLog(job.jobId);
return { state: st.state, progress: st.progress, result: log.result };
```

- `startAutoRouting` 立即返回 `{ jobId }`；`state`: `queued | running | completed | canceled | failed`。
- **只有 `completed` 才提交几何**；超时/失败/`cancelAutoJob()` 都会丢弃结果。
- ultra-fast 引擎 **忽略** `RoutingNets` / `cornerStyle` / `layers` / `ignoreNets`；要控网络用 `engineConfig.classes` / `skipNets`，非法 `layer` 字段 → `INVALID_PARAM`。
- 自动布线是长任务：先告知用户，`--timeout` 给足。

### 手工走线

```javascript
await eda.pcb_Document.routeTracks({ /* 导线点列 / 层 / 线宽，按 doc api 签名 */ });
```
按领域需求定线宽/间距：普通信号 6–10mil；电源按载流（1A ≈ 20–30mil 外层）；USB 差分 90Ω；晶振包地。

## 5. 覆铜 / 过孔（按需）

```javascript
const pour = await eda.pcb_MathPolygon.createPolygon([...boardPoly]);
await eda.pcb_PrimitivePour.create('', 1, pour, 10);            // 顶层铺铜，GND
await eda.pcb_PrimitiveVia.create(/* x, y, 孔径, 外径, 网络 */);
```
方法签名先查 `doc api --class-name PCB_PrimitiveVia`。

## 6. 验证

```javascript
await eda.pcb_Document.save();
const drc = await eda.pcb_Drc.check(true, false, false);        // 失败时用 checkDetailed()
const unrouted = await eda.pcb_Document.getUnroutedCount /* 或对应方法，按 doc api */;
const nets = await eda.pcb_Net.getAllNetsName();
const compCount = (await eda.pcb_PrimitiveComponent.getAll()).length;
return { drc, nets: nets.length, compCount };
```

- PCB DRC 会比对原理图与 PCB 网表：元件、焊盘网络一致即可通过。
- `passed:false` 时读 `violations`；常见：间距不足、未布线、丝印压焊盘。

## 7. 看图确认

```javascript
await eda.pcb_Document.zoomToBoardOutline();
const png = await eda.dmt_EditorControl.getCurrentRenderedAreaImage(pcbTabId);
// 用 sys_FileSystem 保存到工作区后给用户看
```
