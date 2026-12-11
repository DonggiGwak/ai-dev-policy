<#
.SYNOPSIS
  정책 저장소의 내용으로 배포 묶음(policy-bundle-v<통합 버전>.zip)을 만든다.

.DESCRIPTION
  저장소 루트의 bundle-spec.json에 적힌 원본(policy/, skills/, entry/, migrations/, tools/policy-sync.ps1)을
  각 프로젝트의 대상 경로(Docs/AI/policy/, .claude/skills/, .agents/skills/ 등)로 배치한 묶음을 만든다.
  만들기 전에 사본 머리말의 통합 버전, 관리 스킬 표식, 진입 파일 공통부의 버전 줄을 확인하고, 다르면 중단한다.
  결과: <OutDir>\policy-bundle-v<버전>\ (폴더)와 <OutDir>\policy-bundle-v<버전>.zip

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-policy-bundle.ps1
  (기본 출력 폴더: 저장소의 dist\)
#>
[CmdletBinding()]
param(
    [string]$OutDir
)

$ErrorActionPreference = 'Stop'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if (-not $OutDir) { $OutDir = Join-Path $Root 'dist' }
if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }
$OutDir = (Resolve-Path -LiteralPath $OutDir).Path

function Read-Text([string]$p) { [IO.File]::ReadAllText($p, $Utf8) }
function Get-Sha([string]$p) { (Get-FileHash -Algorithm SHA256 -LiteralPath $p).Hash.ToLowerInvariant() }
function Join-Under([string]$root, [string]$rel) { Join-Path $root ($rel -replace '/', '\') }
function Copy-To([string]$src, [string]$dst) {
    $d = Split-Path -Parent $dst
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
    Copy-Item -LiteralPath $src -Destination $dst
}

$spec = Read-Text (Join-Path $Root 'bundle-spec.json') | ConvertFrom-Json
$ver = $spec.unified.version
$name = "policy-bundle-$ver"
$stage = Join-Path $OutDir $name
$zip = Join-Path $OutDir "$name.zip"
if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
New-Item -ItemType Directory -Path $stage | Out-Null

$errors = @()
$files = @()

# 기준 문서
foreach ($f in $spec.files) {
    $src = Join-Under $Root $f.source
    if (-not (Test-Path -LiteralPath $src)) { $errors += "없음: $($f.source)"; continue }
    $head = (Get-Content -LiteralPath $src -Encoding UTF8 -TotalCount 8) -join "`n"
    if ($head -notmatch [regex]::Escape("> 통합 버전: $ver |")) { $errors += "머리말의 통합 버전이 $ver 이(가) 아님: $($f.source)" }
    Copy-To $src (Join-Under $stage ('files/' + $f.target))
    $files += [ordered]@{ path = $f.target; sha256 = (Get-Sha $src); skill = $null }
}

# 관리 스킬
foreach ($sk in $spec.skills) {
    $dir = (Resolve-Path -LiteralPath (Join-Under $Root $sk.source)).Path
    $skillMd = Join-Path $dir 'SKILL.md'
    if (-not (Test-Path -LiteralPath $skillMd)) { $errors += "SKILL.md 없음: $($sk.source)"; continue }
    if (-not (Read-Text $skillMd).Contains('AI 개발 작업 관리 관리 스킬 v')) { $errors += "관리 표식 없음: $($sk.source)/SKILL.md" }
    foreach ($fi in (Get-ChildItem -LiteralPath $dir -Recurse -File | Sort-Object FullName)) {
        $rel = $sk.target + '/' + ($fi.FullName.Substring($dir.Length + 1) -replace '\\', '/')
        Copy-To $fi.FullName (Join-Under $stage ('files/' + $rel))
        $files += [ordered]@{ path = $rel; sha256 = (Get-Sha $fi.FullName); skill = $sk.target }
    }
}

# 동기화 스크립트(관리 파일로 함께 배포)
$tool = Join-Under $Root $spec.tool.source
Copy-To $tool (Join-Under $stage ('files/' + $spec.tool.target))
$files += [ordered]@{ path = $spec.tool.target; sha256 = (Get-Sha $tool); skill = $null }

# 표식 구간·이행 메모
$blocks = @()
foreach ($b in $spec.blocks) {
    $src = Join-Under $Root $b.source
    if (-not (Test-Path -LiteralPath $src)) { $errors += "없음: $($b.source)"; continue }
    $text = Read-Text $src
    if (-not $text.Contains("통합 $ver ") -and -not $text.Contains("통합 버전: $ver ")) { $errors += "표식 구간의 버전 줄이 $ver 이(가) 아님: $($b.source)" }
    Copy-To $src (Join-Under $stage $b.source)
    $blocks += [ordered]@{ target = $b.target; source = $b.source; sha256 = (Get-Sha $src) }
}
$migrations = @()
foreach ($mg in $spec.migrations) {
    $src = Join-Under $Root $mg.source
    if (-not (Test-Path -LiteralPath $src)) { $errors += "없음: $($mg.source)"; continue }
    Copy-To $src (Join-Under $stage $mg.source)
    $migrations += [ordered]@{ version = $mg.version; source = $mg.source; sha256 = (Get-Sha $src) }
}
if (-not ($spec.migrations | Where-Object { $_.version -eq $ver })) { $errors += "이행 메모에 $ver 항목이 없음(수작업이 없으면 '- 수작업 항목 없음.'으로 시작하는 파일을 둔다)" }
$createIfMissing = @()
foreach ($c in $spec.createIfMissing) {
    if (-not ($files | Where-Object { $_.path -eq $c.from })) { $errors += "createIfMissing 원본이 묶음에 없음: $($c.from)" }
    $createIfMissing += $c
}

if ($errors.Count -gt 0) {
    Remove-Item -LiteralPath $stage -Recurse -Force
    Write-Output '묶음을 만들지 않았습니다.'
    $errors | ForEach-Object { Write-Output "  - $_" }
    exit 1
}

$manifest = [ordered]@{
    format = 1
    bundle = $name
    unified = [ordered]@{ version = $ver; date = $spec.unified.date }
    composition = $spec.composition
    skillsLine = $spec.skillsLine
    builtAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz')
    files = $files
    blocks = $blocks
    createIfMissing = $createIfMissing
    migrations = $migrations
}
[IO.File]::WriteAllText((Join-Path $stage 'manifest.json'), (($manifest | ConvertTo-Json -Depth 6) + "`n"), $Utf8)

Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($stage, $zip)
$size = (Get-Item -LiteralPath $zip).Length
Write-Output "묶음: $zip"
Write-Output ("파일 {0}개 + 표식 구간 {1}개 + 이행 메모 {2}개, {3:N0} 바이트, SHA-256 {4}" -f $files.Count, $blocks.Count, $migrations.Count, $size, (Get-Sha $zip))
