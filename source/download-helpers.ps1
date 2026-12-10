# 猛人下载器：download.ps1 与测试共用的小功能。本文件只定义函数，不执行任何下载。

# Same rules as removeAbandonedJobs in source/site-download.mjs: only our own
# .mengren-XXXXXX folders whose owner process has exited (or, without an owner
# record, a day old) and that contain only files.
function Remove-MengrenAbandonedJobs([string]$Folder) {
    $removed = 0
    foreach ($dir in @(Get-ChildItem -LiteralPath $Folder -Directory -Force -ErrorAction SilentlyContinue)) {
        if ($dir.Name -cnotmatch '^\.mengren-[A-Za-z0-9]{6}$') { continue }
        try {
            $owner = 0
            try { $owner = [int](Get-Content -LiteralPath (Join-Path $dir.FullName '.owner') -Raw | ConvertFrom-Json).pid } catch { }
            if ($owner -gt 0) { if (Get-Process -Id $owner -ErrorAction SilentlyContinue) { continue } }
            elseif (((Get-Date) - $dir.LastWriteTime).TotalHours -lt 24) { continue }
            if (@(Get-ChildItem -LiteralPath $dir.FullName -Directory -Force).Count) { continue }
            Remove-Item -LiteralPath $dir.FullName -Recurse -Force -ErrorAction Stop
            $removed++
        } catch { }
    }
    return $removed
}

# Publishes a finished file without replacing an existing one: name.mp4, name (2).mp4 ...
function Save-MengrenUnique([string]$Source, [string]$Folder) {
    $name = [IO.Path]::GetFileName($Source)
    $stem = [IO.Path]::GetFileNameWithoutExtension($name); $ext = [IO.Path]::GetExtension($name)
    for ($index = 1; $index -le 10000; $index++) {
        $target = Join-Path $Folder $(if ($index -eq 1) { $name } else { "$stem ($index)$ext" })
        if (Test-Path -LiteralPath $target) { continue }
        try { [IO.File]::Move($Source, $target); return $target }
        catch [IO.IOException] { if (!(Test-Path -LiteralPath $target)) { throw } }
    }
    throw '同名视频过多，请换一个保存文件夹。'
}

# A post can carry several videos (X does this); yt-dlp then leaves one file per
# video. Publish all of them in name order and return the saved paths.
function Publish-MengrenDownloads([string]$Job, [string]$Folder) {
    $results = @(Get-ChildItem -LiteralPath $Job -File -Force | Where-Object { $_.Extension -match '^\.(mp4|mkv|webm|mov|m4v|flv)$' } | Sort-Object Name)
    if ($results.Count -lt 1) { throw '下载结果不完整，没有保存。请重试。' }
    return @(foreach ($item in $results) { Save-MengrenUnique $item.FullName $Folder })
}

function Test-MengrenXHost([string]$SiteHost) {
    return $SiteHost -match '(^|\.)(x\.com|twitter\.com)$'
}

# Edge processes that use the downloader's own profile (never the everyday Edge).
function Get-MengrenEdgeProcesses([string]$ProfileDir) {
    return @(Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -and $_.CommandLine.IndexOf($ProfileDir, [StringComparison]::OrdinalIgnoreCase) -ge 0 })
}

