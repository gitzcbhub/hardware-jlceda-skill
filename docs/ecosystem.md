# GitHub 生态调研：嘉立创 EDA / EasyEDA Pro 的 AI Skill 与 MCP

> 检索时间：2027-01-01。星数为当时快照，会变。按用途分类，避免重复造轮子。

## 一、官方（easyeda 组织）

| 仓库 | 星 | 说明 |
|---|---|---|
| `easyeda/easyeda-api-skill` | ~1460 | 官方 API 型 skill，给 AI 工具提供完整 EasyEDA Pro API 接口 |
| `easyeda/easyeda-cli-skill` | ~195 | 官方 CLI 型 skill：用内置 CLI 驱动专业版，跨平台自动探测安装路径/版本 |
| `easyeda/easyeda-eprj3-skill` | ~182 | 离线客户端 `.eprj3` 工程文件创建 skill |
| `easyeda/easyeda-enhanced-schematic-skill` | ~62 | 原理图增强（依赖 easyeda-api-skill） |
| `easyeda/easyeda-format-skill` | ~36 | 直接生成专业版文件格式（配合 `doc format`） |
| `easyeda/eext-run-api-gateway` | ~170 | Run API Gateway 扩展：WebSocket/HTTP 把扩展桥接给本地 Agent（MCP 端口 49800–49809；V2 走 MCP，V1 端口 49620–49629） |

**官方倾向**：桌面客户端优先用内置 CLI（`lceda-pro --help` / `doc api`），扩展桥接留给浏览器版/嵌入版。本 skill 走的就是这条主线。

## 二、Agent / MCP 引擎

| 仓库 | 星 | 说明 |
|---|---|---|
| `zhoushoujianwork/easyeda-agent` | ~1770 | Go 写的开源 AI 自动化：原理图 / PCB 布局布线 / 工程检查；CLI + Agent Skill + MCP 三种接入 |
| `hyl64/jlcmcp` | ~304 | 基于官方 Run API Gateway + easyeda-api-skill 的 MCP Server，~59 个工具，含自动布局/布线/DRC 自修复/设计健康报告 |
| `rgdsgz/eda-gateway` | ~3 | 面向 DeepSeek Harness 的 Run API Gateway 插件（自动 MCP、内置 bridge、诊断） |
| `does-iot/smart-hardware-engineer` | — | JLCEDA 硬件设计 skill + 共享 MCP daemon + 网关扩展（MIT） |
| `shan-eda/aipcb` | ~15 | 一键配置仓库：easyeda-agent + KiCad 方案 + 提示词 skill |

## 三、流程 / 规范类 skill（智力层，可与本 skill 组合）

| 仓库 | 星 | 说明 |
|---|---|---|
| `staystrongluo-eng/lceda-layout-skill` | ~258 | 工程级"绘板"skill：规则驱动的 AI 画板全流程规范 + CLI 闭环 + 原生工程量化验收 |
| `nengjiazhi-stack/jlc-pcb-layout-skill` | ~18 | PCB Layout 规范：载流线宽、电气间距、过孔、层数选择、阻抗、器件摆放 P0–P6、美观校验、DRC 自检 |
| `jackwang988/jlceda-pcb-ai-workflow` | ~30 | 设计工作流：原理图规格/模块检查、制板规则核对、Gerber/BOM/坐标导出、G1–G5 评审门禁 |
| `shan-eda/eda-flow-agent` | ~16 | 原生 CLI 全流程（零插件/零 MCP）：需求引导、真实查件 BOM、检查清单、原理图→PCB 手工布局布线→导出 |
| `SPREsxm/claude-pcb-designer` | ~33 | 通用 PCB 设计/评审/计算/DFM/发布 skill，兼容 Codex/Claude Code/KiCad/EasyEDA |
| `xxhhwtxx/pcb-art-keychain-skill` | ~15 | PCB 艺术/装饰板：分色、双面几何、细线保护、嘉立创 EDA 脚本 |
| `yufeiyufei888/electronic-design-skills-toolkit` | ~10 | Codex skills、连接记忆、原理图与 PCB 自动化参考 |

## 四、本 skill 的定位

- **不做**重型 MCP/引擎：直接用官方桌面 CLI，零依赖、零端口、最省 token；
- **做**"把官方 CLI + API 文档蒸馏成 Agent 可稳定执行的规程"：铁律、屏障、坑位、导出清单；
- 需要更重的自动布局/DRC 自修复 → 可叠加 `jlcmcp` 或 `easyeda-agent`；
- 需要版图规范/评审门禁 → 可叠加 `jlc-pcb-layout-skill` / `jlceda-pcb-ai-workflow`；
- 需要官方 API 字典 → 装 `easyeda-api-skill`（查文档用，不用于桥接）。

## 五、三种接入通道对比

| 通道 | 依赖 | 端口 | 适用 | 备注 |
|---|---|---|---|---|
| 内置 CLI（本 skill） | 桌面客户端 ≥ v4.1.70 | 无 | WorkBuddy / Claude Code / Codex 等能跑终端 | 最快最稳；`lceda-pro doctor` 即可测 |
| 内置 MCP | 同上 | 默认 3030（`--mcp http`）或 stdio | 纯 MCP 客户端 | `lceda-pro --mcp stdio`，工具 `lceda-pro.help/discover/call` |
| Run API Gateway 扩展 | `.eext` 扩展 + 导出的服务包 + Node | 49800–49809（旧版 49620–49629） | 浏览器版 / 嵌入版 / 不能开 CLI 的客户端 | 需菜单里开面板保持连接；与 CLI **别同时驱动同一工程** |
