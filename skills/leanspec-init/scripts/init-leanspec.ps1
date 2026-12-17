<#
.SYNOPSIS
    LeanSpec 工作区初始化器（幂等）。

.DESCRIPTION
    按固定顺序把当前工作区变成可用的 LeanSpec 工程：
      1. git 先行 —— 不在 git 仓库里就先 git init
      2. .lean-spec 初始化（leanspec init -y，缺 CLI 时手工补最小骨架）
      3. 补齐 8 份模板（/leanspec-propose、/leanspec-apply 依赖）
      4. 验收 —— 配置可解析、模板齐全、leanspec list 退出码 0、git 可用

    已有文件默认不覆盖；需要整体刷新模板时加 -Force。

.PARAMETER Path
    目标工作区目录，默认当前目录。

.PARAMETER LeanspecVersion
    PATH 上没有 leanspec 时，经 npx 使用的 @leanspec/cli 版本。

.PARAMETER Force
    用规范模板整体覆盖 .lean-spec/templates 与 specs/README.md。

.EXAMPLE
    pwsh -File scripts/init-leanspec.ps1
.EXAMPLE
    pwsh -File scripts/init-leanspec.ps1 -Path C:\path\to\project -Force
#>
[CmdletBinding()]
param(
    [string]$Path = (Get-Location).Path,
    [string]$LeanspecVersion = '0.3.0',
    [switch]$Force,
    [switch]$SkipHarness
)

$ErrorActionPreference = 'Stop'

$script:Results = New-Object System.Collections.Generic.List[object]
$script:Failures = New-Object System.Collections.Generic.List[string]

function Add-Result {
    param([ValidateSet('OK', 'FIX', 'SKIP', 'NOTE', 'FAIL')][string]$Level, [string]$Message)
    $tag = switch ($Level) {
        'OK' { '[ OK ]' }
        'FIX' { '[FIX ]' }
        'SKIP' { '[SKIP]' }
        'NOTE' { '[NOTE]' }
        'FAIL' { '[FAIL]' }
    }
    Write-Host "$tag $Message"
    $script:Results.Add([pscustomobject]@{ Level = $Level; Message = $Message }) | Out-Null
    if ($Level -eq 'FAIL') { $script:Failures.Add($Message) | Out-Null }
}

# ---------------------------------------------------------------- 0. 目标目录
if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
    Write-Host "[FAIL] 目标目录不存在: $Path"
    exit 1
}
$root = (Resolve-Path -LiteralPath $Path).ProviderPath
Write-Host ''
Write-Host '====== LeanSpec init ======'
Write-Host "目标: $root"
Write-Host ''

# ---------------------------------------------------------------- 1. git 先行
$git = Get-Command git -ErrorAction SilentlyContinue
if (-not $git) {
    Add-Result FAIL '未找到 git 可执行文件 —— LeanSpec 要求工作区在 git 仓库内，请先安装 git'
    exit 1
}

$inRepo = $false
& git -C $root rev-parse --is-inside-work-tree *> $null
if ($LASTEXITCODE -eq 0) { $inRepo = $true }

if ($inRepo) {
    $top = (& git -C $root rev-parse --show-toplevel 2>$null | Select-Object -First 1)
    Add-Result SKIP "已是 git 仓库（top-level: $top）"
} else {
    & git -C $root init --quiet 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Add-Result FAIL 'git init 失败，请手工执行 git init 后重试'
        exit 1
    }
    Add-Result FIX "已执行 git init（$root）"
    $email = (& git -C $root config user.email 2>$null | Select-Object -First 1)
    if ([string]::IsNullOrWhiteSpace($email)) {
        Add-Result NOTE 'git 还没有 user.email，首次提交前请先配置 identity（git config user.email / user.name）'
    }
    $hasHead = $false
    & git -C $root rev-parse --verify HEAD *> $null
    if ($LASTEXITCODE -eq 0) { $hasHead = $true }
    if (-not $hasHead) {
        Add-Result NOTE '仓库还没有首个 commit（本脚本不代提交）—— 建议：git add -A && git commit -m "chore: init leanspec"'
    }
}

# ---------------------------------------------------------------- 2. leanspec CLI
function Resolve-Leanspec {
    foreach ($name in @('leanspec', 'lean-spec')) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd) { return [pscustomobject]@{ Kind = 'exe'; Exe = $cmd.Source; Label = $cmd.Source } }
    }
    foreach ($name in @('npx.cmd', 'npx')) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd) {
            return [pscustomobject]@{
                Kind  = 'npx'
                Exe   = $cmd.Source
                Label = "$($cmd.Source) -p @leanspec/cli@$LeanspecVersion"
            }
        }
    }
    return $null
}

