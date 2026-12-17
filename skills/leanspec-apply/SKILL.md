---
name: leanspec-apply
version: 1.0.0
description: Implement tasks from a LeanSpec Spec. Reads the tasks file, shows progress, and implements tasks one by one, marking each complete. Use when the user wants to start implementing, continue implementation, or work through spec tasks.
---

从 Spec 实现任务 —— 执行计划。

**输入**：可选指定 Spec 名称或编号。省略时从上下文自动检测或提示选择。

**流程**

1. **选择 Spec**

   如果提供了名称/编号，直接使用。否则：
   - 检查对话上下文是否提及某个 Spec
   - 执行 `lean-spec list --status in-progress` 查找活跃 Spec
   - 若有多个，用 **AskUserQuestion 工具** 让用户选择
   - 若仅一个进行中的 Spec，自动选择

   始终宣布："正在实现：**NNN-<name>**"

2. **读取 Spec 上下文**

   通过检查目录文件确定 Spec 类型：

   **需求驱动型**（有 requirements.md + design.md + tasks.md）：
   - 读取 `requirements.md` 获取验收标准
   - 读取 `design.md` 获取架构和 API 设计
   - 读取 `tasks.md` 获取任务列表

   **设计驱动型**（有 design.md + requirements.md + tasks.md，README.md 中 `type: design-first`）：
   - 读取 `design.md` 获取技术设计和架构
   - 读取 `requirements.md` 获取派生需求和验收标准
   - 读取 `tasks.md` 获取任务列表

   **缺陷修复型**（README.md 中 `type: bugfix`）：
   - 读取 `README.md`，任务在"Fix Tasks"章节
   - 特别关注"不变行为"章节

3. **显示当前进度**

   解析任务列表并展示：
   - Spec 类型
   - 进度："N/M 个任务已完成"
   - 剩余任务概览

   **项目文档引用预检（docs/ 全树 SSoT 硬规则）**：
   - `docs/` 下所有文件都是项目编码的真相来源，按子目录分层（architecture / dev-guide / api-contracts / db-schema / references / standards）
   - `requirements.md` 必须存在 `## 0. 项目文档摘要` 章节，且按子目录分小节登记
   - 检查命令：
     ```bash
     # 必须 ≥ 1（摘要章节存在）
     grep -c "## 0\. 项目文档摘要" specs/NNN-<name>/requirements.md
     # 必须覆盖所有非空子目录
     for dir in $(ls docs/); do
       [ -d "docs/$dir" ] || continue
       [ -z "$(ls -A docs/$dir 2>/dev/null)" ] && continue
       grep -q "docs/$dir" specs/NNN-<name>/requirements.md || echo "✗ 缺登记: docs/$dir"
     done
     ```
   - 若任何非空子目录未被登记，**立即暂停**：
     > ✗ 检测到 docs/<subdir>/ 有内容但 requirements.md 未登记。
     > 请回到 `/leanspec-propose` 补 `## 0. 项目文档摘要` 章节，否则编码会偏离项目规范。
   - 不允许跳过该检查直接开工

   **E2E 覆盖预检（UI 需求硬规则）**：
   - 扫描 requirements.md，识别所有 UI 需求（验收标准含页面/表单/按钮/界面/交互/点击/输入/列表/提示/跳转等关键词）
   - 对每条 UI 需求 REQ-N，tasks.md 必须能找到匹配 `e2e/.*\.spec\.ts` 的任务
   - 若缺失，**立即暂停**，提示用户：
     > ✗ REQ-N 是 UI 需求但 tasks.md 缺少对应 E2E 任务。
     > 请回到 `/leanspec-propose` 或手工补一条：
     > `- [ ] T-EX [REQ-N] 编写 e2e/<slug>.spec.ts，验证：./harness/verify-e2e.sh <filter> 跑绿`
   - 不允许跳过该检查直接开工

   **UI 原型视觉还原预检（有原型场景的硬规则）**：
   - 若 `specs/NNN-<name>/assets/prototype/` 存在非空（即该 Spec 标注了原型），tasks.md 必须**存在形如 `- [ ] **T-Vx` 或 `- [x] **T-Vx` 的视觉任务条目**（`T-V` 前缀由 leanspec-propose 约定），同时该条目的正文必须出现 `verify-visual.sh`。
   - 检查方法（避免误判）：
     - 用行级正则 `^- \[[ x]\] \*\*T-V[0-9]+` 至少命中一次
     - 且该块内出现 `verify-visual.sh`
     - 仅靠 `grep verify-visual.sh` 会被 Verification Checklist 收尾的残留字样误判放行，禁止单独使用
   - 若缺失或仅在收尾清单里出现，**立即暂停**，提示：
     > ✗ 发现 assets/prototype/ 有原型资产，但 tasks.md 缺少形如 `- [ ] **T-Vx` 的视觉任务条目。
     > 请回到 `/leanspec-propose` 或手工补：
     > `- [ ] **T-VX** [REQ-N] 跑 ./harness/verify-visual.sh specs/NNN-<name>，人工审阅 assets/visual-report.html`
   - 若 `harness/verify-visual.sh` 缺失，先补"集成 `frontend.visual-regression/side-by-side` capability"前置任务再开工
   - 若 `specs/NNN-<name>/assets/routes.json` 缺失（capability 已就位但 Spec 未配路由表），给出软警告：
     > ⚠ 未检测到 per-spec 路由表，视觉捕获将回退 DEFAULT_ROUTES。建议在 T-V1 产出 assets/routes.json。

