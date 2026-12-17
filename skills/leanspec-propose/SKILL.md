---
name: leanspec-propose
version: 1.0.0
description: Create a new Spec for feature development or bug fixing. Automatically detects the appropriate spec type (Requirements-first, Design-first, or Bugfix) based on user intent. Use when the user wants to plan a new feature, implement a known technical design, or fix a bug with regression protection.
---

创建新 Spec —— 先规划，再编码。

**输入**：用户对要构建或修复内容的描述。可以是功能需求、技术设计或缺陷报告。

---

## Spec 粒度规则（原型驱动）

当用户提供**完整原型**（妙悟链接、Figma URL、或一组原型截图）时，**整个原型视为一个 Spec**：

- **一个原型 = 一个 Spec**，不按页面拆分成多个 Spec
- 原型中每个有功能的页面对应一个 REQ（如 REQ-001 列表查询、REQ-002 新增、REQ-003 修改…）
- 纯导航页、空白页、无交互的静态展示页不生成 REQ
- tasks.md 按技术层分 Phase（Phase 1: 数据层 → Phase 2: API 层 → Phase 3: 前端页面 → Phase 4: E2E + 视觉对照），而非按页面分 Phase
- 所有数据表在同一个 Flyway migration 文件中建立（避免碎片化迁移）
- 所有 API 接口在同一 Phase 集中实现（共享数据模型可复用）
- E2E 测试覆盖全量页面的跨页流程，不拆文件

**判断依据**：用户输入含以下关键词/模式时触发此规则：
- 原型 URL（`.meoo.zone`、Figma 链接等）
- "整个原型"、"所有页面"、"完整功能"
- 一次性提供多张截图

**不适用场景**（仍按单功能拆 Spec）：
- 用户明确说"只做某个页面"
- 纯文字描述的单一功能需求
- 缺陷修复

---

**流程**

1. **判断 Spec 类型**

   分析用户请求，确定最合适的类型：

   - **需求驱动**：用户描述"要什么"（新功能、用户可见行为），技术方案待定。关键词："添加功能"、"我希望用户能…"、"实现…"
   - **设计驱动**：用户描述"怎么做"（技术栈、架构、迁移），技术方案已定。关键词："迁移到…"、"重构为…"、"用 Redis 做…"
   - **缺陷修复**：用户描述需要修复的 bug 或异常行为。关键词："修复"、"bug"、"报错"、"不工作"

   如果无法判断，使用 **AskUserQuestion 工具** 询问：
   > "应该创建哪种类型的 Spec？"
   > - 需求驱动：你知道要做什么，需要帮助确定怎么做
   > - 设计驱动：你已经确定了技术方案
   > - 缺陷修复：修复 bug，并防止回归

2. **创建 Spec 目录**

   从用户描述中提取 kebab-case 名称。

   ```bash
   leanspec create <name> --tags <relevant-tags> --priority <high|medium|low>
   ```

   如果 `leanspec create` 不可用或失败，手动创建：
   ```bash
   mkdir -p specs/NNN-<name>
   ```
   其中 NNN 为下一个序号。