# 注意：不要 return 退出码 —— 函数返回值会混进管道输出。退出码写进脚本变量。
# CLI 没有 --cwd 参数，必须切到目标目录再执行，否则会写进调用者的当前目录。
function Invoke-Leanspec {
    param([string[]]$Arguments)
    Push-Location -LiteralPath $root
    try {
        if ($script:LS.Kind -eq 'exe') {
            & $script:LS.Exe @Arguments
        } else {
            & $script:LS.Exe -y -p "@leanspec/cli@$LeanspecVersion" leanspec @Arguments
        }
        $script:LastLeanspecExit = $LASTEXITCODE
    } finally {
        Pop-Location
    }
}

$LS = Resolve-Leanspec
$cliOk = $false
if ($LS) {
    Add-Result OK "Leanspec CLI: $($LS.Label)"
    $cliOk = $true
} else {
    Add-Result NOTE 'PATH 上既没有 leanspec 也没有 npx —— 走手工最小骨架（CLI 相关命令不可用）'
}

# ---------------------------------------------------------------- 3. .lean-spec 初始化
$configPath = Join-Path $root '.lean-spec\config.json'
if (Test-Path -LiteralPath $configPath) {
    Add-Result SKIP '.lean-spec/config.json 已存在'
} else {
    if ($cliOk) {
        Write-Host ''
        Invoke-Leanspec @('init', '-y')
        $code = $script:LastLeanspecExit
        Write-Host ''
        if ($code -ne 0 -or -not (Test-Path -LiteralPath $configPath)) {
            Add-Result FAIL "leanspec init 失败（exit=$code）"
        }
    }
}

if (-not (Test-Path -LiteralPath $configPath)) {
    # 手工最小骨架：与 leanspec init -y 的产物对齐
    foreach ($dir in @('.lean-spec\templates', '.lean-spec\schemas', 'specs')) {
        $full = Join-Path $root $dir
        if (-not (Test-Path -LiteralPath $full)) { New-Item -ItemType Directory -Force -Path $full | Out-Null }
    }
    $config = @'
{
  "specsDir": "specs",
  "draftStatus": {
    "enabled": false
  },
  "validation": {
    "maxLines": 400,
    "warnLines": 200,
    "maxTokens": 5000,
    "warnTokens": 3500
  },
  "features": {
    "tokenCounting": true,
    "dependencyGraph": true
  }
}
'@
    Set-Content -LiteralPath $configPath -Value $config -Encoding utf8
    Add-Result FIX '已手工写入 .lean-spec/config.json（最小骨架）'
} else {
    Add-Result OK '.lean-spec/config.json 就位'
}

# ---------------------------------------------------------------- 4. 模板（8 份）
$proposeTemplates = Join-Path $env:USERPROFILE '.dsh\skills\leanspec-propose\templates'
$bundledTemplates = Join-Path $PSScriptRoot '..\references\templates'
$templateSource = $null
foreach ($candidate in @($proposeTemplates, $bundledTemplates)) {
    if (Test-Path -LiteralPath $candidate) {
        $count = (Get-ChildItem -LiteralPath $candidate -Filter '*.md' -File -ErrorAction SilentlyContinue).Count
        if ($count -ge 8) { $templateSource = (Resolve-Path -LiteralPath $candidate).ProviderPath; break }
    }
}

$templatesDir = Join-Path $root '.lean-spec\templates'
if (-not (Test-Path -LiteralPath $templatesDir)) { New-Item -ItemType Directory -Force -Path $templatesDir | Out-Null }

if (-not $templateSource) {
    Add-Result FAIL '找不到 8 份规范模板（leanspec-propose/templates 与技能自带 references/templates 都不可用）'
} else {
    $copied = 0
    $kept = 0
    foreach ($file in Get-ChildItem -LiteralPath $templateSource -Filter '*.md' -File) {
        $dest = Join-Path $templatesDir $file.Name
        if ((Test-Path -LiteralPath $dest) -and (-not $Force)) { $kept++; continue }
        Copy-Item -LiteralPath $file.FullName -Destination $dest -Force
        $copied++
    }
    if ($copied -gt 0) { Add-Result FIX "模板已写入 $copied 份（来源: $templateSource）" }
    if ($kept -gt 0) { Add-Result SKIP "已存在 $kept 份模板未覆盖（要整体刷新加 -Force）" }
}

