# hardware-jlceda · 嘉立创EDA专业版 AI 硬件设计 Skill

给 AI Agent（WorkBuddy / Claude Code / Codex 等能跑终端的客户端）用的 **嘉立创EDA专业版（EasyEDA Pro / lceda-pro）** 硬件设计技能包：
从"说人话"到"原理图 → PCB → DRC → Gerber/BOM/坐标 → 下单链接"的完整操作规程。

核心思路：**不造轮子，直接用官方桌面客户端内置 CLI**（`lceda-pro`，v4.1.70+）驱动你正在运行的编辑器 —— 零插件、零端口、零 MCP 依赖、最省 token。

> 调研时间 2027-01-01，生态清单见 [`docs/ecosystem.md`](docs/ecosystem.md)。

---

## ✨ 这个 skill 做什么

| 能力 | 说明 |
|---|---|
| 环境自检 | 自动定位 `lceda-pro`，`doctor` 探活，复用你 GUI 里已打开的会话 |
| 查库选型 | 系统库模糊搜索 + 按立创商城编号（C25804 等）精确查询，带封装/3D/库存 |
| 原理图 | Source API 放置器件、网络标志、导线，`getGeometry()` 读引脚坐标，不靠猜 |
| 验证 | 打开页面 → 保存 → `waitForAllDocsConsistent` → DRC / 网表 / BOM / 渲染图 |
| PCB | 板框、导入变更、摆件进框、自动/手工布线、铺铜过孔、PCB DRC、截图 |
| 制造输出 | Gerber / BOM / 贴片坐标 / STEP / PDF / iBOM 落盘到工作区 |
| 下单 | 生成 PCB / SMT / 元器件订单 URL（需用户确认，不自动提交） |

## 📦 安装

把 `hardware-jlceda/` 目录拷到你的 Agent 技能目录：

```bash
# WorkBuddy（用户级，所有项目可用）
cp -r hardware-jlceda ~/.workbuddy/skills/
# WorkBuddy（项目级）
mkdir -p .workbuddy/skills && cp -r hardware-jlceda .workbuddy/skills/
# Claude Code / Codex 等把 SKILL.md 放到各自 skills 目录即可
```

Windows（Git Bash）：

```bash
cp -r hardware-jlceda "$HOME/.workbuddy/skills/"
```

安装后对 Agent 说："用嘉立创EDA帮我画一块 ESP32 最小系统板" 即会命中本 skill。

## ✅ 前置条件

1. **嘉立创EDA专业版桌面客户端 ≥ V4.1.70**（V4.1.148 实测通过）。
   - Windows 默认 `C:\Program Files\lceda-pro\lceda-pro.exe`，本机实测在 `D:\softwore\lceda-pro\lceda-pro.exe`。
2. 客户端已打开（登录账号可选；查系统库/下单需要登录）。
3. Shell 用 **bash / Git Bash**（PowerShell 捕获不到该程序 stdout）。

可选：设置环境变量 `LCEDA_PRO` 指向可执行文件。

## 🚀 30 秒自检

```bash
bash hardware-jlceda/scripts/check.sh
# 或手动
lceda-pro doctor        # connected:true 表示已有编辑器在运行
lceda-pro session list  # 找到 origin=user 的 sessionId，复用，不要新开
```

跑一段代码：

```bash
bash hardware-jlceda/scripts/eda.sh -c 'return eda.sys_Environment.getEditorCurrentVersion()'
# {"ok":true,"value":"4.1.148","logs":[],"durationMs":1}
```

## 🔌 三种连接方式（选一种）

| 方式 | 命令 / 配置 | 适用 |
|---|---|---|
| **内置 CLI（推荐）** | `lceda-pro invoke --session <id> --code-file x.js` | 任何能执行终端命令的 Agent（本 skill 走这条） |
| 内置 MCP（stdio） | `{"command":"lceda-pro","args":["--mcp","stdio"]}` | 纯 MCP 客户端；工具 `lceda-pro.help / discover / call` |
| Run API Gateway 扩展 | 扩展市场装 `eext-run-api-gateway` → 导出服务包 → 桥接端口 49800–49809 | 浏览器版 / 嵌入版 / 不能开 CLI 的客户端 |

> ⚠️ 官方说明：桌面客户端**优先用内置 CLI**。内置 CLI 与 Run API Gateway 扩展**不要同时驱动同一个工程**。

## 🧭 工作流总览

```
doctor / session list
        │
  建/开工程 ──► 查库选型 ──► 放器件/网络标志/导线（Source API）
        │                        │
        │                 waitForPersistReady
        │                        ▼
        │             打开页面 → DRC + 网表 + BOM + 截图
        │                        ▼
        └──► 打开 PCB → 板框 → importChanges → 摆件进框 → 布线 → PCB DRC
                                 ▼
                    导出 Gerber/BOM/PnP/STEP →（用户确认）下单链接
```

## 📁 目录结构

```
hardware-jlceda/
├── SKILL.md                      # 技能主文件（Agent 入口）
├── references/
│   ├── 01-commands.md            # CLI 命令全集
│   ├── 02-schematic-workflow.md  # 原理图 Source API 骨架
│   ├── 03-pcb-workflow.md        # PCB 布局布线骨架
│   ├── 04-export-and-order.md    # 导出 / 下单 / 文件保存
│   ├── 05-format-and-troubleshoot.md  # 直接写 .eprj3 + 排障
│   └── 06-ecosystem.md           # GitHub 生态调研
└── scripts/
    ├── check.sh                  # 连接自检
    └── eda.sh                    # invoke 包装器
```

## 🧩 GitHub 上已有的东西（整理）

完整表见 [`docs/ecosystem.md`](docs/ecosystem.md)，一句话版：

- **官方**：`easyeda-api-skill`（API 字典）、`easyeda-cli-skill`（CLI 版）、`easyeda-eprj3-skill`（工程文件生成）、`eext-run-api-gateway`（扩展桥接）
- **引擎 / MCP**：`easyeda-agent`（Go，CLI+MCP+Skill）、`jlcmcp`（59 工具 MCP）、`eda-gateway`
- **规范 / 流程**：`lceda-layout-skill`、`jlc-pcb-layout-skill`、`jlceda-pcb-ai-workflow`、`eda-flow-agent`、`claude-pcb-designer`
- **本 skill 差异**：不绑定 MCP/引擎，把官方 CLI + API 文档蒸馏成 Agent 可稳定执行的"铁律 + 屏障 + 坑位 + 交付清单"，可与上面任意一个叠加使用

## ⚠️ 安全边界

- 内置 CLI 会话**没有目录白名单**，`saveFileToFileSystem` 会静默覆盖 → 写文件前确认路径；
- 订单类 API 会**静默生成真实订单数据** → 必须先经用户确认；
- 自动布线 / 批量摆件是长耗时操作 → 先告知；
- **绝不关闭用户自己打开的会话**（`origin:user`）。

## 📚 参考

- 官方 CLI 教程：https://prodocs.lceda.cn/cn/api/guide/cli.html
- 面向 Agent 的规范：https://prodocs.lceda.cn/docs/cli-for-ai.md
- 客户端安装包：https://pro.lceda.cn/

## 📄 License

MIT
