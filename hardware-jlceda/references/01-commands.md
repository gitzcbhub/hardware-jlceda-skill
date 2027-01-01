# CLI 命令速查（lceda-pro V4.1.148 实测）

可执行文件：`lceda-pro.exe`（GUI 与 CLI 同一个二进制）。安装器会把它加入 PATH；未加入就用绝对路径。

## 全局 / 基础

| 命令 | 作用 |
|---|---|
| `lceda-pro --help` | 命令总览（首行是产品名+版本） |
| `lceda-pro <cmd> --help` | 子命令帮助，**以本机输出为准** |
| `lceda-pro --search <query>` | 模糊找命令 |
| `lceda-pro doctor` | 端点探测：`connected` / `bridgeVersion` / `versionMatch` |
| `lceda-pro --mcp stdio` | MCP stdio 服务（工具：`lceda-pro.help` / `discover` / `call`） |
| `lceda-pro --mcp http --port 3030 [--host 127.0.0.1] [--token x] [--cors <origin>]` | MCP HTTP 服务；暴露到 localhost 外必须带 token |

`doctor` 返回示例：
```json
{"ok":true,"value":{"endpoint":"JLCEDAPro76edf852","connected":true,"bridgeVersion":"4.1.148.7025a4ca","versionMatch":true,"resultChannel":true},"logs":[],"durationMs":216}
```

## 会话

| 命令 | 说明 |
|---|---|
| `lceda-pro open [--path <工程>] [--headless true\|false] [--mode online\|half_offline\|offline]` | 新建会话，返回 `sessionId`；默认 headless；`--no-headless` 显示窗口 |
| `lceda-pro session list` | 列全部会话（`origin: cli\|user`、`path`、`title`、`mode`、`status`） |
| `lceda-pro session close --session <id> [--destroy]` | 关闭；CLI 开的可见窗口要 `--destroy` 才关窗；**用户自己开的窗口会被销毁** |
| `lceda-pro session abort --session <id>` | 强杀，未保存内容丢失；仅用于卡死 |
| `lceda-pro stop` | 优雅停服务 |

- `open` 每次都新建会话+窗口；**不要重复 open**，复用已有 sessionId。
- 用户已在 GUI 打开的工程，直接 `session list` 拿 `origin:"user"` 的 id 用。

## 运行模式

| 命令 | 说明 |
|---|---|
| `lceda-pro mode query [--session <id>]` | 查询全局或单会话模式 |
| `lceda-pro mode switch --session <id> --target online\|half_offline\|offline` | 只能切 CLI 打开的会话；会重载窗口，期间调用返回 `SESSION_RELOADING`；用户 GUI 窗口返回 `MODE_SWITCH_LOCKED` |

半离线/全离线模式下数据目录默认 `%USERPROFILE%\Documents\LCEDA-Pro`，`config.json` 的 `APP_PROJECT_DIR` 是工程目录列表；实际路径用 `eda.sys_FileSystem.getEdaPath()`。

## 执行代码（核心）

```
lceda-pro invoke --session <id> [--code <js> | --code-file <file|->] [--fn <name>] [--args '<json>'] [--ext-uuid eda] [--timeout <ms>]
```

- `--code` 是 **async 函数体**，`return` 的结果序列化为 `value`；变量不跨调用保留。
- 参数用 `__CLI__.args`（必须是 JSON 对象）。
- `--timeout` 默认 60000，最大 86400000；**超时不打断代码**，只是丢掉结果。
- Windows `--code` 约 32KB 上限，超了 `ENAMETOOLONG` 且无 JSON 包络 → 用 `--code-file`。
- 每调用 `--ext-uuid` 默认 `eda`。

## 文档查询（写代码前的必做动作）

| 命令 | 说明 |
|---|---|
| `lceda-pro doc api` | 列出全部类（`DMT_` 文档树 / `SCH_` 原理图 / `PCB_` PCB / `LIB_` 库 / `SYS_` 系统 / `E*_` 枚举） |
| `lceda-pro doc api --search <英文关键词>` | 找类，返回 `matchedMethods` |
| `lceda-pro doc api --class-name <类>` | 列该类的 `callPath` 与方法 |
| `lceda-pro doc api --class-name <类> --method-name <方法>` | 完整签名（params/returns/isAsync/example） |
| `lceda-pro doc external --session <id> [--class-name <组>]` | 扩展注入的 API（需会话） |
| `lceda-pro doc format [--class-name TMSchComponent]` | 设计文件格式字段说明 |
| `lceda-pro format validate --file <x.esch2> [--lenient] [--no-schema]` | 校验手写的 eprj3 源文件 |

类 → `callPath` 前缀规则：`DMT_Project` → `eda.dmt_Project`，`SCH_SourcePrimitiveComponent` → `eda.sch_SourcePrimitiveComponent`。

## 其余

| 命令 | 说明 |
|---|---|
| `lceda-pro functions [--session <id>]` | 列会话可见的扩展 |
| `lceda-pro auth status` | 只读登录态：`logged_in` / `logged_out` / `unknown`（unknown ≠ 未登录） |
| `lceda-pro extension install/uninstall/set-status` | 改客户端扩展，**必须先经用户同意**；返回 true 只代表操作开始 |
| `lceda-pro activate` | 把服务窗口唤起并聚焦 |

## 返回值包络

```json
{"ok":true,"value":{},"logs":[],"durationMs":12}
{"ok":false,"error":{"code":"EXECUTION_ERROR","message":"..."}}
```

- 每步只看顶层 `ok` 不够：`invoke` 的 `ok:true` 只代表代码执行，**业务结果在 `value`**。
- `format validate` 的 `ok:true` 可能配 `value.ok:false`。
- `saveFileToFileSystem` 返回 bool，必须检查。