3. **根据类型生成 Spec 文档**

   **需求驱动型**（三个文件）：

   a. 读取模板：`.lean-spec/templates/requirements-template.md`
   b. 创建 `specs/NNN-<name>/requirements.md`：
      - 概述：解决什么问题
      - REQ-N 条目，含用户故事和 EARS 验收标准
      - 非功能需求、约束
   c. 读取模板：`.lean-spec/templates/design-template.md`
   d. 创建 `specs/NNN-<name>/design.md`（从需求派生）：
      - 架构、数据模型、API 设计
      - 安全、错误处理、测试策略
   e. 读取模板：`.lean-spec/templates/tasks-template.md`
   f. 创建 `specs/NNN-<name>/tasks.md`（按阶段拆分）：
      - 每个任务引用 REQ-N
      - 每个任务有验证方法
   g. 创建 `specs/NNN-<name>/README.md`：入口文件，含 frontmatter 和导航链接

   **设计驱动型**（三个文件，顺序：设计 → 需求 → 任务）：

   a. 读取模板：`.lean-spec/templates/design-first-design-template.md`
   b. 创建 `specs/NNN-<name>/design.md`：
      - 技术愿景、架构、数据模型、API 设计
      - 安全、错误处理、测试策略、决策权衡
   c. 读取模板：`.lean-spec/templates/design-first-requirements-template.md`
   d. 创建 `specs/NNN-<name>/requirements.md`（从设计反推）：
      - 从技术设计反推出的功能需求（Derived Requirements）
      - REQ-N + EARS 验收标准
      - 非功能需求
   e. 读取模板：`.lean-spec/templates/tasks-template.md`
   f. 创建 `specs/NNN-<name>/tasks.md`（按阶段拆分）：
      - 每个任务引用 REQ-N
      - 每个任务有验证方法
   g. 创建 `specs/NNN-<name>/README.md`：入口文件，含 frontmatter（type: design-first）和导航链接

   **缺陷修复型**（单文件）：

   a. 读取模板：`.lean-spec/templates/bugfix-template.md`
   b. 调查缺陷：阅读相关代码文件理解问题
   c. 创建 `specs/NNN-<name>/README.md`：
      - 缺陷描述
      - 当前行为（精确的 WHEN/THEN）
      - 预期行为（WHEN/THEN SHALL）
      - 不变行为（WHEN/THEN SHALL CONTINUE TO）—— 回归防护的关键
      - 根因分析（含影响文件）
      - 修复设计（最小变更）
      - 修复任务（含三类测试）

4. **显示摘要**

   展示：
   - Spec 名称和位置
   - 选择的 Spec 类型
   - 关键需求/设计决策
   - 生成的任务数
   - 提示："执行 `/leanspec-apply` 开始实现任务。"

