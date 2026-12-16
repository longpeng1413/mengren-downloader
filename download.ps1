param(
    [string]$Url,
    [ValidateSet('best','1080','720','480')][string]$Quality,
    [string]$OutputDirectory,
    [switch]$Check,
    [switch]$Probe,
    [switch]$Session
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
[Console]::InputEncoding = [System.Text.UTF8Encoding]::new($false)
$env:PYTHONIOENCODING = 'utf-8'
function Read-MengrenInput([string]$Prompt) {
    [Console]::Write($Prompt + ': ')
    [Console]::Out.Flush()
    return [Console]::ReadLine()
}
$toolRoot = $PSScriptRoot
try {
    . (Join-Path $toolRoot 'source\download-helpers.ps1')
    if ($Session -and !$Check -and !$Probe) {
        Write-Host '猛人下载器：连续下载模式'
        $Url = Read-MengrenInput '请粘贴下一条视频、QQ 音乐或喜马拉雅链接，或输入 抓取 / 登录X / 登录YouTube；直接回车退出'
        if ([string]::IsNullOrWhiteSpace($Url)) { exit 20 }
    }
    if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
        try {
            $downloadFolderShell = New-Object -ComObject Shell.Application
            $downloadFolder = $downloadFolderShell.Namespace('shell:Downloads')
            if ($downloadFolder) { $OutputDirectory = $downloadFolder.Self.Path }
        } catch { }
        if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
            $configuredDownloads = Get-ItemPropertyValue -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -Name '{374DE290-123F-4565-9164-39C4925E467B}'
            $OutputDirectory = [Environment]::ExpandEnvironmentVariables($configuredDownloads)
        }
    }
    if ([string]::IsNullOrWhiteSpace($OutputDirectory) -or ![IO.Path]::IsPathRooted($OutputDirectory)) {
        throw '无法读取系统下载文件夹，请用 -OutputDirectory 指定完整保存路径。'
    }
    . (Join-Path $toolRoot 'bootstrap.ps1')
    Initialize-MengrenComponents $toolRoot
    foreach ($name in @('yt-dlp.exe','ffmpeg.exe','node.exe')) {
        if (!(Test-Path -LiteralPath (Join-Path $toolRoot $name) -PathType Leaf)) {
            throw "缺少 $name，请恢复完整的猛人下载器文件夹。"
        }
    }
    if (!(Test-Path -LiteralPath (Join-Path $toolRoot 'CaptureHelper.exe') -PathType Leaf)) { throw '缺少 CaptureHelper.exe，请完整解压新版软件包。' }
    if ($Check) {
        & (Join-Path $toolRoot 'CaptureHelper.exe') check $env:TEMP
        if ($LASTEXITCODE -ne 0) { throw '抓取辅助模块启动失败，需要 .NET Framework 4.8。' }
        & (Join-Path $toolRoot 'yt-dlp.exe') --version
        if ($LASTEXITCODE -ne 0) { throw '下载程序启动失败' }
        $version = & (Join-Path $toolRoot 'ffmpeg.exe') -version
        if ($LASTEXITCODE -ne 0) { throw '音画合并程序启动失败' }
        Write-Host $version[0]
        & (Join-Path $toolRoot 'node.exe') --version
        if ($LASTEXITCODE -ne 0) { throw 'YouTube 解析组件启动失败' }
        Write-Host "猛人下载器检查通过。默认保存位置：$OutputDirectory"
        exit 0
    }
    if (!$Url) {
        Write-Host '猛人下载器 v1.2.3（命令行版）'
        Write-Host "默认保存位置：$OutputDirectory"
        $Url = Read-MengrenInput '请粘贴视频、QQ 音乐或喜马拉雅链接'
    }
    if ($Url -and $Url.Trim() -match '^登录\s*[Xx]$') {
        Invoke-MengrenXLogin $toolRoot
        exit 0
    }
    if ($Url -and $Url.Trim() -match '^登录\s*(YouTube|油管|Youtube|youtube)$') {
        Invoke-MengrenYouTubeLogin $toolRoot
        exit 0
    }
    if ($Url -and $Url.Trim() -eq '抓取') {
        & (Join-Path $toolRoot 'node.exe') (Join-Path $toolRoot 'source\capture.mjs') --output $OutputDirectory
        exit $LASTEXITCODE
    }
    $Url = $Url.Trim()
    $inputAddress = $null
    if (![Uri]::TryCreate($Url,[UriKind]::Absolute,[ref]$inputAddress) -or $inputAddress.Scheme -notin @('http','https')) {
        foreach ($match in [regex]::Matches($Url,'https?://[^\s<>"“”]+')) {
            $candidate = $match.Value.TrimEnd([char[]]'。，、；;！!)]}）】')
            $candidateUri = $null
            if ([Uri]::TryCreate($candidate,[UriKind]::Absolute,[ref]$candidateUri) -and $candidateUri.DnsSafeHost -match '(^|\.)(douyin\.com|iesdouyin\.com|bilibili\.com|b23\.tv|youtube\.com|youtu\.be|x\.com|twitter\.com|ximalaya\.com|xima\.tv|weixin\.qq\.com|y\.qq\.com|xet\.tech|xetslk\.com|xetlk\.com|justkami\.com)$') {
                $Url = $candidate
                break
            }
        }
    }
    $parsed = $null
    if (![Uri]::TryCreate($Url,[UriKind]::Absolute,[ref]$parsed) -or $parsed.Scheme -notin @('https','http') -or !$parsed.Host) {
        throw '请输入完整的 http 或 https 视频网页链接。'
    }
    $siteHost = $parsed.DnsSafeHost.ToLowerInvariant()
    if ($siteHost -match '(^|\.)justkami\.com$' -and $parsed.AbsolutePath -notmatch '\.(mp4|m4a|mp3|aac|m3u8|ts|flv|webm|mkv|mov)$') {
        Write-Host '这是咖米课程的分享链接，需要用“抓取”下载。'
        Write-Host '请回到下载器输入“抓取”（窗口版打开“抓取”页，勾选“我已了解”并点“开启抓取”），然后去微信里播放这个视频，视频出现在列表后勾选下载。'
        exit 1
    }
    if (($siteHost -in @('www.bilibili.com','bilibili.com') -and $parsed.AbsolutePath -match '^/cheese/play/ep[0-9]+/?$') -or ($siteHost -eq 'mall.bilibili.com' -and $parsed.AbsolutePath -eq '/lesson/play')) {
        $courseQuality = if ($Quality) { $Quality } else { '1080' }
        $courseArgs = @((Join-Path $toolRoot 'source\bili-courses.mjs'),'--url',$Url,'--output',$OutputDirectory,'--quality',$courseQuality)
        if ($Probe) { $courseArgs += '--probe' }
        & (Join-Path $toolRoot 'node.exe') @courseArgs
        exit $LASTEXITCODE
    }
    if ($siteHost -match '(^|\.)ximalaya\.com$' -or $siteHost -eq 'xima.tv') {
        Write-Host '喜马拉雅：在下载专用 Edge 里读取专辑目录（需要登录喜马拉雅），保留原始 m4a 格式。'
        Write-Host '只下载你的账号能完整收听的单集；不下载试听片段，不处理加密文件，不读取你的登录信息。'
        $xmlyArgs = @((Join-Path $toolRoot 'source\ximalaya.mjs'),'--url',$Url,'--output',$OutputDirectory)
        if ($Probe) { $xmlyArgs += '--probe' }
        & (Join-Path $toolRoot 'node.exe') @xmlyArgs
        exit $LASTEXITCODE
    }
    if ($siteHost -eq 'y.qq.com' -or $siteHost.EndsWith('.y.qq.com')) {
        $musicQuality = 'standard'
        if ($Quality) { if ($Quality -eq 'best') { $musicQuality = 'best' } }
        elseif (!$Probe) {
            Write-Host ''
            Write-Host '1. 用会员账号读取（默认）：打开下载专用 Edge，用登录的 QQ 音乐账号读取，可选音质最多'
            Write-Host '2. 不登录快速读取：不打开浏览器，免费歌曲最高 128k；读取不到时自动改用专用 Edge'
            Write-Host '读取后会列出这首歌所有可下载的音质和大小，由你选择。'
            $musicQuality = $null
            while (!$musicQuality) {
                $choice = Read-MengrenInput '请选择 1 或 2，直接回车选 1'
                if ($null -eq $choice) { throw '没有读取到音质选择。' }
                $musicQuality = switch ($choice.Trim()) { '' { 'best' }; '1' { 'best' }; '2' { 'standard' }; default { $null } }
                if (!$musicQuality) { Write-Host '请输入 1 或 2；直接回车选 1。' -ForegroundColor Yellow }
            }
        }
        Write-Host '只下载账号有权完整播放的歌曲；不下载试听片段，不处理加密文件。'
        $musicArgs = @((Join-Path $toolRoot 'source\qqmusic.mjs'),'--url',$Url,'--output',$OutputDirectory,'--quality',$musicQuality)
        if ($Probe) { $musicArgs += '--probe' }
        & (Join-Path $toolRoot 'node.exe') @musicArgs
        exit $LASTEXITCODE
    }
    $browserSite = $siteHost -in @('weixin.qq.com','channels.weixin.qq.com','douyin.com','www.douyin.com','v.douyin.com','www.iesdouyin.com') -or $siteHost -match '(^|\.)(xet\.tech|xetslk\.com|xetlk\.com|xiaoeknow\.com|xiaoe-tech\.com|xet\.citv\.cn|xet\.pomoho\.com)$'
    if ($browserSite) {
        Write-Host '将打开下载专用 Edge。首次使用请在原网站正常登录，之后会复用登录直到过期。'
        if ($siteHost -in @('weixin.qq.com','channels.weixin.qq.com')) {
            Write-Host '视频号分享链接将发给腾讯元宝解析；只发送这条链接，不发送聊天消息或转交登录信息。'
        }
        Write-Host '小鹅通、视频号和抖音当前下载网站提供的原始画质，不保证可以指定分辨率。'
        $siteArgs = @((Join-Path $toolRoot 'source\site-download.mjs'),'--url',$Url,'--output',$OutputDirectory)
        if ($Probe) { $siteArgs += '--probe' }
        & (Join-Path $toolRoot 'node.exe') @siteArgs
        exit $LASTEXITCODE
    }
    if (!$Quality) {
        if ($Probe) { $Quality = 'best' }
        else {
            Write-Host ''
            Write-Host '1. 最高画质（默认，不限制清晰度）'
            Write-Host '2. 1080P 及以下'
            Write-Host '3. 720P 及以下'
            Write-Host '4. 480P 及以下'
            # Ask again on a typo instead of failing the task and losing the pasted link.
            # $Quality carries ValidateSet, so collect the answer separately first.
            $picked = $null
            while (!$picked) {
                $choice = Read-MengrenInput '请选择 1-4，直接回车选最高画质'
                if ($null -eq $choice) { throw '没有读取到画质选择。' }
                $picked = switch ($choice.Trim()) {
                    '' { 'best' }; '1' { 'best' }; '2' { '1080' }; '3' { '720' }; '4' { '480' }
                    default { $null }
                }
                if (!$picked) { Write-Host '请输入 1、2、3 或 4；直接回车选最高画质。' -ForegroundColor Yellow }
            }
            $Quality = $picked
        }
    }
    $format = 'bv*+ba/b'
    if ($Quality -ne 'best') { $format = "bv*[height<=$Quality]+ba/b[height<=$Quality]" }
    # X offers the same resolutions as plain MP4 with sound and as split HLS tracks.
    # Prefer the plain MP4: no merge, and the result stays .mp4 for older players.
    if (Test-MengrenXHost $siteHost) {
        $format = 'b/bv*+ba'
        if ($Quality -ne 'best') { $format = "b[height<=$Quality]/bv*[height<=$Quality]+ba" }
    }
    $isYouTube = $siteHost -match '(^|\.)(youtube\.com|youtu\.be)$'
    # YouTube only offers h.264 up to 1080p; above that it is AV1/VP9, which ends up
    # as an MKV that older players cannot open. Sorting (not filtering) prefers
    # h.264 + m4a at the same resolution and still allows higher ones when chosen.
    $formatSort = 'res'
    if ($isYouTube) { $formatSort = 'res,vcodec:avc1,acodec:mp4a' }
    $downloadArgs = @(
        '--ignore-config', '--no-plugin-dirs', '--no-playlist', '--encoding', 'utf-8',
        '--match-filter', '!is_live', '--format', $format,
        '--format-sort', $formatSort, '--ffmpeg-location', (Join-Path $toolRoot 'ffmpeg.exe'),
        '--js-runtimes', ('node:' + (Join-Path $toolRoot 'node.exe')),
        '--concurrent-fragments', '6', '--retries', '3', '--fragment-retries', '3',
        '--socket-timeout', '30', '--windows-filenames',
        '--merge-output-format', 'mp4/mkv'
    )
    # X titles are cut to about 50 characters and end in "..."; a single ellipsis
    # keeps the file name from reading "text...mp4".
    if (Test-MengrenXHost $siteHost) { $downloadArgs += @('--replace-in-metadata','title','\.{3}$','…') }
    $job = $null
    if ($Probe) {
        $downloadArgs += @('--simulate','--print','%(id)s | %(title)s | %(resolution)s | %(format_id)s')
    } else {
        if (![IO.Path]::IsPathRooted($OutputDirectory)) { throw '保存文件夹必须填写完整路径。' }
        New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
        if (Remove-MengrenAbandonedJobs $OutputDirectory) { Write-Host '已清理上次中断留下的临时文件。' }
        Write-Host "保存位置：$OutputDirectory"
        Write-Host '正在解析和下载，进度会显示在此窗口。按 Ctrl+C 可中止。'
        # Download into our own temporary folder first, then publish under the plain
        # title; an existing file of the same name gets (2) instead of being skipped.
        $letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789'
        $job = Join-Path $OutputDirectory ('.mengren-' + -join (1..6 | ForEach-Object { $letters[(Get-Random -Maximum $letters.Length)] }))
        New-Item -ItemType Directory -Path $job | Out-Null
        [IO.File]::WriteAllText((Join-Path $job '.owner'), ('{"pid":' + $PID + '}'))
        # Windows paths stop at 260 characters. Leave room for this folder and for
        # yt-dlp's part/fragment suffixes (".fhls-audio-128000-Audio.mp4.part-Frag3.part")
        # so long titles or deep save folders do not fail with "No such file".
        $trim = [Math]::Max(40, [Math]::Min(160, 250 - $job.Length - 55))
        $downloadArgs += @('--paths',$job,'--output','%(title)s.%(ext)s','--trim-filenames',"$trim",'--newline')
    }
    $sessionProfile = $null
    $sessionClosed = $false
    $sessionMissing = $false
    $sessionError = ''
    $youtubeHint = $null
    try {
        # YouTube in 2026 often refuses anonymous downloads ("confirm you're not a
        # bot") and only serves formats to a signed-in page. Try anonymously first;
        # when that is refused, retry once with the sign-in already kept in the
        # downloader's own dedicated Edge.
        while ($true) {
            $attemptArgs = @($downloadArgs)
            if ($sessionProfile) { $attemptArgs += @('--cookies-from-browser', ('edge:' + $sessionProfile)) }
            $attemptArgs += @('--', $Url)
            $youtubeHint = $null
            if ($isYouTube) {
                # Read the error from this attempt while keeping progress live. In PS 5.1
                # native stderr redirected to the pipeline can become an ErrorRecord.
                $previousPreference = $ErrorActionPreference
                try {
                    $ErrorActionPreference = 'Continue'
                    & (Join-Path $toolRoot 'yt-dlp.exe') @attemptArgs 2>&1 | ForEach-Object {
                        $line = [string]$_
                        if ($_ -is [System.Management.Automation.ErrorRecord]) {
                            $hint = Get-MengrenFailureHint $siteHost $line
                            if ($hint) { $youtubeHint = $hint } else { [Console]::Error.WriteLine($line) }
                        } else {
                            Write-Output $line
                        }
                    }
                } finally { $ErrorActionPreference = $previousPreference }
            } else {
                & (Join-Path $toolRoot 'yt-dlp.exe') @attemptArgs
            }
            $downloadCode = $LASTEXITCODE
            if ($downloadCode -eq 0 -or !$isYouTube -or $sessionProfile -or !$youtubeHint) { break }
            # $Session is this script's own switch, so keep the profile in its own name.
            $youtubeSession = $null
            try { $youtubeSession = New-MengrenYouTubeProfile $toolRoot } catch { $sessionMissing = $true; $sessionError = $_.Exception.Message }
            if (!$youtubeSession) { $sessionMissing = $true; break }
            $sessionProfile = $youtubeSession.path
            $sessionClosed = $youtubeSession.closed
            if ($sessionClosed) { Write-Host '为读取 YouTube 登录状态，已关闭下载专用 Edge（里面保存的登录不会丢失，下次会自动打开）。' }
            Write-Host 'YouTube 现在常常要求先确认“不是机器人”，匿名下载被拒绝了。'
            Write-Host '正在改用下载专用 Edge 里已经登录的 YouTube 账号重新读取：只复制 YouTube 和 Google 的加密登录记录到本机临时目录，不导出、不上传，下载结束后立即删除。'
            if ($job) { Get-ChildItem -LiteralPath $job -Force | Where-Object { $_.Name -ne '.owner' } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue }
        }
        $saved = @()
        if ($downloadCode -eq 0 -and $job) { $saved = @(Publish-MengrenDownloads $job $OutputDirectory) }
    } finally {
        Remove-MengrenYouTubeProfile $sessionProfile
        if ($job -and (Test-Path -LiteralPath $job)) { Remove-Item -LiteralPath $job -Recurse -Force -ErrorAction SilentlyContinue }
    }
    if ($downloadCode -ne 0) {
        if ($isYouTube) {
            if ($youtubeHint) { Write-Host "未下载成功：$youtubeHint" -ForegroundColor Yellow }
            else { Write-Host '未下载成功：YouTube 这次没有返回可下载的画面。' -ForegroundColor Yellow }
            if ($sessionMissing) {
                if ($sessionError) { Write-Host ('没读到下载专用 Edge 里的 YouTube 登录：' + $sessionError) -ForegroundColor Yellow }
                else { Write-Host '暂时没读到下载专用 Edge 里的 YouTube 登录。' -ForegroundColor Yellow }
                Write-Host '请关闭那个 Edge 窗口，或在“登录管理”页点 YouTube 的“用 Google 登录”，登录好后关掉窗口，再重新下载。' -ForegroundColor Yellow
            } else {
                Write-Host '如果还是失败：请到“登录管理”页点 YouTube 的“用 Google 登录”，在打开的下载专用 Edge 里登录 YouTube（只需一次），再重新下载这条链接。' -ForegroundColor Yellow
            }
            exit 1
        }
        # Re-read X errors to explain them before switching to its browser path.
        $hint = $null
        if (!$Probe -and (Test-MengrenXHost $siteHost)) {
            $previousPreference = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
            try {
                $checkArgs = @('--ignore-config','--no-plugin-dirs','--no-playlist','--simulate','--no-warnings','--js-runtimes',('node:' + (Join-Path $toolRoot 'node.exe')),'--',$Url)
                $checkText = (& (Join-Path $toolRoot 'yt-dlp.exe') @checkArgs 2>&1 | ForEach-Object { "$_" }) -join "`n"
                $hint = Get-MengrenFailureHint $siteHost $checkText
            } catch { } finally { $ErrorActionPreference = $previousPreference }
        }
        if ($hint) {
            Write-Host ''
            foreach ($line in $hint) { Write-Host $line -ForegroundColor Yellow }
        }
        # X posts that need a login (or any other X failure): read the post in the
        # dedicated Edge after the user signs in on x.com, like the Bilibili fallback.
        if (Test-MengrenXHost $siteHost) {
            Write-Host '正在改用下载专用 Edge 读取。需要时请在 X 网页登录你的账号（只需第一次），软件不读取、不导出你的登录信息。'
            $xArgs = @((Join-Path $toolRoot 'source\site-download.mjs'),'--url',$Url,'--output',$OutputDirectory,'--quality',$Quality)
            if ($Probe) { $xArgs += '--probe' }
            & (Join-Path $toolRoot 'node.exe') @xArgs
            exit $LASTEXITCODE
        }
        if ($hint) { exit 1 }
        Write-Host '未下载成功。请查看上方网站提示；若无匹配画质，可改选最高画质。' -ForegroundColor Yellow
        Write-Host '此工具不自动读取浏览器登录信息。' -ForegroundColor Yellow
        if ($siteHost -in @('bilibili.com','www.bilibili.com','m.bilibili.com','b23.tv')) {
            Write-Host '正在改用 B 站原网页读取当前可播放的音画；如需登录，请在专用 Edge 完成。'
            $biliArgs = @((Join-Path $toolRoot 'source\site-download.mjs'),'--url',$Url,'--output',$OutputDirectory,'--quality',$Quality)
            if ($Probe) { $biliArgs += '--probe' }
            & (Join-Path $toolRoot 'node.exe') @biliArgs
            exit $LASTEXITCODE
        }
        exit 1
    }
    foreach ($file in $saved) { Write-Host "下载完成：$file" -ForegroundColor Green }
    if ($saved.Count -gt 1) { Write-Host "这条帖子有 $($saved.Count) 段视频，已全部保存。" -ForegroundColor Green }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