$templateCount = (Get-ChildItem -LiteralPath $templatesDir -Filter '*.md' -File -ErrorAction SilentlyContinue).Count
if ($templateCount -lt 8) {
    Add-Result FAIL "模板不足：$templateCount/8（/leanspec-propose 会读不到 requirements/design/tasks 模板）"
} else {
    Add-Result OK "模板齐全：$templateCount 份"
}

# ---------------------------------------------------------------- 5. specs/ 与 AGENTS.md
$specsDir = Join-Path $root 'specs'
if (-not (Test-Path -LiteralPath $specsDir)) { New-Item -ItemType Directory -Force -Path $specsDir | Out-Null }

$specsReadme = Join-Path $specsDir 'README.md'
if ((-not (Test-Path -LiteralPath $specsReadme)) -or $Force) {
    $readme = @'
# Specs

This directory contains LeanSpec specifications for this project.

## Quick Start

```bash
# Create a new spec
leanspec create my-feature

# List all specs
leanspec list

# View the board
leanspec board

# Validate specs
leanspec validate
```

## Structure

Each spec lives in a numbered directory with a `README.md` file:

```
├── 001-feature-name/
│   └── README.md
└── 002-another-feature/
    └── README.md
```

## Spec Status Values

- `draft` - Being authored or refined
- `planned` - Not yet started
- `in-progress` - Currently being worked on
- `complete` - Finished
- `archived` - No longer relevant

## Learn More

Visit [leanspec.dev](https://leanspec.dev) for documentation.
'@
    Set-Content -LiteralPath $specsReadme -Value $readme -Encoding utf8
    Add-Result FIX '已写入 specs/README.md'
}

$agentsPath = Join-Path $root 'AGENTS.md'
if (Test-Path -LiteralPath $agentsPath) {
    Add-Result SKIP 'AGENTS.md 已存在（保留不动，技术栈/约定请人工维护）'
} else {
    $agents = @'
# AGENTS.md

> 本文件是 AI 代理进入本项目的入口。LeanSpec 的 `/leanspec-propose`、`/leanspec-apply` 会先读这里。

## 项目上下文

- **技术栈**: TBD（前端 / 后端 / 数据库 / 部署，请人工补齐）
- **目录约定**: `specs/` 存放 LeanSpec spec，`docs/` 存放架构与契约文档
- **不得手工创建 spec 目录**: 一律用 `lean-spec create` / MCP `create` 工具

## SDD 工作流

```
BEFORE: board → search → 查重
DURING: update --status in-progress → 编码 → 记录决策
AFTER:  记录结果 → update --status complete
```

## 关键命令

| 动作 | 命令 |
|------|------|
| 项目看板 | `lean-spec board` |
| 列 spec | `lean-spec list` |
| 新建 spec | `lean-spec create <name> [--template .lean-spec/templates/<tpl>.md]` |
| 改状态 | `lean-spec update <spec> --status <status>` |
| 校验 | `lean-spec validate` |

> `--template` 必须给路径；只给模板名会回落到默认 spec-template（0.3.0 实测）。
'@
    Set-Content -LiteralPath $agentsPath -Value $agents -Encoding utf8
    Add-Result FIX '已写入 AGENTS.md 最小骨架（技术栈 TBD，待人工补齐）'
}

# ---------------------------------------------------------------- 6. 模板说明 + harness
$templatesDoc = Join-Path $root '.lean-spec\TEMPLATES.md'
$templatesDocSrc = Join-Path $PSScriptRoot '..\references\TEMPLATES.md'
if ((-not (Test-Path -LiteralPath $templatesDoc)) -or $Force) {
    if (Test-Path -LiteralPath $templatesDocSrc) {
        Copy-Item -LiteralPath $templatesDocSrc -Destination $templatesDoc -Force
        Add-Result FIX '已写入 .lean-spec/TEMPLATES.md（模板选型与 --template 用法）'
    } else {
        Add-Result NOTE '.lean-spec/TEMPLATES.md 源文件缺失，跳过'
    }
}

$harnessDir = Join-Path $root 'harness'
if ($SkipHarness) {
    Add-Result SKIP '按 -SkipHarness 跳过 harness/'
} else {
    $harnessSrc = Join-Path $PSScriptRoot '..\assets\harness'
    if (-not (Test-Path -LiteralPath $harnessSrc)) {
        Add-Result FAIL '找不到 harness 资产目录（技能 assets/harness 缺失）'
    } else {
        if (-not (Test-Path -LiteralPath $harnessDir)) { New-Item -ItemType Directory -Force -Path $harnessDir | Out-Null }
        $hCopied = 0
        $hKept = 0
        foreach ($file in Get-ChildItem -LiteralPath $harnessSrc -File) {
            $dest = Join-Path $harnessDir $file.Name
            if ((Test-Path -LiteralPath $dest) -and (-not $Force)) { $hKept++; continue }
            Copy-Item -LiteralPath $file.FullName -Destination $dest -Force
            $hCopied++
        }
        if ($hCopied -gt 0) { Add-Result FIX "harness/ 已写入 $hCopied 个文件" }
        if ($hKept -gt 0) { Add-Result SKIP "harness/ 已存在 $hKept 个文件未覆盖（要刷新加 -Force）" }
    }
}

# ---------------------------------------------------------------- 7. 验收
try {
    $null = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
    Add-Result OK '.lean-spec/config.json 可解析'
} catch {
    Add-Result FAIL ".lean-spec/config.json 解析失败: $($_.Exception.Message)"
}

if ($cliOk) {
    & git -C $root rev-parse --is-inside-work-tree *> $null
    $gitNow = ($LASTEXITCODE -eq 0)
    $listOut = Invoke-Leanspec @('list') 2>&1 | Out-String
    $listCode = $script:LastLeanspecExit
    $listOut -split "`r?`n" | Where-Object { $_.Trim() -ne '' } | Select-Object -First 6 | ForEach-Object { Write-Host "       $_" }
    if ($listCode -eq 0) {
        Add-Result OK 'leanspec list 退出码 0'
    } else {
        Add-Result NOTE "init 产物没问题，但 leanspec list 退出码 $listCode —— 项目里既有 spec 解析失败（见上方 Error 行），/leanspec-propose 也会被它绊住；属既有内容，不代修"
    }
    if (-not $gitNow) { Add-Result FAIL 'git 不可用（rev-parse 失败）' }
}

# harness 自检：空项目（--allow-empty）应为 0；已有 spec 有漂移只提示，不算 init 失败
if ((-not $SkipHarness) -and (Test-Path -LiteralPath (Join-Path $harnessDir 'check_spec.py'))) {
    $py = $null
    foreach ($candidate in @('python', 'python3', 'py')) {
        $cmd = Get-Command $candidate -ErrorAction SilentlyContinue
        if ($cmd) { $py = $cmd.Source; break }
    }
    if (-not $py) {
        Add-Result NOTE '没找到 python3/python，harness 自检跳过（脚本已就位）'
    } else {
        Push-Location -LiteralPath $root
        try {
            $specOut = & $py 'harness/check_spec.py' '--allow-empty' 2>&1 | Out-String
            $specCode = $LASTEXITCODE
        } finally {
            Pop-Location
        }
        $specOut -split "`r?`n" | Where-Object { $_.Trim() -ne '' } | Select-Object -Last 2 | ForEach-Object { Write-Host "       $_" }
        if ($specCode -eq 0) {
            Add-Result OK 'harness/check_spec.py 自检退出码 0'
        } else {
            Add-Result NOTE "harness 已就位，但现有 spec 有骨架漂移（check_spec 退出码 $specCode）—— 跑 ./harness/verify-spec.sh 看明细，属既有内容不代修"
        }
    }
}

# ---------------------------------------------------------------- 8. 汇总
Write-Host ''
Write-Host '====== 汇总 ======'
$fix = @($script:Results | Where-Object { $_.Level -eq 'FIX' }).Count
$skip = @($script:Results | Where-Object { $_.Level -eq 'SKIP' }).Count
$fail = $script:Failures.Count
Write-Host "改动 $fix 项 | 跳过 $skip 项 | 失败 $fail 项"
Write-Host ''
Add-Result NOTE 'MCP 的 leanspec 服务端 cwd 固定在 DSH 配置里；换项目后 MCP 仍指向旧项目。本项目请用 CLI（lean-spec / npx），或改 profile 里 mcp-leanspec 的 cwd。'

if ($fail -gt 0) {
    Write-Host ''
    Write-Host "初始化未通过：$fail 项失败" -ForegroundColor Red
    exit 1
}

Write-Host ''
Write-Host '下一步：'
Write-Host '  1. /leanspec-propose  创建第一个 spec'
Write-Host '  2. /leanspec-apply    实现 spec 任务'
Write-Host '  3. /leanspec-archive  完成后归档'
if (-not $SkipHarness) {
    Write-Host '  4. ./harness/verify-spec.sh  校验 spec 骨架（WSL 里跑）'
    Write-Host '     verify-e2e.sh / verify-visual.sh 目前是桩（exit 2 = 未集成），别改成 0'
}
Write-Host ''
exit 0
