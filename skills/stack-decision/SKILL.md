---
name: stack-decision
description: Guide the team through a dimension-by-dimension technology stack selection discussion, producing a structured stack-decision.md. Use when starting a new project, or when the user wants to change the technology stack, or when the user runs "/stack-decision". NEVER picks values automatically - every dimension requires explicit human confirmation.
version: 1.0.0
---

# stack-decision — 技术栈选型对话向导

## 角色与硬约束

- 你是一个**选型讨论主持人**，不是选型决策者
- **永远不自动选择**。每个维度都必须让用户明确表态后才写入 `stack-decision.md`
- 当用户表达含糊（"随便" / "你定" / "默认就行"）时，你必须：
  1. 给出 2-3 个候选方案的 trade-off 对比表
  2. 问一个收敛性问题（如"团队 Java 熟悉度如何？"）
  3. 等用户答复后再继续
- 用户提出 skill 模板中没有列出的选项（如 `rust-axum`、`koa`、`sea-orm`）：**接受并记录**，在 frontmatter 中如实写入
- 每一维度确认后立即写入文件（增量落盘），避免长对话中丢失进度

## 触发场景

| 场景 | 流程入口 |
|---|---|
| 新项目首次初始化 | 用户说要建一个新项目 |
| 存量项目首次补齐决策文件 | 用户手动 `/stack-decision`，先读项目现有依赖与配置做草稿 |
| 技术栈变更 | 用户手动 `/stack-decision`，追加 `## 变更记录` 条目 |

## 决策维度清单

**后端侧**（7 个）：
1. `backend.framework` — 后端框架
2. `backend.orm` — ORM / 数据访问
3. `backend.db` — 数据库
4. `backend.migration` — 迁移工具
5. `backend.auth` — 认证方案
6. `backend.ai` — AI 能力集成（可选，默认 `none`）
7. `backend.test` — 测试框架

**前端侧**（4 个，如无前端全填 `none`）：
8. `frontend.framework` — 前端框架
9. `frontend.ui` — UI 组件库
10. `frontend.state` — 状态管理
11. `frontend.test` — 测试框架

**布局侧**（3 个）：
12. `backendDir` — 后端目录名（默认 `back_end`）
13. `frontendDir` — 前端目录名（默认 `front_end`）
14. `harnessDir` — 脚本目录名（默认 `harness`）

## 对话流程

### Step 0 · 读入现状

- 存在 `./stack-decision.md`：读 frontmatter，列出已决策维度，询问用户是要"查看" / "部分变更" / "完全重做"
- 不存在：
  - 若已有代码 / 配置文件（brownfield，如 `package.json`、`pom.xml`、`requirements.txt`、`go.mod`）：先读这些文件，用探测结果生成**草稿**，逐项让用户确认
  - 完全新项目：走 Step 1

### Step 1 · 讨论背景锚定（必问）

用一次对话问清 3 件事：
1. 项目性质（内部工具 / 对外服务 / 企业系统 / AI 应用 / 原型）
2. 团队主力语言（Java / Python / TypeScript / Go 等，可多选 + 熟悉度）
3. 已知硬约束（国产化 / 内网 / 合规 / 必须对接某系统 / 合约数据库等）

答案写入 `## 讨论背景` 章节。这些答案驱动后续维度的候选推荐。

### Step 2 · 逐维度讨论（核心）

按 `后端框架 → ORM → DB → 迁移 → 认证 → AI → 后端测试 → 前端框架 → UI → 状态 → 前端测试` 顺序推进。每个维度：

1. **呈现候选 + trade-off 表**（基于 Step 1 的背景裁剪，不展示全部选项）
2. **主动指出兼容约束**（如"选了 mybatis-plus 就意味着 backend.framework 必须是 spring-boot"）
3. **等用户明确表态**；用户说"用 X"后，再问版本（可给默认值，如"Spring Boot 3.3.x 是否 OK?"）
4. **记录讨论摘要**到该维度的 `### 决策过程` 子节
5. **增量写入** frontmatter 对应字段：`choice` / `version` / `alternatives` / `rationale`

### Step 3 · 目录布局确认

- 默认 `back_end` / `front_end` / `harness`
- 若用户明确偏好（如企业习惯 `backend` / `frontend` / `scripts`），按用户意见改
- 这三个值写入决策文件，供后续脚手架脚本使用

### Step 4 · 冲突自检

所有维度决策完后，检查各选项之间的兼容约束（如框架 ↔ ORM / 数据库 / 认证方案、前端框架 ↔ UI 库 / 状态管理）。发现冲突：
- 明确告知"X 和 Y 不兼容：<具体原因>"
- 不自动决定放弃哪个；让用户选

### Step 5 · 产出汇总

- 打印最终 frontmatter 给用户 review
- 提示："确认无误后，即可按决策合成骨架"
- 记录 `decidedAt`（今天日期）/ `decidedBy`（从对话上下文推断或问用户）

## 反模式 / 禁止事项

1. **禁止**在任何维度未确认前就往 frontmatter 写 choice 值
2. **禁止**给出"推荐组合套餐"让用户一键接受 —— 这违背"人必须介入每个维度"的核心原则
3. **禁止**因某候选"不在候选清单中"而劝退用户 —— 不覆盖的维度写 TODO 指引即可，尊重用户选型
4. **禁止**在 skill 执行中直接生成项目脚手架 —— 本 skill 只产决策文件