4. **实现任务（循环直到完成或阻塞）**

   对每个待办任务（标记 `- [ ]`）：
   - 宣布当前工作任务
   - 读取 AGENTS.md 获取项目约定
   - **若为前端 UI 页面类任务且存在原型截图，执行「原型对照实现」流程（见下方）**
   - 进行代码变更
   - 保持变更最小化、聚焦于当前任务
   - 按任务的 "Test:" 字段运行相关测试
   - **自验证**（见下方验证步骤）
   - 标记完成：`- [ ]` → `- [x]`
   - 继续下一个任务

   **按任务类型分层读取 docs/ 硬规则（编码 SSoT）**：

   `docs/` 全树是项目编码的唯一真相来源。每开始一条任务前，**根据任务类型**强制读取对应文档子集：

   | 任务类型 | 必读 docs 子集 | 读取要点 |
   |---------|---------------|---------|
   | **数据层 / migration / seed / 字典** | `docs/db-schema/*.jpg/png/md` + `docs/references/` + `docs/standards/data.md` | 字段定义/类型/PK/索引 1:1 还原；码值/中文名 1:1 抄录；禁止自造短码 |
   | **API 层 / Controller / Service** | `docs/api-contracts/*` + `docs/standards/integration.md` + `docs/standards/coding.md` | URL/Method/请求体/响应体/错误码 1:1 实现；遵循契约风格 |
   | **前端 UI 页面** | `specs/NNN-<name>/assets/prototype/*.png` + `docs/standards/coding.md` | 见下方"原型对照实现流程"；同时遵循前端编码规范 |
   | **运维 / 部署 / 日志** | `docs/standards/operations.md` | 日志格式/监控指标/部署清单 |
   | **架构调整** | `docs/architecture.md` + `docs/dev-guide.md` | 不得违背既定架构边界 |

   执行步骤（每条任务前）：
   1. **判定任务类型** → 查表确定必读子集
   2. **强制读取**：用 read_file 逐文件读，截图/图片必须进视觉上下文
   3. **优先级冲突解决**（高 → 低）：
      - ① `docs/db-schema/` + `docs/api-contracts/`（结构契约级）
      - ② `docs/references/`（业务码值级）
      - ③ `docs/standards/`（规范级）
      - ④ `docs/architecture.md` / `dev-guide.md`（架构级）
      - ⑤ `requirements.md` 第 0 节（spec 登记的摘要）
      - ⑥ `design.md` 数据/API 模型示例
      - ❌ 严禁 AI 自造（短码 `DCLS0001` / 凭经验的字段类型 / 凭经验的 URL 风格）
   4. **样例数据/字段**：至少复制 docs 里前 5~10 条真实样例；中文名/字段名 1:1 抄录
   5. **自检**：写完后执行下表自检：

      | 任务类型 | 自检命令 |
      |---------|---------|
      | migration | `grep -E '(CLCS\|CARD\|DCRD\|DCTD)' migration.sql` 码值形态对得上 docs/references/ |
      | API | 对照 `docs/api-contracts/` 检查 URL / 请求体 / 响应体 / 错误码 一致 |
      | 字段定义 | 对照 `docs/db-schema/*.jpg` 检查字段名 / 类型 / 长度 / PK 一致 |

   6. **若 docs/ 对应子集为空且 spec 也未登记**：暂停任务，AskUserQuestion 询问用户，不得自行编造

   > 核心原则：`docs/` 全树是编码的 SSoT。**前端有原型对照流程，后端/数据/API 也必须有 docs 对照流程**——对等关系。

   **原型对照实现流程（前端 UI 页面类任务硬规则）**：

   判定条件：任务涉及前端页面/组件实现，且 `specs/NNN-<name>/assets/prototype/` 存在对应截图。

   执行步骤：
   1. **读原型截图**：用 read_file 读取 `specs/NNN-<name>/assets/prototype/<page>.png`，将截图加载到视觉上下文中
   2. **提取 UI 规范**：从截图中逐项识别并文字记录以下细节（不可跳过任何一项）：
      - 整体布局结构：几栏、主内容区宽度、侧边栏比例
      - 页面标题：文案、字号、位置
      - 搜索/筛选区：字段数量、排列方式（横排/纵排）、每个字段的 label 文案、输入框宽度、按钮文案与位置
      - 表格：列数、每列表头文案、列宽比例、操作列按钮文案
      - 分页：样式（页码/上下页）、位置（左/右/居中）
      - 按钮：文案、颜色（主色/辅色/危险色）、位置、圆角
      - 空状态/加载态：若截图可见则记录
      - 整体配色：主色调、背景色、边框风格
   3. **按规范编码**：严格按提取的 UI 规范实现组件，**不凭经验写通用 UI**。UI 规范中的每一项都必须在代码中体现。
   4. **截图对比**：实现完成后，用 Browser Agent 打开页面截图，与原型截图并排对比
   5. **迭代修正**：若以下任何一项差异明显，则修改代码并重复步骤 4-5：
      - 表格列名/列数不一致
      - 按钮文案/位置/颜色不一致
      - 搜索栏布局/字段数不一致
      - 整体配色/间距偏差过大
   6. 最多迭代 3 轮；3 轮后仍有差异则记录到视觉报告中留人工审阅

   > 核心原则：原型截图是 UI 实现的**唯一真相来源**（Single Source of Truth），不是参考建议。

   **缺陷修复型实现顺序：**
   1. 编写缺陷复现测试（验证当前行为）
   2. 实现修复
   3. 验证预期行为测试通过
   4. 验证不变行为测试仍通过

   **暂停条件：**
   - 任务不清晰 → 要求澄清
   - 实现中发现设计问题 → 建议更新 Spec
   - 遇到错误或阻塞 → 报告并等待
   - 用户中断

