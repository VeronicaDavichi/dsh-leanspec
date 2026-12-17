---
name: leanspec-init
version: 1.1.0
description: Initialize a LeanSpec workspace and fill it in one pass. Guarantees the workspace is a git repository first (git init when missing), scaffolds .lean-spec + specs, installs the full 8-template set plus .lean-spec/TEMPLATES.md, and creates harness/ (verify-one.sh, verify_one.py, verify-spec.sh, check_spec.py, verify-e2e.sh, verify-visual.sh, env.sh, README) with honest exit-code semantics. Use when starting LeanSpec in a new or existing project, when /leanspec-propose complains about a missing .lean-spec directory or missing templates, when harness/ is missing, or when the workspace is not yet a git repo.
---

把工作区一次性变成「`/leanspec-propose` 能直接开工」的地基状态。

**输入**：目标目录（默认当前工作区）。可选 `-Force` 整体刷新、`-SkipHarness` 不建 harness。
**输出**：git 仓库 + `.lean-spec/`（config + 8 模板 + TEMPLATES.md）+ `specs/` + `AGENTS.md` + `harness/`，并给出验收退出码。

> 只做一次性「地基层」：不写 spec 正文（`/leanspec-propose`）、不写业务代码、不选技术栈（`/stack-decision`）。

---

## 0. 什么时候用 / 不用

**用**：
- 新项目准备走 SDD，工作区里还没有 `.lean-spec`
- `/leanspec-propose` 报 `Could not find .lean-spec directory`，或读不到 `requirements-template.md`
- 工作区**还不是 git 仓库**（非 git 的 LeanSpec 流程缺 diff 等证据，容易出问题）
- 有 `specs/` 但模板只有 `spec-template.md` 一份，或没有 `harness/`

**不用**：
- 8 份模板齐全 + `harness/verify-spec.sh` 能跑 + `leanspec list` 正常 → 直接 `/leanspec-propose`
- 只是新增一个 spec → `/leanspec-propose`
- 只是归档 → `/leanspec-archive`

---

## 1. git 先行（硬门禁，不可跳）

```bash
git -C <dir> rev-parse --is-inside-work-tree   # 退出码 0 = 已在仓库内
```

| 判定 | 动作 |
|------|------|
| 退出码 0 | 跳过，记录 top-level（可能在父级仓库里） |
| 非 0 | `git -C <dir> init`，再复查一次 |
| 没有 `git` 可执行 | **停下并报告**，不要继续建 `.lean-spec` |

**为什么必须 git**（如实说，不夸大）：

| 依赖 git 的能力 | 影响 |
|---|---|
| `leanspec backfill` | 从 git 历史补 `created` / `updated` 时间戳 |
| `leanspec git detect` / `git import` | 仓库内 spec 探测与导入 |
| GitHub / Jira 适配器 | 需要远端仓库与 token |
| 验收证据 | 本仓库契约要求「文件变更 diff」，非 git 拿不到 diff |

> 实测：`@leanspec/cli` 0.3.0 的 `init` / `create` / `list` 在非 git 目录能跑通；坑在 backfill / git 集成 / diff 留痕。因此这里一律**先 git init 再谈 leanspec**。

**首次提交不代做**（会踩 `user.name` / `user.email`），只提示：
```bash
git add -A && git commit -m "chore: init leanspec"
```

---

## 2. 一键执行

```bash
pwsh -NoProfile -File "$HOME/.dsh/skills/leanspec-init/scripts/init-leanspec.ps1" -Path <目标目录>
```

| 参数 | 默认 | 说明 |
|------|------|------|
| `-Path` | 当前目录 | 目标工作区 |
| `-LeanspecVersion` | `0.3.0` | PATH 上没有 `leanspec` 时，经 npx 使用的 `@leanspec/cli` 版本 |
| `-Force` | 关 | 用规范版本覆盖 `.lean-spec/templates`、`TEMPLATES.md`、`specs/README.md`、`harness/*`（`AGENTS.md` 仍不覆盖） |
| `-SkipHarness` | 关 | 不建 `harness/`（只要纯 spec 骨架时用） |

内部顺序固定：校验目录 → git 先行 → 解析 CLI（PATH → npx）→ `leanspec init -y`（已初始化则跳过）→ 补齐 8 模板 → `TEMPLATES.md` → `AGENTS.md` → `harness/` → 验收 → 汇总。
**幂等**：第二次跑应输出 `改动 0 项`。

---

