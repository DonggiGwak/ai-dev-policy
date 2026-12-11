<#
.SYNOPSIS
  AI 개발 작업 관리 정책 배포 묶음을 이 저장소에 적용한다.

.DESCRIPTION
  정책 저장소(GitHub, 기본 DonggiGwak/ai-dev-policy)의 릴리스에 첨부된 policy-bundle-v*.zip을 받거나,
  지정한 zip·폴더 또는 다운로드 폴더의 zip을 써서 다음을 한다.
  1) manifest.json의 SHA-256으로 묶음 파일을 모두 확인한다(하나라도 다르면 중단).
  2) 정책 사본·관리 스킬은 바뀐 파일만 복사한다. 지난 동기화 뒤 손으로 고친 파일은 덮어쓰지 않고 보고한다.
     관리 표식이 없는 같은 이름의 스킬 폴더는 덮어쓰지 않는다.
  3) AGENTS.md·CLAUDE.md·POLICY_VERSION.md의 <!-- ai-policy:begin --> ~ <!-- ai-policy:end --> 구간만 교체한다.
     표식 밖(프로젝트 고유 내용)은 건드리지 않는다.
  4) 사용자 설정 파일은 없을 때만 만든다.
  5) POLICY_VERSION.md에 14.6 적용 기록 초안을 넣고, 현재 버전 이후의 이행 메모(수작업 항목)를 출력한다.
     수작업 항목은 AI 세션이 처리하고 적용 기록을 마무리한다.
  공개 저장소라 로그인·토큰이 필요 없다. 받는 순서: -Source → -Downloads(다운로드 폴더 검색) → 정책 저장소 릴리스(기본).
  종료 코드: 0 = 정상(변경 없음 포함), 3 = 건너뛴 항목 있음(로컬 수정·보호·표식 없음), 1 = 오류.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File Docs/AI/policy-sync.ps1 -DryRun
  (정책 저장소의 최신 릴리스로 미리 보기. -Version v2.0.0처럼 특정 릴리스를 지정할 수 있다)
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File Docs/AI/policy-sync.ps1 -By "<프로젝트> 간단작업"
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File Docs/AI/policy-sync.ps1 -Downloads
  (GitHub에 접속할 수 없을 때: 다운로드 폴더에서 가장 높은 버전의 policy-bundle-v*.zip을 찾는다)
