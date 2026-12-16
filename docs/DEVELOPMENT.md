# 开发环境与跨电脑接手

本文件供人和 AI 使用。只凭本仓库就能准备开发环境，无需原电脑、原聊天或剪藏项目。AI 应先读根目录 `AGENTS.md`。

## 1. 必需条件

| 条件 | 用途与准备方式 |
| --- | --- |
| Windows 10/11，Intel/AMD x64 | 当前程序及三个下载组件的目标平台；macOS、Linux、ARM64 未支持 |
| 可写的项目文件夹 | 例如 `D:\mengren-downloader`；路径可包含中文和空格，不要求 D 盘存在 |
| Windows PowerShell 5.1 | Windows 自带；运行基线。PowerShell 7 可辅助编辑，但不能替代 5.1 验证 |
| Windows .NET Framework 4.x 编译器 | 必须存在 `%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe`；现代 .NET SDK 不替代此文件 |
| Git for Windows | 获取源码、版本控制和远端同步。建议使用官方受维护版本 |
| 网络 | 能访问 GitHub、Node.js 官方分发站点，以及实际测试的视频网站/媒体域名 |
| 存储 | 官方组件初始化下载约 194 MiB；建议项目盘预留至少 1 GiB，视频下载盘另外预留视频和临时音画文件空间 |
| GitHub CLI（可选） | 仅发布 Release、查看云端检查、创建 PR 时需要；本地构建不需要登录 GitHub |
| Microsoft Edge（小鹅通/视频号需要） | 使用已安装的 Edge，无需扩展；软件只启动自己的配置目录，不重启日常浏览器 |
| AI 工具/编辑器（任选） | 能读取整个仓库并执行 PowerShell；不绑定 Codex 或 Claude，不要求特定模型或插件 |

无需安装 Python、系统 Node.js、Visual Studio、NuGet、npm 包、剪藏插件或剪藏助手。常规构建/下载不需管理员权限；安装 Git/GitHub CLI 或修复 Windows 自带组件可能出现系统授权提示。