# Google refuses to sign in inside a browser controlled by software, so open the
# dedicated Edge normally (no remote debugging) for the user to sign in to X, then
# wait until that window is closed. The login stays in the dedicated profile.
function Invoke-MengrenXLogin([string]$ToolRoot) {
    $profileDir = Join-Path $env:LOCALAPPDATA 'MengrenDownloader\BrowserProfile'
    $edge = @(${env:ProgramFiles(x86)}, $env:ProgramFiles, $env:LOCALAPPDATA) | Where-Object { $_ } |
        ForEach-Object { Join-Path $_ 'Microsoft\Edge\Application\msedge.exe' } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (!$edge) { throw '未找到 Microsoft Edge，请先安装 Edge。' }
    if ((Get-MengrenEdgeProcesses $profileDir).Count) {
        Write-Host '正在关闭被下载器控制的专用 Edge（里面保存的登录不会丢）……'
        & (Join-Path $ToolRoot 'node.exe') (Join-Path $ToolRoot 'source\browser.mjs') --close | Out-Null
        for ($i = 0; $i -lt 30 -and (Get-MengrenEdgeProcesses $profileDir).Count; $i++) { Start-Sleep -Milliseconds 500 }
        if ((Get-MengrenEdgeProcesses $profileDir).Count) { throw '下载专用 Edge 还开着。请手动关掉那个 Edge 窗口，再输入 登录X。' }
    }
    New-Item -ItemType Directory -Force -Path $profileDir | Out-Null
    Start-Process -FilePath $edge -ArgumentList @("--user-data-dir=`"$profileDir`"", '--no-first-run', '--no-default-browser-check', '--new-window', 'https://x.com/i/flow/login')
    Write-Host ''
    Write-Host '已用普通方式打开下载专用 Edge 的 X 登录页（这时它不受软件控制，可以用 Google 登录）。' -ForegroundColor Green
    Write-Host '1. 在这个窗口里登录你的 X 账号，看到 X 首页就说明登录好了。'
    Write-Host '2. 登录好后关掉这个 Edge 窗口。下载器会自动发现，然后你就可以粘贴需要登录的帖子链接了。'
    Write-Host '软件不读取、不导出你的登录信息；登录只保存在这台电脑的下载专用 Edge 里。按 Ctrl+C 可以不等了直接返回。'
    Start-Sleep -Seconds 3
    while ((Get-MengrenEdgeProcesses $profileDir).Count) { Start-Sleep -Seconds 2 }
    Write-Host '登录窗口已关闭。现在可以粘贴需要登录的 X 帖子链接下载了。' -ForegroundColor Green
}

# YouTube asks anonymous downloads to prove they are not a bot. The downloader's own
# dedicated Edge keeps the YouTube sign-in the user made there, so copy its encrypted
# cookie database into a temporary profile and let yt-dlp read that copy. Cookie values
# stay encrypted, the original profile is never changed, and the copy is deleted as
# soon as the attempt ends. Returns @{path; closed} or $null when there is nothing to read.
function New-MengrenYouTubeProfile([string]$ToolRoot) {
    $profile = Join-Path $env:LOCALAPPDATA 'MengrenDownloader\BrowserProfile'
    $database = Join-Path (Join-Path $profile 'Default\Network') 'Cookies'
    if (!(Test-Path -LiteralPath $database -PathType Leaf)) { return $null }
    # A hard kill (power loss) can leave an earlier copy behind. It is encrypted and
    # only readable by this Windows account, but do not let such folders pile up.
    Get-ChildItem -Path $env:TEMP -Directory -Filter 'mengren-yt-*' -ErrorAction SilentlyContinue |
        Where-Object { ((Get-Date) - $_.LastWriteTime).TotalHours -ge 24 } |
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    $target = Join-Path $env:TEMP ('mengren-yt-' + [guid]::NewGuid().ToString('N').Substring(0,10))
    $copier = Join-Path $ToolRoot 'source\youtube-profile.mjs'
    $closed = $false
    $problem = ''
    try {
        for ($attempt = 0; $attempt -lt 20; $attempt++) {
            # node prints one JSON line; its schema handles the encrypted columns as-is.
            $line = & (Join-Path $ToolRoot 'node.exe') $copier --profile $profile --target $target 2>$null | Select-Object -Last 1
            $answer = $null
            try { $answer = $line | ConvertFrom-Json } catch { $answer = $null }
            if ($answer -and $answer.ok) {
                return @{ path = $answer.path; closed = $closed; rows = [int]$answer.rows }
            }
            $problem = if ($answer -and $answer.error) { [string]$answer.error } else { '读取临时登录副本失败' }
            if ($answer -and $answer.reason -eq 'locked') {
                # Only our own dedicated Edge holds the file open. Close the controlled
                # window through CDP first; a window opened normally by 登录YouTube has no
                # debug port, so stop just that profile's Edge processes in that case.
                # Logins stay in the profile either way.
                if (!$closed) {
                    & (Join-Path $ToolRoot 'node.exe') (Join-Path $ToolRoot 'source\browser.mjs') --close 2>$null | Out-Null
                    Start-Sleep -Milliseconds 700
                    foreach ($edgeProcess in @(Get-MengrenEdgeProcesses $profile)) {
                        Stop-Process -Id $edgeProcess.ProcessId -Force -ErrorAction SilentlyContinue
                    }
                    $closed = $true
                }
                Start-Sleep -Milliseconds 500
                continue
            }
            break
        }
        throw ('没有读到 YouTube 登录：' + $problem)
    } catch {
        Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction SilentlyContinue
        throw
    }
}
function Remove-MengrenYouTubeProfile([string]$Path) {
    if (!$Path) { return }
    $folder = Split-Path -Parent $Path
    if (!$folder -or (Split-Path -Leaf $folder) -notmatch '^mengren-yt-[0-9a-f]{10}$') { return }
    if ([IO.Path]::GetDirectoryName($folder).TrimEnd('\') -ne $env:TEMP.TrimEnd('\')) { return }
    Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue
}

# YouTube sign-in goes through a Google account, which Google refuses to accept in a
# browser under software control. Open the dedicated Edge normally (no remote
# debugging), let the user sign in, then wait until that window is closed; the login
# stays in the dedicated profile and is only read during a download.
function Invoke-MengrenYouTubeLogin([string]$ToolRoot) {
    $profileDir = Join-Path $env:LOCALAPPDATA 'MengrenDownloader\BrowserProfile'
    $edge = @(${env:ProgramFiles(x86)}, $env:ProgramFiles, $env:LOCALAPPDATA) | Where-Object { $_ } |
        ForEach-Object { Join-Path $_ 'Microsoft\Edge\Application\msedge.exe' } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (!$edge) { throw '未找到 Microsoft Edge，请先安装 Edge。' }
    if ((Get-MengrenEdgeProcesses $profileDir).Count) {
        Write-Host '正在关闭被下载器控制的专用 Edge（里面保存的登录不会丢）……'
        & (Join-Path $ToolRoot 'node.exe') (Join-Path $ToolRoot 'source\browser.mjs') --close | Out-Null
        for ($i = 0; $i -lt 30 -and (Get-MengrenEdgeProcesses $profileDir).Count; $i++) { Start-Sleep -Milliseconds 500 }
        if ((Get-MengrenEdgeProcesses $profileDir).Count) { throw '下载专用 Edge 还开着。请手动关掉那个 Edge 窗口，再输入 登录YouTube。' }
    }
    New-Item -ItemType Directory -Force -Path $profileDir | Out-Null
    Start-Process -FilePath $edge -ArgumentList @("--user-data-dir=`"$profileDir`"", '--no-first-run', '--no-default-browser-check', '--new-window', 'https://www.youtube.com/')
    Write-Host ''
    Write-Host '已用普通方式打开下载专用 Edge 的 YouTube 首页（这时它不受软件控制，可以正常用 Google 登录）。' -ForegroundColor Green
    Write-Host '1. 在这个窗口里登录 YouTube，右上角能看到自己的头像就说明登录好了。'
    Write-Host '2. 登录好后关掉这个 Edge 窗口。软件会自动发现，之后 YouTube 下载就用这个登录状态。'
    Write-Host '软件不导出、不上传你的登录信息，只在下载时在本机临时读取，用完立即删除。按 Ctrl+C 可以不等了直接返回。'
    Start-Sleep -Seconds 3
    while ((Get-MengrenEdgeProcesses $profileDir).Count) { Start-Sleep -Seconds 2 }
    Write-Host '登录窗口已关闭。现在可以粘贴 YouTube 链接下载了。' -ForegroundColor Green
}

# Turns known English site errors into plain Chinese advice; $null when unknown.
function Get-MengrenFailureHint([string]$SiteHost, [string]$Text) {
    if ($SiteHost -match '(^|\.)(youtube\.com|youtu\.be)$') {
        if ($Text -match '^ERROR:.*confirm you.{0,3}re not a bot|^ERROR:.*Sign in to confirm') {
            return 'YouTube 要求确认不是机器人，匿名下载被拒绝了；软件会用下载专用 Edge 里已登录的 YouTube 状态再试一次。'
        }
        if ($Text -match 'Only images are available|Requested format is not available|SABR') {
            return 'YouTube 这次没有提供可下载的画面（网站改用了新的播放方式）。请把软件更新到最新版本后重试。'
        }
    }
    if (Test-MengrenXHost $SiteHost) {
        if ($Text -match 'NSFW|protected tweet|[Rr]equires authentication|not authorized|log ?in|logged') {
            return @('这条 X 帖子需要登录才能看（敏感内容、年龄限制或私密账号）。')
        }
        # X answers "no video" both for posts without video and for posts it hides
        # from logged-out visitors, so do not claim the post has no video.
        if ($Text -match '[Nn]o video could be found|[Nn]o video formats') {
            return @('不登录时读不到这条 X 帖子的视频：可能是只给登录用户看，也可能帖子里确实没有视频。')
        }
        if ($Text -match '429|[Rr]ate.?limit|[Tt]oo [Mm]any [Rr]equests') {
            return @('X 暂时限制了访问次数。请过一会儿再试，或在代理软件里换一个节点。')
        }
        if ($Text -match 'does not exist|deleted|unavailable|[Ss]uspended|not found|404') {
            return @('这条 X 帖子已删除、账号被封禁，或者当前网络看不到它。请先在浏览器里确认还能打开。')
        }
    }
    return $null
}