5. **每个任务完成后自验证**

   实现后，验证通过才能标记完成：

   **后端变更：**
   1. 运行单元测试：`./harness/test-backend.sh -v`（必须通过）
   2. 若 API 端点变更：运行 `./harness/verify-api.sh <module>`
      - `auth` 认证相关
      - （更多模块按项目需要扩展，参考 docs/dev-guide.md「端到端验证规范」）
   3. 测试失败 → 修复 → 重跑 → 重复直到通过

   **前端变更：**
   1. 运行 `./harness/verify-frontend.sh`（类型检查 + 页面可访问性）
   2. **UI 需求必须 headless E2E 跑绿**：
      - 确认后端+前端已启动（`./harness/start-all.sh` 一键启）
      - 运行 `./harness/verify-e2e.sh <filter>`
      - 全部通过方可标记 `- [x]`
   3. **涉及原型还原的 UI 任务必须跑视觉对照**：
      - 运行 `./harness/verify-visual.sh specs/NNN-<name>`
      - 打开 `specs/NNN-<name>/assets/visual-report.html` 肉眼审阅左右两列
      - 差距明显（主色/布局/字段/空态）则回改前端，重跑直到可接受
      - 无对照报告或审阅未签字 → 不得标记对应任务完成
   4. 交互类补充验证可用 **Browser Agent**：
      - 打开前端开发地址
      - 导航到受影响页面
      - 执行用户操作
      - 截图验证结果
   5. 验证失败 → 修复 → 重新验证

   **仅在验证通过后才标记 `- [x]`。**

6. **完成或暂停时显示状态**

   展示：
   - 本次完成的任务
   - 总体进度："N/M 个任务已完成"
   - 若全部完成：建议执行 `/leanspec-archive`
   - 若暂停：说明原因和后续步骤

**护栏**
- 开始实现前必须读取完整 Spec 上下文
- **开始实现前必须通过项目文档引用预检**：`docs/` 所有非空子目录必须在 requirements.md 第 0 节登记，缺失则暂停
- **开始实现前必须通过 E2E 覆盖预检**：UI 需求必须有对应 `e2e/*.spec.ts` 任务，缺失则立即暂停
- **每条任务开工前必须按任务类型分层读取 docs/**：数据层读 db-schema+references+data.md；API 层读 api-contracts+integration.md+coding.md；前端读原型+coding.md；运维读 operations.md；架构调整读 architecture.md+dev-guide.md。字段/码值/URL/错误码 1:1 还原，禁止自造
- 保持代码变更最小化，聚焦当前任务
- 每完成一个任务立即更新 checkbox
- **每个任务必须自验证** —— 未运行验证不得标记完成
- 后端：变更后始终运行 `./harness/test-backend.sh`
- API 变更：对运行中的服务器执行 `./harness/verify-api.sh <module>`
- 前端：运行 `./harness/verify-frontend.sh` + Browser Agent 检查交互
- **UI 需求完成条件必须包含 `./harness/verify-e2e.sh` headless 跑绿**，无 E2E 证据不得标记 REQ 完成
- **涉及原型还原的 UI 任务完成条件必须包含 `./harness/verify-visual.sh` 生成 `assets/visual-report.html` 且人工审阅签字**，仅功能可用不足以标记完成
- 缺陷修复型：必须验证不变行为未被破坏
- 实现中发现 Spec 问题时，暂停并建议更新 —— 不要猜测
- 遵循 AGENTS.md 的项目约定（命名、文件结构等）
- 尽可能运行任务 "Test:" 字段指定的测试
- 不要跳过所有任务完成后的验证清单