## 3. 它到底动了哪些文件

| 路径 | 处理策略 |
|------|---------|
| `.git/` | 缺失才 `git init`；已有仓库一律不碰 |
| `.lean-spec/config.json` | 缺失才写（`leanspec init` 产物；CLI 不可用时写等价最小骨架） |
| `.lean-spec/templates/*.md` | 缺哪份补哪份；只有 `-Force` 才覆盖 |
| `.lean-spec/TEMPLATES.md` | 缺失才写（模板选型 + `--template` 用法） |
| `.lean-spec/schemas/` | 空目录（CLI 建，git 不跟踪空目录，正常） |
| `specs/README.md` | 缺失才写 |
| `AGENTS.md` | **缺失才写最小骨架；已存在绝不覆盖**（技术栈/约定是人工维护的） |
| `harness/*` | 缺哪份补哪份；`-Force` 才覆盖 |

---

## 4. 八份模板（谁在消费）

| 模板 | 用途 | 消费者 |
|------|------|--------|
| `spec-template.md` | 单文件五段骨架（Overview/Design/Plan/Test/Notes） | `leanspec create` 默认 |
| `requirements-template.md` | 需求驱动：REQ-N + EARS 验收标准 | `/leanspec-propose` |
| `design-template.md` | 架构 / 数据模型 / API / 错误码 | `/leanspec-propose` |
| `tasks-template.md` | 按 Phase 拆任务，每条挂 REQ-N | `/leanspec-propose`、`/leanspec-apply` |
| `bugfix-template.md` | 缺陷修复，含「不变行为」回归防护 | `/leanspec-propose` |
| `design-first-template.md` | 设计驱动入口（导航三件套） | 参考 |
| `design-first-design-template.md` | 先定设计（技术愿景/架构） | `/leanspec-propose` |
| `design-first-requirements-template.md` | 从设计反推需求（Derived Requirements） | `/leanspec-propose` |

来源优先级：`~/.dsh/skills/leanspec-propose/templates/`（权威）→ 本技能 `references/templates/`（离线兜底）。两份一致，要更新就整体覆盖。

---

## 5. `harness/` 目录（脚本名就是接口）

| 脚本 | 用途 | 接口 | 退出码 |
|---|---|---|---|
| `verify-one.sh` | **单 spec 出口门禁**（验证点 + 命令 + harness + e2e），供 `/leanspec-complete` | `./harness/verify-one.sh <spec> [--dry-run]` | 0 / 1 / 2 |
| `verify_one.py` | 上者的实现（可单跑） | `python3 harness/verify_one.py <spec>` | 0 / 1 / 2 |
| `verify-spec.sh` | 全仓 spec 骨架校验入口 | `./harness/verify-spec.sh` | 0 合规 / 1 有漂移 |
| `check_spec.py` | 上者的实现（可单跑） | `python3 harness/check_spec.py [--allow-empty]` | 0 / 1 |
| `verify-e2e.sh` | 端到端（Playwright） | `./harness/verify-e2e.sh [filter] headless` | 0 / 1 / **2 未集成** |
| `verify-visual.sh` | 原型视觉对照 | `./harness/verify-visual.sh specs/NNN-<name>` | 0 / 1 / **2 未集成** |
| `env.sh` | 变量出口（只放路径，不放密钥） | `source harness/env.sh` | — |
| `README.md` | 契约说明 + capability 补齐步骤 | — | — |

**两个桩的语义**：`verify-e2e.sh` / `verify-visual.sh` 生成即 `exit 2`（未集成），并打印补齐步骤。
`/leanspec-propose` 的硬规则要求 UI 需求「E2E 跑绿」、原型「视觉对照」，所以在项目没集成
Playwright / side-by-side 之前，propose 必须把这条登记成**前置任务**，而不是写「跑绿」。
**谁把 `exit 2` 改成 `exit 0`，谁就是在验收里造假。**

`check_spec.py` 校验两种形态（单文件五段 / 三件套齐全），空项目用 `--allow-empty` 返回 0。
它相对原版只改了两处：用法注释 + 新增 `--allow-empty`，判定逻辑逐行一致。

---

## 6. 验收（二值判定，全绿才算完成）