若 `csc.exe` 或 PowerShell 5.1 不存在，停止构建并按 [微软 .NET Framework 安装说明](https://learn.microsoft.com/en-us/dotnet/framework/install/guide-for-developers) / Windows 系统维护方式修复。不要把第三方同名 EXE 复制到系统目录。

## 2. 新电脑获取源码

先安装 Git（[Git 官方 Windows 安装页](https://git-scm.com/install/windows)）：

```powershell
winget install --id Git.Git -e --source winget
```

没有 WinGet 时从官方页选择 x64 安装版或便携版；便携版也可以通过其完整路径运行。安装后重新打开终端/AI 会话，使 PATH 生效。

推荐使用 Git 克隆，而非仅下载 GitHub 的源码 ZIP：源码 ZIP 没有 `.git`，不会自动成为同步目录。

```powershell
git clone https://github.com/longpeng1413/mengren-downloader.git 'D:\mengren-downloader'
Set-Location -LiteralPath 'D:\mengren-downloader'
git status --short
git remote -v
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/setup-dev.ps1
```

若电脑没有 D 盘，换成自己的可写路径。若目录已存在，不重复克隆覆盖；先检查内容、Git 状态和远端。公开仓库的克隆无需登录。AI 也可以先读取 GitHub 上的 `AGENTS.md`，按这里的流程安装 Git，再克隆。

双击 **准备开发环境.cmd** 是同一准备流程。准备脚本默认：检查系统/Git/编译器 → 编译入口并生成公开 ZIP → 根据清单下载缺失组件并验证哈希 → 检查程序启动和系统下载目录。不会安装 Git/CLI、登录账号、下载测试视频或推送代码。

```powershell
# 只检查本机基础条件，不下载组件，不构建，不改变 Git 配置
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/setup-dev.ps1 -CheckOnly
```

## 3. 版本固定与组件初始化

| 组件 | 锁定版本 | 来源 / 用途 |
| --- | --- | --- |
| yt-dlp.exe | 2026.12.06 | yt-dlp 官方 GitHub Release，视频解析下载（2026-12-09 由 2026.08.19 升级：旧版读不到 YouTube 新的播放方式，只剩封面图格式） |
| ffmpeg.exe | 7.1 essentials | GyanD/codexffmpeg 官方构建 Release，音画合并 |
| node.exe | 24.19.0 | nodejs.org 官方 Windows x64，YouTube JS 解析、浏览器连接、站点下载 |

实际版本、下载 URL、字节数、EXE SHA-256、FFmpeg ZIP SHA-256 和目标成员名以根目录 `dependencies.json` 为唯一依据。现有文件哈希匹配即复用；缺少或哈希不同才重新从官方下载。FFmpeg ZIP 只提取指定成员，校验后才使用。

版本已固定，Git/CLI 不要求固定到某个补丁版本。本机接手记录（2026-10-12）：Git `2.56.0.windows.2`、GitHub CLI `2.98.0`、编译器文件版本 `4.8.9232.0`；这些是验证记录，不是硬性版本限制。

升级依赖须同时更新清单、官方许可和版本说明；校验上游摘要或官方包来源，并重跑首次初始化与真实下载。不要用“下载最新”绕过哈希，也不要执行 `yt-dlp -U` 导致清单失配。当前下载脚本调用项目内 EXE，不依赖 PATH 中的同名程序。

## 4. 网络与登录配置

- 首次组件下载访问 `github.com`、GitHub 的 Release 分发/重定向域名和 `nodejs.org`。视频下载还需要访问 YouTube/媒体域名；网络失败不等于代码失败。
- `bootstrap.ps1` 使用 .NET 默认系统代理；Git 和 yt-dlp 的访问方式可能不同，应分别核对。项目不保存代理地址，不能把旧电脑的代理端口直接搬来。
- 若确认新电脑存在有效代理，可仅对本次 Git 命令使用 `git -c http.proxy=http://127.0.0.1:实际端口 ...`；不要在公共仓库硬编码端口，也不要擅自修改全局代理。
- 下载器不读取日常浏览器的 Cookie，也不支持通过聊天交接登录状态。唯一例外是 YouTube（v1.2.1）：网站拒绝匿名下载时，临时复制**本项目专用 Edge** 的加密登录数据库给 yt-dlp，用完立即删除，见“YouTube（v1.2.1）”。公开可下载视频无需账号；登录受限视频仍属于未保证范围。

向 GitHub 上传才需要登录。[GitHub CLI 官方安装说明](https://github.com/cli/cli#installation)：

```powershell
winget install --id GitHub.cli -e --source winget
# 安装后重新打开终端
 gh auth login --hostname github.com --git-protocol https --web
 gh auth setup-git
 gh auth status
```

登录在浏览器中由用户完成，新的电脑需要自己的授权；不能从仓库继承密码、Token 或旧电脑的凭证。不要把验证码/令牌发给 AI。`gh auth setup-git` 用于这台电脑的 Git 身份验证，需要在已授权的账号配置范围内执行；与项目构建无关。公开仓库写权限不随源码传播。

提交前检查 `git config user.name` / `git config user.email`。缺少时使用本人信息或 GitHub 设置中实际显示的 noreply 邮箱，以 `git config --local ...` 配置当前仓库，不替用户猜邮箱或改全局身份。

## 5. 代码结构与编码

| 文件 | 职责 |
| --- | --- |
| `source/GuiLauncher.cs` | 编译为 `猛人下载器.exe`（无控制台窗口）：隐藏启动 `node.exe source/gui-server.mjs`，等它输出 ready，出错时弹窗说明 |
| `source/Launcher.cs` | 编译为 `猛人下载器-命令行版.exe`：带图标的 C# 控制台入口，循环启动 `download.ps1 -Session`；`--check` 自检也在这里 |
| `source/gui-server.mjs` | 窗口版本机服务：127.0.0.1 + 每次随机口令，识别链接、单任务队列、设置/记录、存储清理、登录页、抓取桥接、自动更新、Edge 应用窗口与退出清理 |
| `source/gui-core.mjs` | 窗口版纯函数：链接提取与网站分类、下载输出解析、集数范围压缩、记录上限（测试直接引用） |
| `source/ui/` | 窗口版页面（index.html、style.css、app.js），只由本机服务提供 |
| `source/updater.mjs`、`source/apply-update.ps1` | 自动更新：查 GitHub Releases、经系统代理下载完整包并按 SHA256SUMS-full.txt 校验（可续传）；退出后覆盖安装 |
| `source/version.mjs` | 窗口版读取的版本号与是否预览版 |
| `download.ps1` | 链接输入、画质上限、系统下载目录、yt-dlp 参数与错误处理 |
| `bootstrap.ps1` | 固定依赖下载、哈希校验、组件准备锁 |
| `source/*.mjs` | 两个站点的地址校验、Edge 会话、原网站 API 读取和受限本机中继 |
| `source/download-helpers.ps1` | download.ps1 与测试共用：中断残留清理、同名加 (2) 发布、多段视频全部发布、X 网址识别、YouTube/X 常见报错转中文 |
| `source/qqmusic.mjs` | QQ 音乐单曲：链接解析、官方接口、专用 Edge 内读取、分段下载、试听片段拒绝、标签与 .lrc 歌词 |
| `tests/sites.test.mjs` | 链接格式、登录范围、媒体地址/清单重写回归（含 QQ 音乐） |
| `dependencies.json` | 官方下载组件锁定清单 |
| `scripts/setup-dev.ps1` | 新电脑开发环境检查、构建和组件准备 |
| `scripts/build.ps1` | 编译 C#，生成公开 ZIP 和 SHA256SUMS |
| `create-shortcut.ps1` | 当前电脑桌面入口，不需要固定用户名/路径 |
| `assets/`、`licenses/` | 用户提供的图标、第三方原始许可 |
| `.github/workflows/windows.yml` | Windows 云端环境检查、构建、组件验证、站点单测及产物上传 |

`.ps1` 必须 UTF-8 带 BOM，换行 CRLF；内联含中文的 Windows Actions 命令用 `pwsh`。`source/Launcher.cs` 保持 Framework 自带编译器可支持的语法。`.editorconfig` / `.gitattributes` 约定编码与换行；不要格式化上游 `licenses` 文本。没有 Python 项目、npm 项目或 `.csproj`；不要因此补出多余的环境。

## 6. 构建与验证

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/build.ps1 -Package
if ($LASTEXITCODE -ne 0) { throw '构建失败' }
.\猛人下载器-命令行版.exe --check
if ($LASTEXITCODE -ne 0) { throw '启动/组件校验失败' }
```

输出：根目录 `猛人下载器.exe`（窗口版入口）、`猛人下载器-命令行版.exe`、`CaptureHelper.exe`。`-Package` 为开发用小包；`-Package -FullPackage` 为 `dist/mengren-downloader-1.2.0-windows-x64-full.zip` 和 `SHA256SUMS-full.txt`，包含代码、文档、锁定组件及许可。构建可能因时间戳而得到不同 ZIP 哈希，应校验本次实际产物，不声称二进制可重复构建。

按修改范围验证，避免反复下载大型视频：

- 环境/文档/构建修改：运行准备入口、构建、`--check`，检查 ZIP 内容/CRC、编码、Git 差异。
- 下载流程/组件修改：再做一次画质解析及公开短视频的真实下载/合并；网站随时变化，应记录实际结果。
- 路径/启动修改：在含中文和空格的新解压目录运行；只复制 EXE 不算完整迁移。
- 登录受限、长视频、其他网站和另一台实体电脑：未实际测试则写清楚，不能用 CI 成功代替。

可选测试样例（网络可用时；公开视频也可能未来失效）：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File download.ps1 -Probe -Quality 720 -Url 'https://www.youtube.com/watch?v=azFsmVcFsSw'
# 下面会实际下载一个短视频；选择自己的可写临时目录
powershell.exe -NoProfile -ExecutionPolicy Bypass -File download.ps1 -Quality 480 -Url 'https://www.youtube.com/watch?v=jNQXAC9IVRw' -OutputDirectory "$env:TEMP\mengren-smoke"
# 对上一步输出的实际文件，使用完整路径检查整段音视频解码
.\ffmpeg.exe -v error -xerror -i '实际输出文件完整路径' -fps_mode passthrough -enc_time_base demux -f null -
```

依次检查每条命令退出码。`Probe` 只打印视频 ID、标题、分辨率和格式，不输出媒体签名；测试视频与临时文件不要提交。错误报告保留必要错误类型，不包含登录信息或带签名的媒体地址。

## 浏览器与站点接入（v0.3.0）

- `source/browser.mjs` 使用随包 Node 的原生 WebSocket 连接 Edge CDP。只用自己的 `%LOCALAPPDATA%\MengrenDownloader\BrowserProfile`，调试端口绑定 `127.0.0.1`、由浏览器动态分配，读取自己的 DevToolsActivePort。不会开放远端端口或复制日常 Edge 配置。
- Microsoft Edge 安装在标准路径（Program Files / Program Files (x86) / LOCALAPPDATA）；找不到时给出明确错误，不自动安装、不下载浏览器。
- 登录由用户在原网站手动完成。程序仅从精确同店铺/元宝原网站执行相关 API 请求，Cookie 由浏览器按原站规则发送；不通过 CDP Cookie/密码接口读取账户信息。
- 小鹅通从原分享短链得到同店铺回放地址，再在同店铺已登录页面读取 `get_lookback_list` / `base_info`。店铺返回未登录时打开它自己的登录页并自动等待。未授权、无回放或未结束直播不作为下载成功。
- 元宝原网站仅调用 `/api/weixin/get_parse_result` 解析所选视频号分享链接。临时播放凭证只用于 `channels.weixin.qq.com` 官方页，媒体签名只发往 `finder.video.qq.com`；不转交元宝/微信 Cookie，也不发送聊天消息。
- `source/relay.mjs` 限定站点域名/路径、公网 DNS 地址、HTTPS 和重定向次数。小鹅通的清单、子清单、音画片段及普通 AES-128 密钥统一重写为短期本机地址；不支持的媒体保护格式直接拒绝。视频号、抖音和 B 站文件采用流式读取，避免把完整视频缓存到内存。
- 子进程只看到本机中继地址，不看到上游媒体签名；内部 yt-dlp 使用空代理以避免系统代理接管回环连接。不会修改全局代理。
- 下载先进入目标目录下的自有临时目录，检查视频轨道及原有音频后封装 MP4（无声视频保留为无声，不伪造音轨），再保存最终文件；失败不发布成完整结果。重复下载使用新文件名，不覆盖已完成视频。
- 当前小鹅通/视频号下载网站提供的原始源，不承诺清晰度档位。主要目标是已结束直播回放与腾讯官方可解析分享链接，不涵盖所有课程类型或视频号。

```powershell
.\node.exe --test tests/sites.test.mjs tests/session.test.mjs tests/capture.test.mjs tests/capture-menu.test.mjs
# 只验证指定平台来源：仍会打开原网站并等待用户正常登录
powershell.exe -NoProfile -ExecutionPolicy Bypass -File download.ps1 -Probe -Url '用户选择的平台分享链接'
```

源文件均为标准 ES 模块，不需要 `npm install`。原生 WebSocket 使用随包 Node 24；别改为系统 Node 或新增隐含运行依赖。参考：[Node 原生 WebSocket](https://nodejs.org/docs/latest-v24.x/api/globals.html#class-websocket)、[Chromium 自定义配置目录调试说明](https://developer.chrome.com/blog/remote-debugging-port)。站点 API 行为可能变化，回归测试只检查边界与流程，真实登录/下载要在本机单独验证，不能把 CI 成功当作所有网站可用。

### 抖音、B 站与连续会话

- 抖音通过普通 Edge 原网页读取可见播放器的 currentSrc；遇到 MSE 播放器时仅接受所选视频匹配的资源，检查视频时长，分离音画时验证请求组与时长一致。支持短链跳转、完整链接和分享文案提取，不调用第三方解析服务或导出 Cookie。未能明确绑定到所选视频时等待或失败，不猜选其他视频。
- B 站优先使用原 yt-dlp 流程和画质上限；失败才读取专用 Edge 当前 BV/AV、选定分 P 的 INITIAL_STATE/playinfo 或同站官方 player/playurl。独立音轨在受限媒体中继中下载后合并。网页读取同样受用户正常账号权限限制；不会自动下载全集或破解 DRM。
- 正常入口是 C# 连续会话：子任务 `-Session` 的退出码 20 仅代表空输入退出；错误返回 1 后继续；Ctrl+C 由入口拦截，只中止当前 PowerShell/下载子进程（退出码 130 同义），随后提示“已中止本次任务”并回到链接输入。每个子任务独立读取画质，避免上个任务的选择泄漏到下个任务。`download.ps1 -Url` 保持一次性调用，`--check` 不等待输入。
- 输入使用 Console.ReadLine 与显式提示刷新，避免 Read-Host 在重定向输入下隐藏提示或阻塞。会话测试包含正式入口空输入退出及模拟成功/失败重试；真实网站连续下载仍需本机验证。
- 公开回归样例：B 站 `BV1vL411G7N7`，抖音 `6961737553342991651`。来自上游 yt-dlp 官方测试样例，可能随时间失效；测试内容不提交、不随软件打包。

### X（推特，v0.6.0）

- 走与 YouTube/B 站相同的 yt-dlp 直连路径（`x.com`、`twitter.com` 及其子域名；分享文案自动提取链接）。不读取 Cookie，只支持不登录可见的公开帖子。
- 格式优先 `b`（X 的 http 普通 MP4 自带音轨，不需合并），没有时才 `bv*+ba`；画质上限同样按高度。原因：HLS 分轨合并时 yt-dlp 读不到音频编码，`mp4/mkv` 会落到 mkv。
- 一条帖子多段视频时 yt-dlp 无视 `--no-playlist` 全部下载，标题自带 ` #1`/` #2`；`Publish-MengrenDownloads` 发布临时目录里全部视频文件（按名字排序、同名加 (2)）。X 标题末尾 `...` 用 `--replace-in-metadata` 换成单个省略号。
- X 失败时以 `--simulate` 再读一次报错，由 `Get-MengrenFailureHint` 将已知错误转为中文提示。YouTube 的人机验证提示直接读取本次 yt-dlp 的错误输出，使用窗口已有的“未下载成功：”格式传入历史记录。
- 文件名长度：`--trim-filenames` 按临时目录路径动态计算（250 − 路径长 − 55，40–160），给 yt-dlp 的 `.part-FragN.part` 等后缀留余量，避免深目录 + 长标题超过 Windows 260 字符而报 "No such file"。该问题同样影响以前的 YouTube/B 站路径。
- 实测提示：部分 X 视频带 ffmpeg 不认识的色彩空间标记（reserved），`ffmpeg -f null` 严格解码会报 Invalid color space；用 `h264_metadata` 位流过滤器改成 bt709 后完整解码正常，属原视频标记问题，常见播放器忽略。
- **登录读取（v0.7.0）**：yt-dlp 失败时（任何原因）download.ps1 调 `site-download.mjs`，`xAddress` 命中后走 `source/x-browser.mjs` 的 `resolveX`：新开 about:blank 标签、`Network.enable` 后再导航，只收集 `/i/api/graphql/*/TweetDetail` 与 `TweetResultByRestId` 的响应体（≤15MB，解析后丢弃），`xPostFromResponse` 只取 rest_id 等于所选帖子的 video/animated_gif 的 mp4 变体（含 TweetWithVisibilityResults 包装；TweetTombstone 视为隐藏）。登录判断只看页面：账号按钮=已登录；`/i/jf/onboarding`、`/i/flow/login`、登录按钮或 `mode=login` 链接=未登录；正文含“仅在 X 应用中可见”判为 App 专享。登录后 X 落在首页时重新打开帖子一次。成功后关闭本次标签，失败保留。不读 Cookie/存储，不自造 API 请求。
- 画质：`pickXRenditions` 只留白名单 mp4，按码率排序；有上限时按地址里的 WxH 高度筛选，GIF（tweet_video 无尺寸）任何上限都保留。多段逐段经 `downloadResolved`（标题加 #1/#2）。白名单 `allowedMedia('x')`：仅 `video.twimg.com` 下 ext_tw_video/amplify_video/tweet_video 的 .mp4。
- **代理**：`relay.mjs` 的 `guardedGet` 对 `proxiedSites`（目前只有 x）读取 Windows 系统代理（注册表 ProxyEnable/ProxyServer，退回 HTTPS_PROXY/HTTP_PROXY，仅 HTTP 代理），以 CONNECT 隧道 + TLS（照常校验证书）取媒体；本机解析若指向内网仍拒绝。注意 `https.get` 同时给 `agent:false` 和 `createConnection` 时后者被忽略而直连。其他站点仍直连。
- **`登录X`**：Google 拒绝在带远程调试的浏览器里登录（“此浏览器或应用可能不安全”）。`Invoke-MengrenXLogin`（download-helpers.ps1）先用 `node source/browser.mjs --close` 经 CDP `Browser.close` 关掉受控的专用 Edge，再以无调试参数用同一配置目录打开 `https://x.com/i/flow/login`，轮询本配置目录的 msedge 进程直到用户关闭。只是让用户在普通浏览器里登录，不伪装、不绕过检测。
- 公开样例：单段 `twitter.com/captainamerica/status/719944021058060289`；多段 `x.com/primevideouk/status/1578401165338976258`（2 段）、`x.com/UltimaShadowX/status/1577719286659006464`（4 段）；竖屏 `x.com/oshtru/status/1577855540407197696`。均来自 yt-dlp 官方测试，可能失效。

### YouTube（v1.2.1）

- 2026 年 12 月起 YouTube 对匿名请求返回 “Sign in to confirm you’re not a bot”，旧版 yt-dlp 2026.08.19 即使带 Cookie 也只拿到封面图（网站改用了 SABR 播放，格式里没有媒体地址）；2026.12.06 在登录状态下走 tv 客户端能拿到真实视频与音频格式。所以修复分两部分：升级组件 + 登录状态。
- download.ps1 对 YouTube 先照原样匿名跑一次。失败后（只一次）调 `New-MengrenYouTubeProfile`（download-helpers.ps1）：`source/youtube-profile.mjs` 用随包 Node 内置的 `node:sqlite` 以只读方式打开专用 Edge 的 Cookie 库，只挑 `*.youtube.com`、`youtu.be`、`*.google.com` 的行（实测 55 行，整库还有抖音、B 站、X、QQ、ChatGPT 等其他站点），把表结构和这些行原样写进 `%TEMP%\mengren-yt-XXXXXXXXXX`，同时复制 `Local State`（解密用的密钥）。再用 `--cookies-from-browser edge:<副本>\Default` 重跑；结束时 `Remove-MengrenYouTubeProfile` 删除副本，删除前校验目录名与父目录必须是 `%TEMP%`，超过一天的残留副本下次自动清理。
- 专用 Edge 运行时该数据库被独占（SQLite 报 `unable to open database file`）；此时先用 `node source/browser.mjs --close` 关掉这个受控窗口（登录保留在配置里，下次自动打开），最多等 10 秒重试。
- 副本里只有加密值，由 yt-dlp 在本机用 DPAPI 解密（同一 Windows 账户才解得开，换电脑或换账户拿到也没用）。软件本身不导出明文 Cookie，不写日志、不上传，也不改动原配置目录。旧的 X 登录流程同样不读 Cookie。
- 失败时仍输出中文提示，窗口失败记录给“去登录”按钮（`job.site==='YouTube'` 不再被排除）。**登录YouTube**（命令行）/ 窗口“用 Google 登录”用无调试参数打开专用 Edge 到 youtube.com 让用户正常登录（Google 拒绝受控浏览器登录），轮询进程直到窗口关闭。
- 只在失败看起来是登录/格式问题时才复用登录（`Get-MengrenFailureHint` 返回提示），死链、私享等失败保持原来的提示，不会无故关掉专用 Edge。
- 登录状态下 YouTube 只提供到 1080p 的 h.264，更高分辨率是 AV1/VP9，合并后是 mkv，老播放器打不开。所以 YouTube 的 `--format-sort` 追加 `vcodec:avc1,acodec:mp4a`：同分辨率优先 h.264 + m4a（成品是 MP4），仍允许更高分辨率，不砍画质档位。
- 本机实测（2026-12-09）：测试视频 `O_zcc6Xl12g` 匿名被拒 → 自动复用登录 → 720P 下载并合并成功（78,577,861 字节 MP4，h.264 720p60 + AAC，17:31，中段解码无报错），临时副本目录已删除。未在另一台实体电脑验证。

### 喜马拉雅（v0.8.0）

- 入口：download.ps1 对 `ximalaya.com` 子域名与 `xima.tv` 调 `source/ximalaya.mjs --url --output [--probe] [--select 范围]`；分享文案自动提取。`xmlyTarget` 识别 album/sound、`/gatekeeper/podcast-share/album/ID`、`xima.tv` 短链（只在 xima.tv 与 ximalaya.com 内跟随跳转）。
- 目录：`/revision/album/v1/getTracksList` 不登录返回 401，且必须带网页 JS 现算的 webtk（自造请求返回 407 “webtk缺失”）。不研究 webtk 算法；在专用 Edge 打开专辑页，监听网页自己发出的 getTracksList/simple 响应体（解析后丢弃），先点“正序”使第 1 页从第 1 集开始（首屏常是服务端渲染、无接口请求），再按页码点击翻页（每页 30 集）。yt-dlp 2026.08.19 的 ximalaya:album 因同一原因失效（KeyError data）。
- 登录判断：在网页内 `fetch(location.origin+"/revision/main/getCurrentUser")` 只取是否登录/是否会员；未登录提示用户登录并轮询，不刷新页面以免打断登录。打开页面必须“about:blank → Page.navigate”，`Target.createTarget` 直接带网址时 Runtime 曾跑在 origin=null 的上下文里。
- 音频：免费单集取公开 `m.ximalaya.com/tracks/ID.json` 的 play_path_64/32（不带 Cookie）；付费/会员或失败时在网页里点 `[class*=play-btn]`（注入脚本把所有 HTMLMediaElement 播放静音），从 `Network.requestWillBeSent` 取 xmcdn 音频地址（付费地址带 duration 参数），随后导航到 about:blank 停止播放。不使用 yt-dlp 的 VIP 路径（它用写死的 RC4 钥匙解密 URL 参数，属破解，且不登录时会悄悄换成试听样本）。
- 下载：复用 qqmusic.mjs 的 `fetchAudio`（新增 site/referer 参数，4 连接 × 1MiB 分段）与 `checkAudio`（完整解码，时长短于整集即拒绝）；白名单 `allowedMedia('ximalaya')` 仅 `*.xmcdn.com` 的 m4a/mp3/aac；中继对 ximalaya 使用完整浏览器 User-Agent（简短 “Mozilla/5.0” 被 xmcdn 返回 403）。ffmpeg 复制写入 title/artist/album/track 标签。保存到 `<下载>/<专辑名第一个|前>/NNN. 标题.m4a`（NNN 至少 3 位），已存在同名文件即跳过；每集一个 `.mengren-` 临时目录，开始时清理中断残留。
- 防刷：快速翻页（约 0.4 秒/页）多次后网站返回 ret 407 “高优拦截端恶意请求”，之后点击翻页也无请求。现在每页间隔 1.5 秒、每集间隔 1 秒；检测到非 200/401 的 ret 立即停止并提示过半小时再试，不自动重试、不伪装。后台标签会被 Edge 降速，打开后 `Target.activateTarget` + `Emulation.setFocusEmulationEnabled`。同站残留标签可能拖住共享渲染进程，结束时总是关闭本次标签（仅登录超时保留）；浏览器步骤超时（错误带 method）时换新标签重试一次。
- 公开样例：`xima.tv/1_CbQXmk`（专辑 5625249《生命的真相(一念行者)》，827 集全免费）。需登录。

### QQ 音乐（2026-10-14）

- `download.ps1` 对 `y.qq.com` 及其子域名询问读取方式（会员账号 best / 不登录 standard）后调用 `source/qqmusic.mjs --url --output --quality best|standard [--format F000|M800|M500|C400|C200] [--probe]`。`-Quality best` 对应会员账号，其他值对应不登录；`-Probe` 未指定时用不登录。
- 未给 `--format` 时由 Node 用 readline 列出全部可下音质（大小取 track_info.file 的 size_flac/size_320mp3 等）供用户选择，回车默认最高的 MP3（老人机兼容）。只下所选格式，失败不自动换格式。测试交互时须“看到提示再写入下一行”（见 Ctrl+C harness 思路）；一次性管道灌入多行会被 PowerShell 的 ReadLine 预读吞掉，Node 读到空输入而走默认值，这不代表真实窗口行为。
- 接口 `u.y.qq.com/cgi-bin/musicu.fcg`：`get_song_detail_yqq`（信息）、`vkey.GetVkeyServer`（地址）、`GetPlayLyricInfo`（base64 歌词）。vkey 请求的 guid 每次随机 10 位，固定值会被拒绝（code 1000）。不要从 Cookie 取 uin：普通音质完全不带 Cookie；最高音质在专用 Edge 的 `y.qq.com` 歌曲页内以 `credentials:'include'` 调用，返回值只保留 songmid/filename/purl/是否有 ekey。登录判断只看页面右上角 `.mod_top_login` 是否显示“登录”。
- 只接受 F000/M800/M500/C400/C200 + media_mid 的未加密文件；有 ekey 的跳过，不实现任何解密。媒体地址 `https://dl.stream.qqmusic.qq.com/<purl>`，经 `relay.mjs` 导出的 `guardedGet`（白名单/公网 IP/跳转限制）分段下载。
- `checkAudio` 完整解码，以最后的 `time=` 为实际时长；短于整首 `max(3 秒, 2%)` 拒绝，防止试听片段冒充整首。不使用 `-xerror`：实测有 QQ 源 FLAC 自带个别坏帧，整首仍可播放。
- 公开样例：免费 `004Ti8rT003TaZ`（来自 yt-dlp 测试）；会员歌实测需本人登录，不能用模拟代替。

### 咖米课程（v1.2.3）

- `m.justkami.com` 等 `justkami.com` 网页链接在窗口版 `classify` 中返回 `kind:'capture-hint'`，界面只显示抓取步骤和“打开抓取页”按钮，不进入 yt-dlp；命令行 `download.ps1` 同样打印提示并退出 1。`justkami.com` 下指向 `.mp4` 等媒体文件的链接仍按普通视频尝试。
- 网站网页版只有微信授权登录，普通浏览器无法代替；软件不读取或转交微信登录。咖米课程下载继续使用播放抓取（见“播放抓取模块”），不要在普通下载里加入绕过登录的接口。
- 回归：`tests/gui.test.mjs` 覆盖分享文案提取、分类、界面服务识别和禁止把提示加入下载队列。

## 窗口版（v0.9.0 起，v1.0.0 正式版）

双击 `猛人下载器.exe` → GuiLauncher 隐藏启动 `node.exe source/gui-server.mjs` 并等它输出 `ready` → 服务监听 127.0.0.1（优先固定端口 47380–47384，便于 Edge 记住通知权限），每次生成不同的口令，写 `%LOCALAPPDATA%\MengrenDownloader\Gui\instance.json`，用单独的 Edge 配置目录 `AppWindow` 以 `--app` 打开窗口。再次双击时，若已有窗口连着服务，服务输出 `ready focus`，GuiLauncher 找到标题为“猛人下载器”的 Edge 窗口，恢复并调到最前，不再新开；没有窗口连着时才新开一个。窗口最上面的标题栏由 Windows/Edge 绘制，页面无法改它的高度和字号。

- 安全：只认 Host 为 `127.0.0.1:端口` 的请求；页面首次带口令访问后换成 HttpOnly + SameSite=Strict 的 Cookie；所有 `/api` 需口令；POST 还需本页 Origin 且为 JSON（其他网页无法驱动它）；静态文件只有 ui 三个文件和图标。日志把网址替换为 `[地址]`。
- 下载：普通视频调用 `download.ps1 -Url -Quality -OutputDirectory`（保留原有 X/B 站浏览器备用路径）；QQ 音乐先 `qqmusic.mjs --list` 列音质，再 `--format` 下载；喜马拉雅先 `ximalaya.mjs --list 文件` 读目录并存入 `Gui\lists`，再 `--tracks-file 文件 --select 范围` 下载，不重复翻目录。子进程带 `MENGREN_GUI=1`：结构化结果以 `@@mengren {json}` 输出，取消是向标准输入写 `cancel`（等同 Ctrl+C）；download.ps1 取消时结束进程树，临时目录按原规则清理。一次只运行一个任务。
- 抓取：`capture.mjs` 在窗口模式下不再问“开启”（窗口里显示同样的影响说明，要求勾选后点按钮），候选列表以事件推送，改名/序号/下载/清空以 JSON 指令传入，校验规则与命令行相同；关闭时发 `cancel` 走原恢复流程，异常时 CaptureHelper 守护进程恢复。开发测试不要真的开启抓取（会改系统代理、信任证书）。
- 数据与清理：`Gui\settings.json`、`Gui\history.json`（最多 300 条）、`Gui\logs\gui.log`（2MB × 4）、`Gui\lists`（启动和退出时清空）、`Updates`（启动时删除旧版本包和无关文件，较新版本未下完的 `.part` 留着续传）、`AppWindow` 缓存（启动时清理）。每次启动和退出都清理保存目录及近期记录目录中进程已退出的 `.mengren-XXXXXX`。设置页显示占用并可一键清理；专用 Edge 开着时不清它的缓存，从不删 `BrowserProfile` 本身。
- 退出：页面断开 8 秒后服务停止队列和抓取、清理并退出；有任务时关窗口先由浏览器确认。启动 90 秒内窗口没连上也会退出。退出清理整段包在 try/catch 里，任何一步出错也要 process.exit(0)：v1.2.1 里一处改名漏改（xLogin 已改为 normalLogin）让退出抛 ReferenceError，服务留在 shuttingDown=true 状态继续运行，窗口重开后新任务永远停在“排队中”，v1.2.2 修复。改这类生命周期代码后，必须真的关一次窗口，确认服务进程退出、instance.json 被删。
- 自动更新：启动 4 秒后（之后每 6 小时）查 `api.github.com/repos/longpeng1413/mengren-downloader/releases`；预览版也接收更新的预览版，正式版只接收正式版。只接受带 `mengren-downloader-版本-windows-x64-full.zip` 和 `SHA256SUMS-full.txt` 的发布，跳转只允许 GitHub 自己的域名，经系统 HTTP 代理（失败再直连）下载，大小或 SHA-256 不符即丢弃，中断的 `.part` 下次续传。安装：服务退出后，由复制到 `Updates` 的 `apply-update.ps1` 等软件目录下的进程都结束，解压到 `staging`，检查关键文件，只新增/覆盖文件（不删除用户文件），结果写 `Updates\result.json` 供下次启动提示。git 仓库目录（有 `.git`）和不可写目录只提示不安装。所以每次发布必须上传 full ZIP 和 `SHA256SUMS-full.txt`，文件名保持这个格式。
- 测试：`tests/gui.test.mjs` 用 `MENGREN_GUI_HOME`（数据放临时目录）和 `MENGREN_GUI_NO_WINDOW=1`（不开窗口、不查更新）启动真实服务，检查口令/来源拦截；其余为纯函数和抓取指令测试。

## 7. Git 同步与发布

新电脑应在同一个仓库中开发，不另建 Fork。开始前 `git status` / `git remote -v`；工作区干净且分支明确时可 `git pull --ff-only`。有未提交修改或分叉时先保留并解决，不强制覆盖。

默认忽略本机第三方 EXE、编译入口、dist、临时文件和下载视频。提交前运行 `git diff --check`、检查暂存差异及 `git status --short`；上游许可的原始空白按原样保留，不为通过格式检查改写许可证。

发布新版本前：

1. 核实授权范围，完成构建和验证；维护 `docs/PROJECT_STATUS.md`。
2. 同步 `Launcher.cs` 与 `GuiLauncher.cs` 的 AssemblyVersion/FileVersion/标题，`source/version.mjs`（版本号；正式版把 preview 改为 false），`download.ps1` 的显示版本，`bootstrap.ps1` 的 UserAgent，`scripts/build.ps1` 的产物名、README/使用说明版本。依赖版本只在确需升级时调整。
3. 提交源码，推送已授权的分支，等待 Windows Actions 成功；若需 PR，明确最终范围。
4. 以新 tag 发布新 Release；使用 notes 文件，上传公开 ZIP 和对应 SHA256SUMS。不覆盖旧 tag/文件；完整测试包可包含已校验的官方组件，不得上传本机私人配置/登录状态。
5. 核对 GitHub Release 是否公开、是否正确标为稳定/预发布、资产名/大小/摘要和源码提交关系。

用户已要求完整便携正式版作为下载入口，使用标准 FullPackage 构建，保留许可及官方来源。不要把个人目录直接压缩发布；本机私钥、浏览器配置和网络恢复记录必须排除。源码/文档的小改动可只同步仓库，无需重发已验证版本。

## 8. 常见问题

- `git`/`gh` 找不到：完成官方安装后重开终端，或使用实际 EXE 路径；不要复制旧机的认证缓存。
- 下载慢或超时：分别检查组件站点、视频站点和代理可达性，查看真实错误；不要先关闭安全设置。
- 哈希不符：不运行该文件；确认官方发布物是否改变，按依赖升级流程核对。不要删除校验逻辑。
- 文件不可写：核实目标权限、占用、Windows 错误码及空闲空间，不把所有失败都叫“空间不足”。
- 中文入口在 CI 找不到：确认内联脚本的 shell 为 `pwsh`，本地 `.ps1` 有 UTF-8 BOM。
- YouTube 报 “Sign in to confirm you’re not a bot” 表示本次匿名请求收到人机验证要求。窗口版可打开原网页，或在失败记录点“去 B 站搜索”。仅在用户打开搜索对话框后，用固定 YouTube oEmbed 接口查询失败视频编号对应的公开标题，超时或无标题时允许手动填写。提交后在默认浏览器打开 B 站站内搜索，或按用户选择打开限定到 B 站视频的 Google 搜索。用户核对视频并粘贴 B 站地址后走现有队列。
- 缺少组件/仅有源码：运行开发准备入口；仅双击源码 ZIP 或复制一个 EXE 都不足以运行。

## 播放抓取模块（0.4.0-alpha.1）

运行/构建需要 .NET Framework 4.8（Release >=528040）；新版 setup-dev 检查条件。构建第二个自有 CaptureHelper.exe，公开 ZIP 包含它，无新增第三方运行组件。
source/capture.mjs 是交互入口；capture-proxy.mjs 使用 Node 内置 HTTP/TLS，CaptureHelper.cs 用系统 Framework 生成本机独立 2048 位 RSA CA/7 天叶证书、维护 CurrentUser Root 信任、代理恢复日志及异常退出守护。私钥只在当前用户私有 ACL 的 LOCALAPPDATA 下，不读取浏览器 Cookie 存储。证书有一年期限；过期需在恢复网络后重新准备，不能忽略服务器证书错误。
所有证书和恢复数据都在 LOCALAPPDATA/MengrenDownloader/Capture，不得提交/打包。启动默认关闭；用户在软件输入“开启”才安装信任和切换系统代理。原手动 HTTP 代理可作为上游；PAC 暂时移除并备份，复杂/认证/SOCKS 代理不保证。不开启时不修改网络设置。仅媒体域名范围做 TLS 解读，其他域名原样 CONNECT 隧道。生产拒绝私有/回环上游，测试才显式允许本地 fixture。
代理只转发原请求，不记录正文、Cookie、Authorization；候选只保留本次内存的 URL、类型、大小、来源 origin。完整下载只重用媒体 URL 和 origin，不复制登录头。m3u8 使用既有受限中继重写片段/密钥，受保护格式拒绝；捕获结果要求视频+音轨，不把独立片段发布成完整视频。
Windows代理变更先保存日志，退出时只在设置仍属于本软件时恢复；其他应用改过代理时拒绝覆盖并保留备份。正常退出及后台守护都会尝试移除本程序证书信任。恢复网络.cmd 仅恢复本程序记录，不删除其他软件证书或改第三方配置。
CI 测试使用临时独立证书、进程内部指定 CA、隔离注册表测试路径；不安装 CurrentUser Root 证书，不修改真实系统代理。测试涵盖 HTTP/HTTPS 抓取、其他域名隧道、Cookie 不复制、完整 MP4/HLS 下载解码、无效上游 CA 拒绝、恢复及外部改动冲突。实际微信/Cami权限、某些程序的证书固定/QUIC代理行为、强制关闭窗口守护必须在有权限的用户环境另测，不用本地 fixture 代替。

## 完整测试包（0.4.0-alpha.4）

用户明确要求下载解压即可测试，不再让用户首次另下下载组件。准备环境后运行 scripts/build.ps1 -Package -FullPackage，构建前校验三个现有 EXE 的锁定哈希；缺失或错误时拒绝打包。完整包名 mengren-downloader-0.4.0-windows-x64-full.zip，摘要 SHA256SUMS-full.txt，原始许可/官方来源说明随包提供。
开发用 -Package 小包继续保留，便于初次源码环境准备；正式 Release 优先上传 full 包并在 README 给出准确文件名。不得上传个人浏览器会话、CA/私钥或网络恢复备份。跨电脑解压启动检查必须验证不触发组件下载；不把“组件齐全”当作真实咖米课程已验证。

## 课程命名与抓取批量队列（0.4.0-alpha.4）

source/capture-course.mjs 只从限定课程域名和课程路径的 JSON 响应提取与媒体 URL 明确关联的标题；不按时间/响应顺序猜测名称，不解析登录/账户接口。最多缓存 512 KiB 压缩响应，解压上限 1 MiB；客户端继续收到未修改的原响应。只保留媒体关联和标题，不保留完整 JSON、个人字段或登录头。Content-Disposition 原文件名也可提供标题。课程名未知时必须由用户填写；“命名 编号 名称”覆盖自动名。
source/capture-menu.mjs 实现数字、范围、多编号和“全部”顺序队列。输入时固定课程集合，允许同一媒体更新的签名用于后续下载；新候选不会悄悄加入活动队列。某项失败继续下一项，已成功项不会再被“全部”选择。课程 JSON 同时提供名称和明确的 MP4/HLS 地址时可生成待验证候选；下载后才算成功。没有盲目目录爬取，不得宣称所有专栏只打开首页即能下载全集。
抓取文件使用课程标题，不加地址哈希；小鹅通也使用课程标题（保留其中原有日期）。2026-10-14 起所有下载方式都只用标题命名：视频号/抖音/B 站网页备用路径去掉地址摘要，YouTube/B 站直接下载去掉 [视频编号]（yt-dlp 先下到 .mengren-XXXXXX 临时目录，成功后用 Save-MengrenUnique 发布，同名追加 (2)；PowerShell 侧 Remove-MengrenAbandonedJobs 与 Node 侧规则一致，下载前清理中断残留）。相同目录的临时 MP4 验证后以排他硬链接发布，不重复复制大视频；不支持硬链接的文件系统采用排他复制。已有同名文件使用 (2)、(3)，不得覆盖用户文件。回归包含并发保存冲突、压缩课程 JSON 原样转发、标题绑定、手动名优先、未知名取消、范围验证和批量失败继续。
用户于 2026-10-12 反馈在笔记本测试当前版本可用，已授权转为正式版；31 项回归覆盖命名和队列。用户真实反馈不能扩张为所有课程字段均已验证。

## 名称晚到与下载指令（0.4.0-alpha.4）

用户实际截图显示：输入“全部”后进入缺失名称的自由输入框，名称后台识别成功也未退出该输入框，第二次“全部”被接到用户已输入的 13. 后作为名称；当时队列显示 [1/5]，批量本身已经入队。修复取消嵌套自由名称问答；选中项目有缺失名称时队列不开始，返回唯一操作提示，等待名称补齐后重新输入指令或显式“命名 编号 名称”。批量三个别名全部/全部下载/下载全部均支持。命名指令拒绝操作词及纯编号（包括编号前缀+全部），避免误命名。候选集合固定，每项开始时取得已绑定的最新标题与媒体地址。回归精确重现 13-17 名称晚到、重复全部和 13.全部 输入，断言全部五项使用正确课程名。

抓取文件添加两位起步课程序号前缀（01. 名称.mp4）。只读取明确 lessonNumber/lessonNo/lessonOrder/videoNo/videoOrder 等正整数课程序号；不把任意 index、sort、时间或捕获队列名次猜为官方课程序号。官网未提供则回退本次候选编号（采集顺序），部分队列不从1重编。序号 编号 原课程序号支持手动校正，独立于手动标题且不被晚到的官网数据覆盖。普通小鹅通单链接文件仍保留原名和日期，不加采集序号。

## v0.4.0 正式版与英文开发目录

用户已确认 v0.4.0-alpha.4 实际测试可用并要求正式发布。v0.4.0 保持同样的功能/依赖，仅更新当前版本标识、说明、发布入口与验证状态，旧预发布 tag/资产保持不变。正式包为 mengren-downloader-0.4.0-windows-x64-full.zip，包含全部组件；常规用户无需运行“准备开发环境”。
本机正式 Git 开发目录已由用户明确要求改为 D:\mengren-downloader，与 GitHub 仓库同名；Git 历史、remote 和所有忽略文件完整保留，原指向旧目录的桌面快捷方式已更新。软件中文名称仍为猛人下载器。新电脑不要求 D 盘，克隆目录可自定；操作始终以当前 repo 证据为准。
历史 alpha 段落描述当时的修复过程；当前验证状态以正式版记录为准。强制退出/断电恢复、所有课程/平台格式不在用户本次验收保证范围内。

## 维护修复后的约定（2026-10-12）

- `source/browser.mjs` 的 `closePages` 只关闭本次 `resolveSource` 新开的标签；成功取得媒体地址后调用，失败时保留页面供用户处理登录/权限。窗口只剩一个标签时改为 `about:blank`，不关闭专用 Edge。
- `site-download.mjs` 在每个 `.mengren-XXXXXX` 临时目录写 `.owner`（进程号）。`removeAbandonedJobs` 只删除所属进程已退出、且只含文件的本程序临时目录；没有 `.owner` 的旧目录满 24 小时才删除。
- `publicIp` 允许 198.18.0.0/15（Clash/Mihomo/Surge TUN fake-ip），其余私网、回环、链路本地、CGNAT 范围仍拒绝。
- 入口用 `Console.CancelKeyPress` 拦截 Ctrl+C：子任务停止，入口提示后继续会话。`tests/ctrlc-harness.ps1` 在独立隐藏控制台里发送真实 Ctrl+C；测试运行器会让子进程继承“忽略 Ctrl+C”，所以 harness 启动入口前要先恢复正常 Ctrl+C 处理。
- 部分 Windows 电脑（已观察到运行 360 主动防御的开发机）会重置由服务器先关闭的回环短连接。抓取代理上游请求和测试客户端都请求保持连接、并在响应结束后由本方关闭；新写的回环测试也应这样做，不要用增加重试次数掩盖。


## B 站课程

`source/bili-course-target.mjs` 是无副作用的严格链接识别，供 gui-core 和下载器共用；`source/bili-courses.mjs` 读取本任务专用标签页的官方目录/播放响应，核对当前课程、课时、观看权限及完整时长。媒体仍经既有 HTTPS/公网地址/重定向检查，不读取浏览器 Cookie 或存储。

`--list <file>` 保存仅含课程目录的缓存并输出 `guiEvent({type:'course',title,total,current,folder,tracks})`；tracks 仅含编号、标题、时长和是否已下载。`--tracks-file <file> --episodes <selection>` 使用选择结果，下载前仍核对原网站最新目录及每节播放权限。窗口模式无显式选择时立即报错，不等待 readline；stdin 的 cancel 复用 site-download 的取消处理。窗口识别、排队和重试参考喜马拉雅；下载不保存带签名地址，取消关闭本任务标签并清理临时目录。

会员购原响应中观察到的 HTTP MP4，保留域名、路径和查询参数仅改为 HTTPS 后已通过真实下载；没有 HTTP 降级。只有已验证 CDN 的普通 MP4/m4s 可进入媒体中继。课堂目录时长供界面显示，下载整节校验以官方播放响应 timelength 为准（网站目录时长可能有出入）。

回归命令包含 `tests/bili-courses.test.mjs` 与 `tests/gui.test.mjs`。测试和实际账号验证分别记录于 PROJECT_STATUS，不把本地模拟或旧脚本结果当作新入口实测。