**护栏**
- 生成前必须先读取对应模板
- 需求驱动型：需求 → 设计 → 任务，顺序不可颠倒
- 设计驱动型：设计 → 派生需求 → 任务，顺序不可颠倒
- 缺陷修复型：不变行为章节为**必选项**，不可跳过
- 每个文件不超过 300 行（上下文经济原则）
- 每个任务必须有测试/验证方法
- 需求驱动型的每个任务必须引用至少一个 REQ-N
- 所有验收标准使用 EARS 语法（GIVEN/WHEN/THEN SHALL）
- 读取 AGENTS.md 获取项目上下文（技术栈、命名约定）
- 用户在创建过程中提供的额外上下文应纳入其中
- **如果 AGENTS.md 中技术栈标记为 TBD（新项目首个 Spec），先用 AskUserQuestion 确认技术栈并回填 AGENTS.md 与 harness/**

**UI 需求必须配套 E2E 验证（硬规则）**

判定一条 REQ 是否属于"UI 需求"：验收标准涉及用户在页面上的可见行为（关键词：页面/前端/表单/按钮/界面/交互/点击/输入/列表展示/提示/跳转）。

对每一条 UI 需求 REQ-N，tasks.md **必须**同时包含以下两项任务：

1. 一条 `e2e/<req-slug>-*.spec.ts` 生成任务
   - 标注 `引用: REQ-N`
   - 验证方法必须写明"`./harness/verify-e2e.sh <filter>` headless 跑绿"
   - 若项目尚未集成 `frontend.e2e` capability（检查 `harness/verify-e2e.sh` 是否存在），先补一条"集成 Playwright capability"前置任务
2. 在对应功能实现任务的"验证"段追加：
   - `./harness/verify-e2e.sh <filter>` 跑绿作为完成条件之一

示例（放进生成的 tasks.md）：
```markdown
- [ ] T-E1 [REQ-1] 编写 e2e/wallet-create.spec.ts
  - 场景：填写表单 → 提交 → 列表出现新纪录；非法输入 → 显示错误
  - 验证：./harness/verify-e2e.sh wallet headless 跑绿（3 passed）
```

违反此规则将被 `leanspec-apply` 拒绝开工。

**UI 原型还原硬规则（视觉保真维度）**

E2E 只能证明"功能可用"，无法证明"视觉像原型"。若用户需求中给出了**原型链接或原型截图**（典型关键词：原型/妙悟/Figma/mockup/`.meoo.zone`/URL 指向可交互页面），必须追加两条硬约束：

1. **原型资产归档**：生成一条前置任务
   ```markdown
   - [ ] T-P0 归档原型截图到 specs/NNN-<name>/assets/prototype/
     - 命名约定：文件名（去扩展）= 页面路由 name，例：`wallet-list.png` 对应 `/#/wallets`
     - 至少覆盖 requirements.md 提到的每个页面
     - 验证：`ls specs/NNN-<name>/assets/prototype/` 非空
   ```

2. **视觉对照验证任务**（与 E2E 并列，不可合并）
   ```markdown
   - [ ] T-V1 [REQ-N] 配置 per-spec 路由表 specs/NNN-<name>/assets/routes.json
     - JSON 格式：[{ "name": "<page>", "path": "/#/<route>" }, ...]
     - name 必须与 assets/prototype/ 下原型文件名（去扩展）一致
     - 验证：./harness/verify-visual.sh specs/NNN-<name> 产出 assets/visual-report.html，配对数=路由数、缺实现=0、缺原型=0
   - [ ] T-V2 人工审阅 visual-report.html
     - 左原型右实现逐页对照，主色/布局/字段/空态明显不还原则回前端调整
     - 验证：人类签字「OK」或记录差异修复清单
   ```

   > 注：T-V1 使用 per-spec `assets/routes.json`（`frontend.visual-regression/side-by-side` capability 支持通过 `VISUAL_ROUTES_FILE` env 注入）。这样每个 Spec 只截自己涉及的页面，避免多 Spec 共用全局 ROUTES 时把无关页面也截下来产生"缺原型"假阳性。

3. **capability 前置检查**：若 `harness/verify-visual.sh` 不存在，先补一条"集成 `frontend.visual-regression/side-by-side` capability"前置任务（依赖 `frontend.e2e`）。

**design.md 中同步产出**：
- 列出原型来源 URL / 存档位置
- 在「测试策略」章节明确三层：单测（业务逻辑）+ E2E（功能可达）+ 视觉对照（外观还原）

违反此规则 `leanspec-apply` 同样拒绝开工。

**项目文档全量扫描硬规则（避免"docs 里有但 spec 没提"）**

`docs/` 全树是项目编码的**唯一真相来源（SSoT）**，按职责分层。在生成 requirements.md / design.md 前，**必须**全量扫描并按子目录分类提炼，否则 apply 阶段 AI 无据可依：

1. **强制扫描全树**：执行 `ls -R docs/` 列出所有文件（不只是 `docs/references/`）

2. **按子目录分层读取**（每一层都是不同维度的 SSoT）：

   | 子目录 | 内容性质 | 读取方式 | 用于 spec 的哪部分 |
   |--------|---------|---------|------------------|
   | `docs/architecture.md` | 项目架构 | read_file 全读 | design.md 架构章节继承 |
   | `docs/dev-guide.md` | 开发指南 | read_file 全读 | design.md 开发约定 |
   | `docs/sdd_flow.md` | SDD 流程 | read_file 全读 | 流程参考 |
   | `docs/api-contracts/` | API 契约 | 全部 read_file（含 .md / .yaml / .json） | design.md API 设计直接引用 |
   | `docs/db-schema/*.jpg/png` | 表结构截图 | read_file 进视觉上下文 | requirements.md 字段清单 + design.md 数据模型 |
   | `docs/db-schema/*.md` | 表结构文字版 | read_file 全读 | 同上 |
   | `docs/references/` | 业务码值/术语/规则 | png/jpg 进视觉上下文，md 全读 | requirements.md 第 0 节 + 样例数据 |
   | `docs/standards/coding.md` | 编码规范 | read_file 全读 | tasks.md 验证条件 |
   | `docs/standards/data.md` | 数据规范 | read_file 全读 | 数据层任务约束 |
   | `docs/standards/integration.md` | 集成规范 | read_file 全读 | API/集成任务约束 |
   | `docs/standards/operations.md` | 运维规范 | read_file 全读 | 部署/监控任务约束 |

3. **提炼到 requirements.md 的 `## 0. 项目文档摘要`**：

   ```markdown
   ## 0. 项目文档摘要（docs/ 全量扫描）

   ### 0.1 架构与流程
   | 文件 | 内容要点 | 本 Spec 使用方式 |
   |------|---------|---------------|
   | docs/architecture.md | 三层架构 + Spring Boot + React | design.md 架构继承 |

   ### 0.2 数据真相（db-schema + references）
   | 文件 | 内容要点 | 本 Spec 使用方式 |
   |------|---------|---------------|
   | docs/db-schema/DCRDCSUB.jpg | 表结构：CARD_CLS_CD(PK,VARCHAR(10)) / CARD_CLS_CD_NM(VARCHAR(50)) | V1 migration 字段定义 1:1 还原 |
   | docs/db-schema/DCTDCCLS.jpg | 表结构：CARD_PROD_CD + CARD_CLS_CD 联合 PK | 同上 |
   | docs/references/卡小类参数说明/image.png | 码值：CLCS000001 "文化虎丘" … | V1 migration 样例 INSERT 直接抄 |
   | docs/references/卡小类参数说明/卡小类参数说明.md | 业务规则：保号换卡 = 老卡小类→新卡小类 1:N | REQ-1/3 验收标准 |

   ### 0.3 API 契约
   | 文件 | 内容要点 | 本 Spec 使用方式 |
   |------|---------|---------------|
   | docs/api-contracts/*.yaml | （若有）OpenAPI 定义 | design.md API 设计 1:1 实现 |

   ### 0.4 适用规范
   | 文件 | 关键约束 | 影响任务 |
   |------|---------|---------|
   | docs/standards/coding.md | 命名/分层/异常处理 | 全部代码任务验证条件 |
   | docs/standards/data.md | 字段命名/类型/索引 | 数据层任务约束 |
   | docs/standards/integration.md | API 风格/错误码 | API 任务约束 |
   | docs/standards/operations.md | 日志/监控/部署 | 运维相关任务 |
   ```

4. **字段清单 / 样例数据 / API 设计 / 错误码 的"来源"列必须精确到 docs/ 下具体文件 + 图示区域**（不得只写"原型"或"文档"）

5. **若某子目录为空**：在摘要表格里明确标注 `（空）本 Spec 无对应资料`，不得静默跳过

6. **冲突解决优先级**：`docs/db-schema/` > `docs/references/` > `docs/standards/` > `docs/architecture.md` > AI 经验

违反此规则 `leanspec-apply` 拒绝开工：检查方法是 `grep -c "docs/" requirements.md` 必须 ≥ 主要子目录数（典型 ≥ 5）。

---

**原型字段级还原硬规则（避免"列表少列/样例码值与文档不一致"）**

视觉对照能发现"布局差异"，但无法发现"字段少了一列"或"样例码值形态对不上"。所以每条涉及表格/表单的 REQ 必须在 `requirements.md` 显式登记**字段清单**：

1. **表格字段清单**：每个列表页 REQ 必须包含以下表格：

   ```markdown
   | 列名 | 字段路径 | 来源（原型截图/参考文档） | 备注 |
   |------|---------|-------------------------|------|
   | 卡产品代码 | cardProdCd | docs/references/*/image.png DCTDCCLS | 主键一部分 |
   | 卡小类代码 | cardClsCd | 同上 | PK |
   | ... | ... | ... | ... |
   ```

   - 列名顺序必须与原型一致（从左到右）
   - 任何"可见但未登记"的列都是 spec 缺陷，`leanspec-apply` 阶段必须补齐
   - `cardProdCd` 这类**看起来冗余但文档截图里存在的字段**，是典型遗漏点，必须登记

2. **样例数据对齐硬规则**：

   - 若 `docs/references/` 下存在**码值示例截图**（`image*.png`、`DCRDCSUB.jpg`、`DCTDCCLS.jpg` 等），则样例 migration 的 `INSERT` **必须使用截图中的真实码值形态**（如 `CLCS000001` 而非 `DCLS0001`；`CARD000001` 而非 `PRD001`）
   - 禁止随意虚构便于测试的短码（如 `DCLS0001`）——长码 10 位是业务基线，E2E/Visual 都应基于真实形态
   - 至少复制前 5~10 条真实样例到 migration
   - 中文名称字段（如 `card_cls_cd_nm`）必须从截图 1:1 抄录（"文化虎丘"、"新苏卡" 等），不自造

违反此规则 `leanspec-apply` 拒绝开工；发现缺列/错码时需要追加 V-N migration + 前端列补齐。

**交互控件登记硬规则（避免"按钮点了没反应"）**

原型上每个可见的**可交互控件**必须在 REQ 中登记，并在 tasks.md 中对应一条实现任务，否则实现阶段极易漏掉 `onClick/onChange`。

1. **控件清单**：每个页面 REQ 必须包含：

   ```markdown
   ### REQ-N 交互控件清单（<页面名>）

   | 控件 | data-testid | 触发行为 | 副作用（可观察） |
   |------|-------------|---------|----------------|
   | 🔍 查询 | btn-query | 按筛选条件刷新列表 | 列表 records 更新 |
   | 🔄 刷新 | btn-refresh | 重新拉取当前页 | loading 显示后列表更新 |
   | 🔍 详细查询 | btn-detail | 高级筛选（or 同查询） | 列表更新 |
   | + 新增 | btn-add | 跳转 /card-edit | URL hash 变化 |
   | ✏️ 修改 | btn-edit | 选中行跳编辑页 | URL 变化 or alert "请先选一行" |
   | 🗑 删除 | btn-delete | 选中行软删+走复核 | 弹 confirm + POST 请求 + alert |
   | ↩ 退出 | btn-exit | 返回首页/关闭页签 | URL 变化 or confirm 弹窗 |
   ```

   - 纯装饰性图标/文本不算（如标题、分页"页码"）
   - 每个控件的"副作用"必须是**可观察的**（UI 变化 / 网络请求 / 导航 / alert 等），以便 E2E 断言
   - 禁止"TBD"或"待定"——必须在 propose 阶段决定

2. **任务映射**：tasks.md 对应 REQ-N 的前端实现任务必须**内联**该控件清单或逐条列出：

   ```markdown
   - [ ] T-F-N1 [REQ-N] 实现 <页面> 的所有按钮绑定
     - btn-query → onQuery
     - btn-refresh → onRefresh
     - btn-detail → onDetailQuery
     - btn-exit → onExit（confirm → navigate('/')）
     - ...
     - 验证：E2E 逐一点击每个按钮，断言副作用产生（列表/URL/alert/请求）
   ```

3. **E2E 覆盖要求**：UI 需求 E2E 至少对"主路径上"的按钮（查询/新增/修改/删除/刷新）各有一次点击断言；若 E2E 未覆盖某个控件，则需在 tasks.md 的"手工验证清单"里登记并提示人工点一次。

4. **"详细查询/查看详情"按钮必须对应独立只读详情页**（不得降级为 "同查询" 或 "alert"）：
   - 列表页若含"详细查询 / 查看 / 详情"类按钮，必须配套一条独立路由 `/{resource}-detail/:id` 和只读详情页
   - 详情页 UI 布局**应与修改页一致**（字段位置/分组/排序），但所有输入控件 `disabled` 或 `readOnly`，提交按钮改为"退出/返回"
   - 详情页 testid 统一使用 `detail-` 前缀（如 `detail-oldCode` / `detail-newCodes`），避免与编辑页冲突
   - tasks.md 对应的前端实现任务必须列出：
     - 新详情页组件文件路径
     - 路由配置（`App.tsx` 加 `Route`）
     - 列表页按钮跳转逻辑（需先选中行，未选时 alert"请先选择一行"）
   - E2E 需断言：点击"详细查询"→ 先弹出"未选行"提示 → 选中后跳 detail 路由 → 详情页关键字段只读可见 → 退出回列表

违反此规则 `leanspec-apply` 拒绝开工；发现"按钮无 onClick"或"详细查询只是重查列表"时必须先补 spec 再补码。

**复核制 / 审批制变更的两阶段提交硬规则（避免"拒绝后原数据消失"）**

当需求语义含"录入 → 复核 → 发布"或"申请 → 审批"链路（典型关键词：复核、审批、approve、reject、publish、PENDING/APPROVED/REJECTED/CANCELLED 状态机、双人复核、四眼原则），`design.md` **必须**显式声明并遵循以下两阶段语义：

1. **录入阶段（create / update / delete 等所有 mutation 入口）**
   - **业务实体表（被参数化的目标表）禁止任何 mutation** —— 不软删、不物理删、不写"草稿行"
   - 仅写**流水表 1 行**（status=PENDING），payload 必须**完整可重放**：
     - 包含目标主键 + 完整新值 + 必要的派生字段（如外键所需的产品码、组织码等），以保证 publish 阶段无需再依赖录入时的上下文
     - 序列化建议用 JSON，禁止用人类不可读格式
   - 业务规则校验**前置**到此阶段（R1/R3/...）
   - 必须额外校验"同主键无在途 PENDING 流水"，防并发冲突造成 publish 时的半截状态

2. **发布阶段（publish / approve commit）**
   - 从流水 payload 反序列化执行业务表 mutation（CREATE/UPDATE/DELETE 三种动作的实际写入）
   - **这是业务表的唯一变更点**
   - 推荐在发布前再做一次"前置条件复核"（如 CREATE 要求目标无 effective 行；UPDATE/DELETE 要求目标 effective 行存在），防止从录入到发布之间状态被改

3. **拒绝阶段（reject）**
   - 只改流水状态为 REJECTED + 写复核员/复核时间，**业务表零副作用**
   - 因为录入阶段没动业务表，所以拒绝**无需也禁止**任何业务表回滚动作

4. **典型反例（必须在 design 阶段就排除）**
   - ❌ 录入阶段就软删原 effective 行 + 插入 effective=0 草稿，等 publish 来"激活"
     - 后果：reject 后原数据消失（被提前软删）+ 新数据也未生效（仍是草稿） → 列表全空
   - ❌ 录入阶段就物理删旧草稿行
     - 后果：拒绝后无法回到原状态
   - ❌ payload 只存"差异"或"操作类型"，发布时还要回查录入时的业务表快照
     - 后果：录入到发布期间业务表被改 → payload 与现实不一致

5. **design.md 必备章节**：
   - "业务流程 → 两阶段提交时序" 必须画出（或文字等价描述）：`录入 → 仅写流水 PENDING` / `publish → 解析 payload 写业务表` / `reject → 仅改流水状态`
   - "数据模型" 章节必须列出 payload JSON schema（含示例）

违反此规则 `leanspec-apply` 拒绝开工：检查方法是 `grep -E "publish.*业务表|两阶段|reject.*无副作用|payload.*可重放" design.md` 必须 ≥ 2 条命中；同时 `grep -E "录入.*软删|录入.*物理删|录入.*草稿行" design.md` 必须为 0（无反例残留）。