#>
[CmdletBinding()]
param(
    [string]$Source,
    [string]$GitHub = 'DonggiGwak/ai-dev-policy',
    [string]$Version,
    [switch]$Downloads,
    [string]$DownloadsDir,
    [string]$Repo = (Get-Location).Path,
    [string]$By = '',
    [switch]$DryRun,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$MarkBegin = '<!-- ai-policy:begin -->'
$MarkEnd = '<!-- ai-policy:end -->'
$SkillMark = 'AI 개발 작업 관리 관리 스킬'
$Repo = (Resolve-Path -LiteralPath $Repo).Path

function Read-Text([string]$p) { [IO.File]::ReadAllText($p, $Utf8) }
function Write-Text([string]$p, [string]$t) {
    $d = Split-Path -Parent $p
    if ($d -and -not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
    [IO.File]::WriteAllText($p, $t, $Utf8)
}
function Get-Sha([string]$p) { (Get-FileHash -Algorithm SHA256 -LiteralPath $p).Hash.ToLowerInvariant() }
function ConvertTo-Ver([string]$v) { [version]($v.TrimStart('v')) }
function Join-Under([string]$root, [string]$rel) { Join-Path $root ($rel -replace '/', '\') }
function Format-Norm([string]$s) {
    $lines = ($s -replace "`r`n", "`n").Trim() -split "`n" | Where-Object { $_ -notmatch '^> 마지막 동기화:' }
    ($lines -join "`n")
}

function Get-GitHubBundle([string]$repoName, [string]$want, [string]$dir) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $headers = @{ 'User-Agent' = 'policy-sync'; Accept = 'application/vnd.github+json' }
    if ($want) { $uri = "https://api.github.com/repos/$repoName/releases/tags/$want" }
    else { $uri = "https://api.github.com/repos/$repoName/releases/latest" }
    try { $rel = Invoke-RestMethod -Uri $uri -Headers $headers -Method Get }
    catch {
        $code = 0
        if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
        if ($code -eq 404) { throw "정책 저장소($repoName)에서 릴리스를 찾지 못했습니다(404). 버전과 저장소 이름을 확인하세요." }
        throw "정책 저장소($repoName)에 접속하지 못했습니다: $($_.Exception.Message) 다른 곳에서 받은 zip이 있으면 -Downloads 또는 -Source로 실행하세요."
    }
    $asset = $rel.assets | Where-Object { $_.name -match '^policy-bundle-v\d+\.\d+\.\d+\.zip$' } | Select-Object -First 1
    if (-not $asset) { throw "릴리스 $($rel.tag_name)에 policy-bundle-v*.zip 첨부가 없습니다." }
    $out = Join-Path $dir $asset.name
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $out -UseBasicParsing -Headers @{ 'User-Agent' = 'policy-sync' }
    Write-Output "정책 저장소에서 받은 묶음: $repoName $($rel.tag_name) / $($asset.name)" | Out-Host
    return $out
}

function Find-DownloadedBundle([string]$dir, [string]$want) {
    if (-not $dir) {
        $dir = $null
        try { $dir = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}' } catch { }
        if ($dir) { $dir = [Environment]::ExpandEnvironmentVariables($dir) } else { $dir = Join-Path $env:USERPROFILE 'Downloads' }
    }
    if (-not (Test-Path -LiteralPath $dir)) { throw "다운로드 폴더가 없습니다: $dir" }
    $cands = @()
    foreach ($fi in (Get-ChildItem -LiteralPath $dir -File -Filter 'policy-bundle-v*.zip')) {
        if ($fi.Name -match '^policy-bundle-(v\d+\.\d+\.\d+)(?: ?\(\d+\))?\.zip$') {
            $cands += [pscustomobject]@{ Version = $matches[1]; Path = $fi.FullName; Time = $fi.LastWriteTime }
        }
    }
    if ($want) { $cands = @($cands | Where-Object { $_.Version -eq $want }) }
    if ($cands.Count -eq 0) { throw "다운로드 폴더($dir)에 policy-bundle-v*.zip이 없습니다. 정책 저장소 릴리스에서 zip을 내려받거나 -Source를 지정하세요." }
    $pick = $cands | Sort-Object @{ Expression = { ConvertTo-Ver $_.Version }; Descending = $true }, @{ Expression = { $_.Time }; Descending = $true } | Select-Object -First 1
    Write-Output "다운로드 폴더에서 찾은 묶음: $($pick.Path)" | Out-Host
    return $pick.Path
}

$work = Join-Path ([IO.Path]::GetTempPath()) ('policy-sync-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
$lockPath = Join-Under $Repo 'Docs/AI/.write-lock'
$script:lockOwned = $false
$script:exitCode = 0

function Save-State($plan, $state, $newVer, $bundleFile, $manifestSha, $now, $statePath) {
    $files = [ordered]@{}
    foreach ($x in $plan) {
        if ($x.Op -in 'create', 'update', 'same') { $files[$x.Path] = $x.Sha }
        elseif ($state -and $state.files -and $state.files.PSObject.Properties[$x.Path]) { $files[$x.Path] = $state.files.PSObject.Properties[$x.Path].Value }
    }
    $newState = [ordered]@{
        format = 1
        unified = $newVer
        bundle = $bundleFile
        manifestSha256 = $manifestSha
        syncedAt = $now
        files = $files
    }
    Write-Text $statePath (($newState | ConvertTo-Json -Depth 5) + "`n")
}

function Invoke-PolicySync {
    # 1. 묶음 받기
    if ($Source) { $src = (Resolve-Path -LiteralPath $Source).Path }
    elseif ($Downloads -or $DownloadsDir) { $src = Find-DownloadedBundle $DownloadsDir $Version }
    else { $src = Get-GitHubBundle $GitHub $Version $work }

    if ((Get-Item -LiteralPath $src).PSIsContainer) { $root = $src; $bundleFile = Split-Path -Leaf $src }
    else {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $root = Join-Path $work 'bundle'
        [IO.Compression.ZipFile]::ExtractToDirectory($src, $root)
        $bundleFile = Split-Path -Leaf $src
    }
    if (-not (Test-Path (Join-Path $root 'manifest.json'))) {
        $sub = Get-ChildItem -LiteralPath $root -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'manifest.json') } | Select-Object -First 1
        if (-not $sub) { throw '묶음에 manifest.json이 없습니다.' }
        $root = $sub.FullName
    }
    $manifestSha = Get-Sha (Join-Path $root 'manifest.json')
    $m = Read-Text (Join-Path $root 'manifest.json') | ConvertFrom-Json
    $newVer = $m.unified.version

    # 2. 묶음 무결성 확인
    $checked = 0
    foreach ($f in $m.files) {
        $p = Join-Under $root ('files/' + $f.path)
        if (-not (Test-Path -LiteralPath $p) -or (Get-Sha $p) -ne $f.sha256) { throw "묶음 파일 해시 불일치: $($f.path)" }
        $checked++
    }
    foreach ($x in @($m.blocks) + @($m.migrations)) {
        $p = Join-Under $root $x.source
        if (-not (Test-Path -LiteralPath $p) -or (Get-Sha $p) -ne $x.sha256) { throw "묶음 파일 해시 불일치: $($x.source)" }
        $checked++
    }

    # 3. 현재 적용 상태
    $statePath = Join-Under $Repo 'Docs/AI/policy-sync-state.json'
    $state = $null
    if (Test-Path -LiteralPath $statePath) { $state = Read-Text $statePath | ConvertFrom-Json }
    $pvPath = Join-Under $Repo 'Docs/AI/POLICY_VERSION.md'
    $curVer = $null
    if ($state) { $curVer = $state.unified }
    elseif (Test-Path -LiteralPath $pvPath) {
        if ((Read-Text $pvPath) -match '통합 버전:\s*(v\d+\.\d+\.\d+)') { $curVer = $matches[1] }
    }
    if ($curVer -and (ConvertTo-Ver $curVer) -gt (ConvertTo-Ver $newVer) -and -not $Force) {
        throw "현재 적용 버전($curVer)이 묶음($newVer)보다 높습니다. 되돌리려면 -Force를 쓰세요."
    }

    # 4. 파일 계획
    $plan = @()
    foreach ($f in $m.files) {
        $dst = Join-Under $Repo $f.path
        $op = $null
        if ($f.skill) {
            $sk = Join-Under $Repo ($f.skill + '/SKILL.md')
            if ((Test-Path -LiteralPath $sk) -and -not ((Read-Text $sk).Contains($SkillMark))) { $op = 'protected' }
        }
        if (-not $op) {
            if (-not (Test-Path -LiteralPath $dst)) { $op = 'create' }
            else {
                $h = Get-Sha $dst
                if ($h -eq $f.sha256) { $op = 'same' }
                else {
                    $prev = $null
                    if ($state -and $state.files) {
                        $pp = $state.files.PSObject.Properties[$f.path]
                        if ($pp) { $prev = $pp.Value }
                    }
                    if ($prev -and $h -ne $prev -and -not $Force) { $op = 'conflict' } else { $op = 'update' }
                }
            }
        }
        $plan += [pscustomobject]@{ Path = $f.path; Op = $op; Sha = $f.sha256 }
    }
    $removed = @()
    if ($state -and $state.files) {
        $inBundle = @{}
        foreach ($f in $m.files) { $inBundle[$f.path] = $true }
        foreach ($pp in $state.files.PSObject.Properties) { if (-not $inBundle.ContainsKey($pp.Name)) { $removed += $pp.Name } }
    }

    # 5. 표식 구간 계획
    $rx = '(?s)' + [regex]::Escape($MarkBegin) + '(.*?)' + [regex]::Escape($MarkEnd)
    $blockPlan = @()
    foreach ($b in $m.blocks) {
        $p = Join-Under $Repo $b.target
        $text = Read-Text (Join-Under $root $b.source)
        if (-not (Test-Path -LiteralPath $p)) { $op = 'new' }
        else {
            $mm = [regex]::Match((Read-Text $p), $rx)
            if (-not $mm.Success) { $op = 'nomarker' }
            elseif ((Format-Norm $mm.Groups[1].Value) -eq (Format-Norm $text)) { $op = 'same' }
            else { $op = 'update' }
        }
        $blockPlan += [pscustomobject]@{ Target = $b.target; Op = $op; Text = $text }
    }

    # 6. 없을 때만 만드는 파일
    $createPlan = @()
    foreach ($c in $m.createIfMissing) {
        $needFile = -not (Test-Path -LiteralPath (Join-Under $Repo $c.path))
        $needIgnore = $false
        if ($c.gitignore) {
            $gi = Join-Under $Repo '.gitignore'
            $giText = ''
            if (Test-Path -LiteralPath $gi) { $giText = Read-Text $gi }
            $needIgnore = -not (($giText -split "`r?`n") -contains $c.gitignore)
        }
        $createPlan += [pscustomobject]@{ Item = $c; File = $needFile; Ignore = $needIgnore }
    }

    # 7. 이행 메모(수작업 항목)
    $todo = @()
    foreach ($mg in $m.migrations) {
        $v = ConvertTo-Ver $mg.version
        if ($curVer -and $v -gt (ConvertTo-Ver $curVer) -and $v -le (ConvertTo-Ver $newVer)) {
            $mt = (Read-Text (Join-Under $root $mg.source)).Trim()
            $todo += [pscustomobject]@{ Version = $mg.version; Text = $mt; Manual = -not ($mt -match '^- 수작업 항목 없음') }
        }
    }

    $fileChanges = @($plan | Where-Object { $_.Op -in 'create', 'update' })
    $blockChanges = @($blockPlan | Where-Object { $_.Op -in 'update', 'new' -and $_.Target -ne 'Docs/AI/POLICY_VERSION.md' })
    $createChanges = @($createPlan | Where-Object { $_.File -or $_.Ignore })
    $skipped = @($plan | Where-Object { $_.Op -in 'conflict', 'protected' }) + @($blockPlan | Where-Object { $_.Op -eq 'nomarker' })
    $anyChange = ($fileChanges.Count + $blockChanges.Count + $createChanges.Count) -gt 0 -or ($curVer -ne $newVer)

    # 8. 보고
    $label = @{ create = '새로 만듦'; update = '갱신'; same = '변경 없음'; conflict = '로컬 수정 감지(건너뜀)'; protected = '관리 표식 없는 스킬(건너뜀)'; nomarker = '표식 없음(건너뜀)'; new = '새 파일로 만듦' }
    Write-Output "정책 배포 묶음: $bundleFile (통합 $newVer, $($m.unified.date)) — 묶음 파일 ${checked}개 해시 확인"
    $curText = '없음'
    if ($curVer) { $curText = $curVer }
    Write-Output "적용 버전: $curText → $newVer"
    foreach ($g in ($plan | Group-Object Op)) {
        Write-Output ("[파일] {0}: {1}개" -f $label[$g.Name], $g.Count)
        if ($g.Name -ne 'same') { foreach ($x in $g.Group) { Write-Output "  - $($x.Path)" } }
    }
    foreach ($x in $blockPlan) { Write-Output ("[표식 구간] {0}: {1}" -f $x.Target, $label[$x.Op]) }
    foreach ($x in $createPlan) {
        if ($x.File) { Write-Output "[사용자 설정] 새로 만듦: $($x.Item.path)" }
        if ($x.Ignore) { Write-Output "[.gitignore] 줄 추가: $($x.Item.gitignore)" }
    }
    foreach ($x in $removed) { Write-Output "[묶음에서 빠진 파일] $x — 지우지 않음, 사용자 확인 필요" }
    if ($todo.Count -eq 0) { Write-Output '[수작업 항목] 없음' }
    foreach ($t in $todo) { Write-Output "[수작업 항목] $($t.Version)"; Write-Output $t.Text }

    if ($skipped.Count -gt 0) { $script:exitCode = 3 }
    if ($DryRun) {
        Write-Output '결과: 미리 보기(-DryRun)라 파일을 바꾸지 않았습니다.'
        return
    }
    if (-not $anyChange) {
        if (-not $state) {
            Save-State $plan $state $newVer $bundleFile $manifestSha ((Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz')) $statePath
            Write-Output '결과: 이미 최신입니다. 바꾼 정책 파일은 없고, 다음 동기화의 로컬 수정 감지를 위해 Docs/AI/policy-sync-state.json만 만들었습니다.'
        } else {
            if ($skipped.Count -gt 0) { Write-Output '결과: 바꾼 파일은 없지만 건너뛴 항목이 있습니다(위 목록). 사용자 확인이 필요합니다. 묶음 내용으로 되돌리려면 -Force를 쓰세요.' } else { Write-Output '결과: 이미 최신입니다. 바꾼 파일 없음.' }
        }
        return
    }

    # 9. 잠금(수행 정책 13절)
    $lockDir = Split-Path -Parent $lockPath
    if (-not (Test-Path -LiteralPath $lockDir)) { New-Item -ItemType Directory -Force -Path $lockDir | Out-Null }
    try { $fs = [IO.File]::Open($lockPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None) }
    catch { throw "잠금 파일이 이미 있습니다($lockPath). 다른 세션의 기록 갱신이 끝난 뒤 다시 실행하세요." }
    $script:lockOwned = $true
    $owner = $By
    if (-not $owner) { $owner = 'policy-sync.ps1' }
    $lockText = "소유: $owner (policy-sync.ps1)`n시각: $((Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz'))`n대상: 정책 사본·관리 스킬·진입 파일·POLICY_VERSION.md (통합 $newVer 동기화)`n"
    $bytes = $Utf8.GetBytes($lockText)
    $fs.Write($bytes, 0, $bytes.Length)
    $fs.Close()

    # 10. 적용
    foreach ($x in $fileChanges) {
        $dst = Join-Under $Repo $x.Path
        $d = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
        Copy-Item -LiteralPath (Join-Under $root ('files/' + $x.Path)) -Destination $dst -Force
    }
    foreach ($x in $createPlan) {
        if ($x.File) {
            $dst = Join-Under $Repo $x.Item.path
            $d = Split-Path -Parent $dst
            if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
            Copy-Item -LiteralPath (Join-Under $root ('files/' + $x.Item.from)) -Destination $dst
        }
        if ($x.Ignore) {
            $gi = Join-Under $Repo '.gitignore'
            $giText = ''
            if (Test-Path -LiteralPath $gi) { $giText = Read-Text $gi }
            $nl = "`n"
            if ($giText.Contains("`r`n")) { $nl = "`r`n" }
            if ($giText -and -not $giText.EndsWith("`n")) { $giText += $nl }
            $add = ''
            if ($x.Item.gitignoreComment) { $add = $x.Item.gitignoreComment + $nl; if ($giText) { $add = $nl + $add } }
            Write-Text $gi ($giText + $add + $x.Item.gitignore + $nl)
        }
    }
    $now = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz')
    if ($now.EndsWith('+09:00')) { $nowText = "$now (Asia/Seoul)" } else { $nowText = $now }
    $projName = Split-Path -Leaf $Repo
    foreach ($x in $blockPlan) {
        if ($x.Op -eq 'new') {
            $p = Join-Under $Repo $x.Target
            $d = Split-Path -Parent $p
            if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
            $title = "# $(Split-Path -Leaf $x.Target) — $projName"
            if ($x.Target -eq 'Docs/AI/POLICY_VERSION.md') { $title = '# POLICY_VERSION — 정책 적용 기록' }
            Write-Text $p ($title + "`n`n" + $MarkBegin + "`n" + $MarkEnd + "`n")
            $x.Op = 'update'
        }
        if ($x.Op -ne 'update' -and -not ($x.Op -eq 'same' -and $x.Target -eq 'Docs/AI/POLICY_VERSION.md')) { continue }
        $p = Join-Under $Repo $x.Target
        $t = Read-Text $p
        $nl = "`n"
        if ($t.Contains("`r`n")) { $nl = "`r`n" }
        $fromText = '없음'
        if ($curVer) { $fromText = $curVer }
        $body = ($x.Text -replace "`r`n", "`n").Trim().Replace('{{LAST_SYNC}}', $nowText).Replace('{{FROM}}', $fromText).Replace('{{TO}}', $newVer) -replace "`n", $nl
        $mm = [regex]::Match($t, $rx)
        $g = $mm.Groups[1]
        Write-Text $p ($t.Substring(0, $g.Index) + $nl + $body + $nl + $t.Substring($g.Index + $g.Length))
    }

    # 11. POLICY_VERSION 14.6 적용 기록 초안
    if (Test-Path -LiteralPath $pvPath) {
        $t = Read-Text $pvPath
        $nl = "`n"
        if ($t.Contains("`r`n")) { $nl = "`r`n" }
        $fromText = '없음'
        if ($curVer) { $fromText = $curVer }
        $status = '적용 완료'
        if (@($todo | Where-Object { $_.Manual }).Count -gt 0 -or $skipped.Count -gt 0) { $status = '부분 적용 — 아래 수작업·건너뜀 항목 처리 전' }
        $r = @()
        $r += '## 적용 기록 (정책 14.6)'
        $r += ''
        $r += '```txt'
        $r += "공통 기준 버전: 통합 $newVer ($($m.unified.date)) — $($m.composition)"
        $r += "실제 적용일·시간대 / 담당: $nowText / $owner (policy-sync.ps1)"
        $r += "출처: 배포 묶음 $bundleFile (manifest SHA-256 $manifestSha)"
        $r += "적용 상태: $status"
        $r += '반영 범위:'
        foreach ($g in ($plan | Group-Object Op)) {
            if ($g.Name -eq 'same') { $r += "- 변경 없음: $($g.Count)개" }
            elseif ($g.Name -in 'create', 'update') { $r += ("- {0}: {1}" -f $label[$g.Name], (($g.Group | ForEach-Object { $_.Path }) -join ', ')) }
        }
        $bu = @($blockPlan | Where-Object { $_.Op -eq 'update' } | ForEach-Object { $_.Target })
        if ($bu.Count -gt 0) { $r += "- 표식 구간 교체: $($bu -join ', ')" }
        foreach ($x in $createPlan) {
            if ($x.File) { $r += "- 사용자 설정 새로 만듦: $($x.Item.path)" }
            if ($x.Ignore) { $r += "- .gitignore 줄 추가: $($x.Item.gitignore)" }
        }
        $r += "관리 스킬: $($m.skillsLine)"
        $r += "검증: 묶음 파일 ${checked}개 manifest 해시 일치, 복사한 파일 해시 재확인"
        $r += '프로젝트 고유 규칙·예외: 표식 구간 밖 내용과 PROJECT_GUIDE.md는 스크립트가 바꾸지 않음'
        $r += '미반영·충돌·확인 필요 사항:'
        $none = $true
        foreach ($x in $skipped) {
            $none = $false
            if ($x.PSObject.Properties['Path']) { $r += "- $($label[$x.Op]): $($x.Path)" } else { $r += "- $($label[$x.Op]): $($x.Target)" }
        }
        foreach ($x in $removed) { $none = $false; $r += "- 묶음에서 빠진 파일(지우지 않음): $x" }
        foreach ($tt in $todo) {
            $none = $false
            if ($tt.Manual) { $r += "- 수작업 항목 $($tt.Version) — AI 세션이 처리한 뒤 이 줄을 결과로 고친다:" } else { $r += "- 이행 메모 $($tt.Version)(참고, 수작업 없음):" }
            foreach ($ln in ($tt.Text -split "`r?`n")) { $r += "  $ln" }
        }
        if ($none) { $r += '- 없음' }
        $r += "이전 적용 버전·이력: 통합 $fromText 및 이하 기록 보존"
        $r += '```'
        $r += ''
        $record = ($r -join $nl) + $nl
        $head = '## 적용 기록 (정책 14.6)'
        $i = $t.IndexOf($head)
        if ($i -ge 0) {
            $t = $t.Substring(0, $i) + $record + "## 이전 적용 기록 — 통합 $fromText" + $t.Substring($i + $head.Length)
        } else {
            if (-not $t.EndsWith("`n")) { $t += $nl }
            $t += $nl + $record
        }
        Write-Text $pvPath $t
    }

    # 12. 확인과 상태 기록
    foreach ($x in $fileChanges) {
        if ((Get-Sha (Join-Under $Repo $x.Path)) -ne $x.Sha) { throw "복사 후 해시 불일치: $($x.Path)" }
    }
    Save-State $plan $state $newVer $bundleFile $manifestSha $now $statePath
    Write-Output "결과: 적용했습니다. 파일 $($fileChanges.Count)개, 표식 구간 $(@($blockPlan | Where-Object { $_.Op -eq 'update' }).Count)곳. POLICY_VERSION.md에 적용 기록 초안을 넣었습니다."
}

try {
    Invoke-PolicySync
}
catch {
    Write-Output "오류: $($_.Exception.Message)"
    $script:exitCode = 1
}
finally {
    if ($script:lockOwned -and (Test-Path -LiteralPath $lockPath)) { Remove-Item -LiteralPath $lockPath -Force }
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
exit $script:exitCode
