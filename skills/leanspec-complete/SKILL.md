---
name: leanspec-complete
version: 1.0.0
description: Close out one Spec through an exit gate. Runs every verification point written in the spec, the spec's own executable commands, the full harness suite, and spec-scoped E2E/visual checks; only when everything is green does it check off boxes and set status to complete. Use when implementation is believed finished and the spec needs proof before archiving, or when the user asks to verify/finish/complete a specific spec.
---

把「我觉得做完了」变成「验证跑绿了」。

**输入**：spec 编号 / 目录名 / 唯一子串（如 `003`、`003-my-feature`）。省略时先列 `in-progress` 的 spec 让用户选。
**输出**：验证报告（验证点 / 命令 / harness / e2e 各带退出码）+ 是否允许 complete 的结论。

> 本技能只做**出口门禁**：不写业务代码（`/leanspec-apply`）、不改需求范围、不归档（`/leanspec-archive`）。

---

## 0. 分工

| 技能 | 管什么 |
|------|--------|
| `/leanspec-apply` | 写代码，逐任务推进、勾 `tasks.md` |
| **`/leanspec-complete`（本技能）** | **整 spec 出口门禁**：跑验证点 + 命令 + harness + e2e，全绿才允许标 complete |
| `/leanspec-archive` | 只做状态转换与结项记录 |

---

## 1. 前置检查（缺一项就停，不要硬跑）

```bash
git rev-parse --is-inside-work-tree          # 必须在 git 仓库内
test -f .lean-spec/config.json               # 没有 → 先 /leanspec-init
test -x harness/verify-one.sh || test -f harness/verify-one.sh   # 没有 → /leanspec-init 补齐
```

`harness/verify-one.sh` 缺失时不要自己发明流程：先跑 `/leanspec-init`（幂等，只补缺的文件）。

---

## 2. 先列清单，别急着跑

```bash
./harness/verify-one.sh <spec> --dry-run
```

它会打印：形态（单文件/多文件）· 是否 UI 需求 · 是否有原型资产 · 验证点勾选数 · 可执行命令数 · 将要跑的 harness。

**然后人工读一遍 spec**，确认三件事（这一步不能省，脚本不会判断「验证点是否真的对应需求」）：

1. `requirements.md` 的每条 AC，是否在 `## Test` / `tasks.md` 里有对应验证点
2. 每个 `$ ` 命令是否真在验证那条结论（出现 `echo ok` 这种凑数命令 → 打回）
3. UI 需求有没有 e2e 任务；带原型有没有视觉对照任务

---

## 3. 实跑

```bash
./harness/verify-one.sh <spec>                          # 实跑
./harness/verify-one.sh <spec> --fail-fast               # 首条红即停（含 harness）
./harness/verify-one.sh <spec> --timeout 1800            # 单条命令超时（默认 600s）
./harness/verify-one.sh <spec> --no-harness              # 只跑 spec 自带命令
```

脚本做的三件事：

| 步骤 | 内容 | 判定 |
|------|------|------|
| ① 验证命令 | spec 里 **fenced code block 内 `$ ` 开头的行**（唯一的可执行约定） | 每条 `exit 0` 才算绿 |
| ② harness 套件 | `verify-spec.sh`（骨架）；`verify-e2e.sh <slug> headless`（**仅当 spec 自己声明了 e2e**）；`verify-visual.sh <spec>`（**仅当** 有 `assets/prototype/` 或 `assets/routes.json`，或正文声明了 `verify-visual.sh`） | 0 绿 / 1 红 / **2 未集成** |
| ③ 汇总 | 绿 · 红 · 跳过 + 未勾验证点 + 阻塞项 | 0 全绿 / 1 有红或阻塞 / 2 无可自动验证项 |

**e2e 的触发条件是「spec 自己声明」**：正文里出现 `verify-e2e.sh` 或 `e2e/`。
这样后端 spec 里出现「提示 / 前端」这类词不会被误判成 UI 需求；只含关键词但没声明的，
脚本会给一条 ⚠️ 提醒，要求人工确认——**这是提醒，不是通过**。

`<slug>` = spec 目录名去掉编号（`004-ui-page` → `ui-page`），作为 e2e 的 grep 过滤词。

---

## 4. 判定矩阵（**没有全绿就是没完成**）

