# dsh-leanspec 配套 Skills

这里的 7 个 skill 与 `dsh-leanspec` 面板配套使用：面板负责**看、改、存** `specs/` 下的文件，这些 skill 负责**把 Spec 写出来、做出来、验绿、结项**。

## 目录

| Skill | 用途 |
|---|---|
| [`leanspec-init`](leanspec-init/SKILL.md) | 一次性初始化工作区：git 仓库、`.lean-spec`（config + 8 模板 + `TEMPLATES.md`）、`specs/`、`AGENTS.md`、`harness/` |
| [`stack-decision`](stack-decision/SKILL.md) | 新项目或技术栈变更时，按维度逐个确认选型，产出 `stack-decision.md`（永不自动选择） |
| [`leanspec-explore`](leanspec-explore/SKILL.md) | 探索模式：只读代码、讨论方案、画图思考，不写应用代码 |
| [`leanspec-propose`](leanspec-propose/SKILL.md) | 创建新 Spec：自动识别需求驱动 / 设计驱动 / 缺陷修复，生成需求、设计与任务文件 |
| [`leanspec-apply`](leanspec-apply/SKILL.md) | 按 `tasks.md` 逐项实现，完成一项验证一项并勾选 |
| [`leanspec-complete`](leanspec-complete/SKILL.md) | 单个 Spec 的出口门禁：跑验证点、harness、e2e / 视觉检查，全绿才允许标记 complete |
| [`leanspec-archive`](leanspec-archive/SKILL.md) | 归档已完成 Spec（状态转换 + 结项日期；默认不移动目录） |

## 推荐流程

```text
/stack-decision → /leanspec-init → /leanspec-explore → /leanspec-propose
                  → /leanspec-apply → /leanspec-complete → /leanspec-archive
```

- 新项目技术栈未定：先 `/stack-decision`
- 工作区还没有 `.lean-spec/`：先 `/leanspec-init`
- 只是想不清楚要做什么：用 `/leanspec-explore`
- 想清楚后：`/leanspec-propose` 建 Spec，再 `/leanspec-apply` 实施
- 实施完成：`/leanspec-complete` 过出口门禁，最后 `/leanspec-archive` 结项

## 安装

DSH 会从以下两个默认位置自动发现 `<name>/SKILL.md`（并监听目录变更，无需重启）：

- 用户级（所有项目可用）：`~/.dsh/skills/<name>/SKILL.md`
- 项目级（仅当前项目）：`<项目根>/.dsh/skills/<name>/SKILL.md`

**推荐：用户级安装**

```powershell
# PowerShell（Windows）
New-Item -ItemType Directory -Force "$HOME\.dsh\skills" | Out-Null
Get-ChildItem .\skills -Directory | Copy-Item -Destination "$HOME\.dsh\skills" -Recurse -Force
```

```bash
# WSL / bash
mkdir -p ~/.dsh/skills
cp -r skills/leanspec-* skills/stack-decision ~/.dsh/skills/
```

安装后无需额外注册：DSH 扫描 `~/.dsh/skills` 根目录下的子目录（每个子目录一个 `SKILL.md`）。

> 说明：`leanspec-init` 的 `SKILL.md` 里演示命令按 `~/.dsh/skills/` 编写；若改为项目级安装，把其中的脚本路径替换成项目内路径即可，脚本本身会优先按自身所在目录查找模板与 `harness/` 资产。

## 源文件说明

- 每个目录都是一个独立的 DSH skill（`SKILL.md` 带 YAML frontmatter，含 `name` 与 `description`）。
- `leanspec-init` 附带 `scripts/init-leanspec.ps1`、`assets/harness/`、`references/templates/`（8 份模板）。
- `leanspec-propose` 附带 `templates/`（8 份模板，与 `leanspec-init/references/templates/` 保持一致）。
- 所有 `*.sh` 脚本使用 LF 换行；Windows 下请在 WSL 里运行。