- [ ] `git -C <dir> rev-parse --is-inside-work-tree` 退出码 0
- [ ] `.lean-spec/config.json` 存在，`ConvertFrom-Json` 不抛错
- [ ] `.lean-spec/templates/*.md` 数量 **≥ 8**
- [ ] `.lean-spec/TEMPLATES.md` 存在
- [ ] `leanspec list` 退出码 0（空项目 `No specs found` 也算过；**既有 spec 解析失败只记 NOTE**，那是项目内容问题，不算 init 失败）
- [ ] `harness/` 五个脚本 + README 齐全（未加 `-SkipHarness` 时）
- [ ] `python harness/check_spec.py --allow-empty` 退出码 0（已有 spec 有漂移时脚本只给 NOTE，不算 init 失败）
- [ ] 脚本进程退出码 0

脚本打印 `改动 N 项 | 跳过 M 项 | 失败 K 项`，失败时退出码 1。

---

## 7. 坑（每条都实测过）

1. **`--template` 只认绝对路径**：给模板名、相对路径、甚至不存在的路径，都会**静默回落到默认 `spec-template`**，命令照样 `✓ Created spec`。判断是否生效只看生成文件的体积与二级标题。
2. **用 `requirements-template` 建出的单文件 spec 会被 `check_spec.py` 判不合骨架** —— 它没有 Design/Plan/Test/Notes。需求驱动本来就该走三件套（补 `design.md` + `tasks.md`）。
3. **MCP 的 cwd 是写死的**：DSH profile 里 `mcp-leanspec` 的 `cwd` 固定指向某个项目。换 workspace 后 MCP 仍读**旧项目**，`list_specs` 会给出别人的 spec。本项目用 CLI；要用 MCP 就改 profile 的 `cwd` 并重启。
4. **CLI 不在 PATH**：用 `npx -y -p @leanspec/cli@0.3.0 leanspec <cmd>`。直接 `npx @leanspec/cli` 会报 `could not determine executable to run`（包里两个 bin）。
5. **CLI 没有 `--cwd`**：必须先切到目标目录再执行，否则写进调用者的当前目录（脚本用 `Push-Location` 保证）。
6. **`init` 幂等**：已存在的 config / template / `AGENTS.md` 不覆盖（实测哈希与 mtime 都不变）。
7. **`create` 前必须有 `.lean-spec`**：否则报 `Could not find .lean-spec directory. Run 'lean-spec init' first.`
8. **`validate` / `rel` 在 0.3.0 不可用**：报 `not yet migrated to the adapter API`。`harness/check_spec.py` 才是可靠口径。
9. **`.sh` 必须 LF**：Windows 上存成 CRLF 会让 bash 报 `$'\r': command not found`。脚本由本技能以 LF 写入，别用记事本改。

---

## 8. 与其它 /leanspec-* 的衔接

```
/leanspec-init → /leanspec-explore → /leanspec-propose → /leanspec-apply → /leanspec-archive
```

初始化完成后提示用户：
- 想清楚要做什么 → `/leanspec-explore`
- 直接开新 spec → `/leanspec-propose`
- 技术栈还是 TBD → 先跑 `/stack-decision` 并回填 `AGENTS.md`

---

## 9. 汇报格式

```markdown
## LeanSpec 初始化完成

| 项 | 状态 | 证据 |
|---|---|---|
| git 仓库 | ✅ 已存在 / 🆕 git init | `git rev-parse ...` 退出码 0 |
| .lean-spec | ✅ / 🆕 | config.json 可解析 |
| 模板 | ✅ 8/8 | `leanspec templates list` 列出 8 项 |
| TEMPLATES.md | ✅ / 🆕 | 模板选型与绝对路径用法 |
| specs/ | ✅ | `specs/README.md` 就位 |
| harness/ | ✅ 6 文件 / 跳过 | `verify-spec.sh` 实跑 exit 0；两个桩 exit 2 |
| AGENTS.md | ✅ 保留 / 🆕 骨架 | 技术栈 TBD 待人工补齐 |

改动 N 项 / 跳过 M 项 / 失败 0 项，退出码 0。
下一步：`/leanspec-propose`
```

失败项原样贴命令与退出码，不许用「应该可以」糊过去。

---

## 不做什么（避免越界）

- 不写 spec 正文、不替用户填技术栈、不改 `AGENTS.md` 里的人工内容
- 不代做 `git commit`、不建远端、不配 token
- 不把 e2e/visual 桩改成「假通过」；不假装项目已集成 Playwright / 视觉对比
- 不动已有 spec 的 `status` / `priority`（那是 `/leanspec-archive` 与 `leanspec update` 的活）
- 不给已有 `harness/` 的项目擅自改脚本（`-Force` 才会覆盖）