| 情况 | 结论 | 动作 |
|------|------|------|
| 命令全绿 + 验证点全勾 + 无阻塞 | ✅ 可 complete | 走第 5 步 |
| 有命令红（exit 1） | ❌ 不完成 | 修代码或修命令，重跑；不改验证点凑绿 |
| 有未勾验证点 | ❌ 不完成 | 跑对应验证后勾选（**只勾真跑过的**） |
| `verify-e2e.sh` exit 2 且 spec 声明了 e2e | ❌ 阻塞 | 补 Playwright 集成（登记为前置任务），或把 e2e 任务移出本 spec 并写明理由 |
| `verify-visual.sh` exit 2 且有原型资产/声明 | ❌ 阻塞 | 补 side-by-side，或人工逐页对照后把结论写进 `## Notes` 并注明「人工签字」 |
| 无任何可执行项（脚本 exit 2） | ⚠️ 无法自动证明 | 人工验证，把命令/时间/结果写进 `## Notes`，再勾选 |

**禁止** `leanspec update --status complete --force`。
CLI 的 `spec has N outstanding checklist item(s)` 拦截是最后一道闸，绕过去就是谎报。

---

## 5. 全绿后的收尾

1. **只勾真正验证过的**：`## Test` / `tasks.md` 里的 `- [ ]` → `- [x]`。没跑过的保持 `[ ]` 并说明原因。
2. 改状态：
   ```bash
   leanspec update <spec> --status complete
   ```
   未勾项没清干净时它会拒绝（这正是我们要的）。
3. 在 `## Notes` 追加一节，贴真实证据（命令 + 退出码 + 关键输出），格式：
   ```markdown
   ### 2026-11-26 · 完成验证

   ```
   $ ./harness/verify-one.sh 004-ui-page
     ✓ echo ok                      exit 0
     ✓ ./harness/verify-spec.sh     exit 0
   汇总: 绿 2 · 红 0 · 跳过 0
   ```
   ```
4. 提示用户：`/leanspec-archive` 做结项。

---

## 6. 汇报格式

```markdown
## Spec 完成门禁：<spec-id>

| 项 | 结果 | 证据 |
|---|---|---|
| 验证点 | 12/12 已勾 | README `## Test` + tasks.md |
| 自带命令 | 3/3 绿 | `./harness/verify-one.sh <spec>` |
| spec 骨架 | 绿 | `harness/verify-spec.sh` exit 0 |
| E2E | 绿 / 跳过（无 UI 需求）/ 阻塞（未集成） | filter `<slug>` |
| 视觉对照 | 绿 / 跳过（无原型）/ 阻塞 | `<spec>/assets` |

结论：✅ 可以 complete / ❌ 不能 complete（原因：<具体命令与退出码>）
```

失败项原样贴命令与退出码，**不许**写「应该没问题」。

---

## 7. 坑（实测）

1. **过滤词是 slug 不是标题**：`verify-e2e.sh` 用 `ui-page` 这类英文 slug，拿中文标题当 grep 词会 0 匹配。
2. **全量 e2e 很慢**：先 `--dry-run` 看要跑什么；Playwright 首次还要装 Chromium。
3. **全量 `pytest` 可能很慢**（数十秒起步）：超时别低于 600s；大项目用 `--timeout 1800`。
4. **Windows 与 WSL**：`.sh` 必须在 WSL 里跑（`wsl bash -lc "cd /mnt/<drive>/<repo> && ./harness/verify-one.sh 001"`）；`verify_one.py` 两边都能跑，但 spec 里的 `$ ` 命令是 shell 语法，Windows 原生 cmd 会挂。
5. **空 spec 返回 exit 2**：那是「无法证明」，不是「通过」，别当绿灯。
6. **`--fail-fast` 会同时中断命令循环与 harness 循环**，用于「先看第一个红」的场景。
7. **多文件 spec 的勾选分散**：`README` 的 `## Test`、`tasks.md` 的任务项都算；CLI 只统计 README 的，所以 `tasks.md` 里的未勾项要自己看住。

---

## 8. 不做什么

- 不改 spec 的需求范围与验收标准（要改先回 `/leanspec-propose`）
- 不为过 gate 删验证点、删命令、改 `--force`
- 不替用户判断「这条算人工验证过」—— 人工结论必须由用户确认
- 不归档（`/leanspec-archive`）、不提交 git（用户决定）
