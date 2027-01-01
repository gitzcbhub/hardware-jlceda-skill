# 原理图工作流（Source API 骨架）

> 写完任何代码前，用 `lceda-pro doc api --class-name <类> --method-name <方法>` 核对字段名；不同版本可能有差异。

## 1. 建工程并拿到上下文

```javascript
// 01_create_project.js —— --args '{"name":"便携播放器","id":"music-player"}'
const a = __CLI__.args;

const uuid = await eda.dmt_Project.createProject(
  a.name,            // friendlyName（显示名）
  a.id,              // projectName：只能小写字母/数字/连字符，唯一
  undefined, undefined, undefined, undefined,
  eda.EDMT_ProjectFileFormat ? eda.EDMT_ProjectFileFormat.EPRJ3 : undefined
);
if (!uuid) return { ok: false, stage: 'createProject' };

await eda.dmt_Project.openProject(uuid);
await eda.dmt_Project.waitForReady();

// 新工程首次打开会自动生成默认 Board / 原理图页 / PCB，轮询等它出现
let info = null;
for (let i = 0; i < 30; i++) {
  info = await eda.dmt_Project.getCurrentProjectInfo();
  if (info && info.data && info.data[0] && info.data[0].schematic) break;
  await new Promise(r => setTimeout(r, 500));
}
const board = info.data[0];
const ctx = {
  projectId: info.uuid,
  schematicName: board.schematic.name,
  pageName: board.schematic.page[0].name
};
return { ok: true, uuid, ctx, boardKeys: Object.keys(board) };
```

`ctx` 里的 `projectId/schematicName/pageName` 要带到**每次** Source 调用里。每个 invoke 是独立函数体，`ctx` 不会保留 → 每次重新读 `getCurrentProjectInfo()`，或通过 `--args` 传。

## 2. 查器件

```javascript
const libUuid = await eda.lib_LibrariesList.getSystemLibraryUuid();      // 系统库
const fuzzy  = await eda.lib_Device.search('0603WAF1001T5E');            // 模糊
const exact  = await eda.lib_Device.getByLcscIds(['C25804', 'C21190']);   // 精确（立创编号）
// 返回结果里带 supplierId / symbol / footprint / 3D 模型
```

- 常用参考：`0603WAF1001T5E` = C21190 1kΩ 0603；`0603WAF1002T5E` = C25804 10kΩ 0603；`CC0603KRX7R9BB104` = C14663 100nF。
- 半离线模式查系统库会联网（需要账号登录，先用 `auth status` 看）。

## 3. 放器件 + 读引脚

```javascript
const r = await eda.sch_SourcePrimitiveComponent.add({
  ...ctx,
  libraryUuid: libUuid,
  name: '0603WAF1001T5E',
  x: 400, y: 610,               // 单位 10mil，原点左下，Y 向上；这是器件锚点不是本体中心
  designator: 'R1',
  rotation: 90,                 // API 逆时针为正
  mirror: false
});
// r.ok === true 才拿到 r.value.primitiveId

const geo = await eda.sch_SourcePin.getGeometry({ ...ctx, primitiveId: r.value.primitiveId });
// 每个引脚 { side, length, direction, bodyBBox } —— 连接点一律从这里算，绝不手算
```

- `properties` 里**不要**放 `Symbol`/`Device`/`Footprint`/`Unique ID` 内部键（会被拒）；回传 `get` 结果前先剥离。
- 批量：每批 20–25 个元件，分批 invoke。

## 4. 网络标志

```javascript
await eda.sch_SourcePrimitiveComponent.addNetFlag({
  ...ctx, type: 'Power' /* 'Power' | 'Ground' */, net: 'VCC',
  x: 380, y: 560, rotation: 0, mirror: false
});
```

## 5. 导线

```javascript
await eda.sch_SourcePrimitiveWire.add({
  ...ctx,
  line: [x1, y1, x2, y2],   // 折线点序列；只能水平/垂直
  net: 'VCC'                // 必填！每组线都传，否则网表分裂 + SHOWDANDLING
});
```

要点：
- Source **不做端点吸附**，端点必须与 `getGeometry()` 的连接点完全相等；
- 导线"穿过"引脚不算连接，必须端点落在引脚连接点；
- T 形连接：先把已有导线拆成两段再分别接；
- 同一网络的不同线段必须用同一个 `net` 字符串。

## 6. 保存 + 验证

```javascript
// 写入磁盘屏障
await eda.sch_SourceDocument.waitForPersistReady({ projectId: ctx.projectId, timeoutMs: 60000 });
// PERSIST_TIMEOUT → timeoutMs 提到 120000 重试；PERSIST_FAILED 不重试；{notApplicable:true} 视为成功

// 立即验证（Source 数据）：get / getGeometry
const comps = (await eda.sch_PrimitiveComponent.getAll()).map(c => c.getState_Designator());
```

## 7. 打开页面 → DRC → 网表 → BOM → 截图

```javascript
// 先找页面 uuid：从 getCurrentProjectInfo() 的 board.schematic.page[0].uuid
const tab = await eda.dmt_EditorControl.openDocument(pageUuid);
await eda.dmt_EditorControl.waitForDocumentReady(tab /* tabId，按 doc api 实际返回字段 */);

await eda.sch_Document.save();
await eda.sch_Document.waitForAllDocsConsistent({ timeoutMs: 60000 });

const drc = await eda.sch_Drc.check(true, false, true);   // strict, ui, verbose
const nf  = await eda.sch_ManufactureData.getNetlistFile('NET', 'Protel2');
const bom = await eda.sch_ManufactureData.getBomFile('BOM', 'csv');
const png = await eda.sch_ManufactureData.getPngFile('Schematic', { width: 1400 });
return { drc, net: nf && (await nf.text()).slice(0, 2000), bomName: bom && bom.name };
```

- `drc.passed === false` 先看 `violations`：`ATTRMATCHCODE(warn)` 之类只是属性警告。
- 没打开原理图页就 DRC → `doctype(0) not support check sch drc`。
- File/Blob 转 Base64（要 JSON 返回时）：
```javascript
function toB64(b){ return new Promise(res => { const fr = new FileReader(); fr.onload = () => res(String(fr.result).split(',')[1] || ''); fr.readAsDataURL(b); }); }
```

## 8. 坐标速记

| 域 | 单位 | 原点 |
|---|---|---|
| 原理图 | 10 mil | 图纸左下角，Y 向上（A4 = 1170 × 825） |
| PCB | mil | 左下角，`layerId 1` 顶层，`11` 板框层 |
| 角度 | 度 | API 逆时针；文件里 `rotation = (360 - API) % 360` |
