# Windows 本地构建 HTML 手册

本手册记录 2026-12-12 在 Windows + Docker Desktop 上成功执行的构建方法，目标是生成可离线打开的 `cimbar_js.html`。验证的仓库提交为 `0eee8920f9c35188b29e81ec995bb7cac2216de1`，本手册及 `scripts/` 中的本地构建脚本是随后加入的。

## 1. 已验证的环境与产物

| 项目 | 本次实际使用 |
| --- | --- |
| 宿主机 | Windows，PowerShell，Docker Desktop 的 Linux 容器引擎 |
| 编译环境 | `emscripten/emsdk:5.0.0` |
| OpenCV | **4.12.0 源码**，不是 Android SDK 或 Windows 二进制包 |
| 构建工作盘 | Docker volume `aimbar-html-work`，容器内 `/work` |
| 并行数 | OpenCV 6 个进程；libcimbar 使用原脚本的 `make -j5` |
| 本次 Docker 可用资源 | 16 个逻辑 CPU、约 12.57 GiB 内存；这是验证环境记录，不是最低配置要求 |

本次 amd64 镜像的 registry manifest 摘要为 `sha256:5501e0b1f60ad22d3a0ab8635545a7a2dd93cbbb46a85f96ac354686be715aec`。本机构建使用已导入的 `5.0.0` 标签；更换镜像或 OpenCV 版本后，应重新验证兼容性。

成功后，输出目录包含：

| 文件 | 用途 |
| --- | --- |
| `cimbar_js.html` | 双击即可使用的单文件离线编码器，本次约 1 MB |
| `cimbar.wasm.tar.gz` | WebAssembly 网站资源包 |
| `web/` | 已解压的 WebAssembly 网站，包括发送端、接收端及图标 |
| `cimbar.asmjs.zip` | 上游脚本命名的单文件 JavaScript 分发包 |

`asmjs` 是上游目录、变量和压缩包的命名。该分支使用 `SINGLE_FILE=1`；不要据名称推断产物完全不含 WebAssembly。

## 2. 下次在当前电脑快速重建

启动 Docker Desktop，进入本仓库根目录，在同一个 PowerShell 会话执行：

```powershell
Set-Location C:\Users\phx10\code\aimbar\libcimbar
docker info
if ($LASTEXITCODE -ne 0) { throw 'Docker Linux 引擎未就绪' }
docker image inspect emscripten/emsdk:5.0.0
if ($LASTEXITCODE -ne 0) { throw '请先完成下一节的镜像准备' }
.\scripts\build-web.ps1
```

默认读取 `../build-tools/opencv-4.12.0-full.tar.gz`，输出到 `../artifacts/`，复用 `aimbar-html-work` 缓存。路径均相对仓库推导，不依赖聊天记录中的外置脚本。不同路径可显式传入：

```powershell
.\scripts\build-web.ps1 `
  -OpenCvArchive C:\deps\opencv-4.12.0.tar.gz `
  -OutputDirectory C:\build-output\libcimbar `
  -CacheVolume libcimbar-web-work
```

同一缓存卷用于同一份源码的串行重建；不要同时启动两个任务共用它。成功标志是命令正常退出，且日志中出现 `HTML_BUILD_SUCCEEDED`。如果失败，应查看首个具体错误，不能只依据目录中遗留的旧文件判断成功。

## 3. 新环境首次准备

安装 Docker Desktop 并启用 Linux 容器，确保 `docker info` 能读取服务端状态。仅能运行 `docker --version` 不代表服务已启动。

从仓库根目录执行：

```powershell
$dependencyDirectory = Join-Path (Split-Path (Get-Location).Path -Parent) 'build-tools'
New-Item -ItemType Directory -Path $dependencyDirectory -Force | Out-Null
$openCvArchive = Join-Path $dependencyDirectory 'opencv-4.12.0-full.tar.gz'
curl.exe --fail --location --retry 3 --max-time 1800 `
  --output $openCvArchive `
  https://codeload.github.com/opencv/opencv/tar.gz/refs/tags/4.12.0
if ($LASTEXITCODE -ne 0) { throw 'OpenCV 源码下载未完成' }
tar -tzf $openCvArchive > $null
if ($LASTEXITCODE -ne 0) { throw 'OpenCV 源码压缩包不完整' }
docker pull emscripten/emsdk:5.0.0
if ($LASTEXITCODE -ne 0) { throw 'Emscripten 镜像下载失败' }
.\scripts\build-web.ps1
```

本次源码 tar.gz 完整大小为 **95,254,890 字节**。文件大小只用于辅助发现截断；还应成功读取整个 tar.gz。构建脚本在容器内解压它，不要求宿主机额外安装 Emscripten、Java、OpenCV 或 C++ 编译器。

源码来自 tag `4.12.0`；也可用 `git clone --depth 1 --branch 4.12.0 https://github.com/opencv/opencv.git` 获取源码检查，但本构建入口仍需要上述 tar.gz。

## 4. 脚本中必须保留的处理

本仓库的 `scripts/build-web-container.sh` 来自本次成功构建的完整配方：

1. 将 libcimbar 源码复制到 Linux 工作卷，OpenCV 用单个压缩包传入并解压，减少 Windows 共享目录大量小文件的读取开销。
2. 在容器副本中规范化 `package-wasm.sh` 和 `web/wasmgz.sh` 的换行。仓库为新 shell 脚本设置了 `eol=lf`。
3. 使用镜像已有的 Python，移除打包脚本中的 `apt update/install`，避免每次构建重复访问系统软件源。
4. 将重复执行会失败的 `mkdir` 改为 `mkdir -p`，允许复用工作卷。
5. 将 OpenCV JS 构建器的实际 Make 目标改为 **`opencv_core`、`opencv_imgproc`、`opencv_photo`、`opencv_calib3d` 静态库**。依赖库由 Make 自动构建。libcimbar 直接链接这些 C++ 静态库，不需要 OpenCV 自身的 JS 绑定可执行文件。
6. 完整执行上游 `package-wasm.sh`，先构建 WASM、打包网站，再构建单文件分支，最后执行 `package-cimbar-html.py`。
7. 将产物复制出容器；容器使用 `--rm`，源码与项目编译缓存保存在命名卷中。

这些修正在容器内副本上执行，不会改写宿主仓库中的上游打包脚本。升级上游后，应检查 OpenCV 构建器中对应的 Make 调用是否仍然匹配本地脚本的替换规则。

**不要设置 `SKIP_JS=1` 来构建单文件 HTML。** 原脚本会提前退出，跳过单文件分支和 HTML 内联打包。

## 5. 本次踩坑与排查顺序

| 现象 | 本次原因与处理 |
| --- | --- |
| Docker 报 named pipe 不存在或无法连接 daemon | Docker Desktop 没启动。先让 `docker info` 成功，再构建。 |
| OpenCV JS 绑定报 `std::disjunction`、`std::apply` 不存在 | OpenCV 默认 C++11 与 Emscripten 5 绑定头文件不兼容。仅将 JS 绑定目标切到 C++17 后，还遇到了下一项错误。最终方案是构建所需静态库，已体现在附带脚本中。 |
| `invalid command line setting -sDEMANGLE_SUPPORT=1: No longer supported` | OpenCV 自身 JS 绑定含旧链接选项。直接照搬旧配方继续构建 `opencv.js` 会失败；使用本手册的静态库目标。 |
| 只有 `web/index.html`，打开后不能编码 | 源码 HTML 仍引用未编译的 JS/WASM；应使用生成的 `cimbar_js.html` 或完整 `web/` 网站产物。 |
| Windows 下 shell 提示 `$'\r'`、解释器或选项异常 | 检查 CRLF。容器入口脚本必须是 LF，上游副本也要规范化。 |
| 源码复制到容器很慢 | 使用 Linux volume 和 OpenCV tar.gz；不要把整个 OpenCV 构建目录放在 Windows bind mount 上反复编译。 |
| 增量构建出现 `File exists` | 原脚本使用裸 `mkdir`；附带脚本已改为 `mkdir -p`。 |
| 下载长时间停滞、超时，或 ZIP/tar 损坏 | 先解决依赖下载，再启动构建；校验完整性并查看实际传输字节。不能把一个已存在的文件视为完整下载。 |

本机有 `127.0.0.1:7897` 代理。需要时可为 `curl.exe` 增加 `--proxy http://127.0.0.1:7897`；Docker 拉镜像的代理应在 Docker Desktop 中配置。两者不是同一项设置。

本次普通 `docker pull` 曾在大层传输时停滞，最终通过官方 registry 下载分层、校验 SHA-256 并 `docker load` 导入成功。临时工具仍在当前电脑的 `../build-tools/fetch-emsdk.py`、`download.py`；它们是下载救急工具，**不是本手册构建流程的必要依赖**。若维护类似工具，必须从 manifest 获取精确字节数和摘要，逐块验证 Content-Range，并在后续层请求前刷新会过期的 registry token。不要输出 token，也不要将估算的大小用于合并文件。

GitHub codeload 本次不接受用于续传的 Range 请求；不能假定所有下载地址都支持 `curl -C -`。应先检查服务器响应。SDK/发行版二进制下载支持 Range 的情况，不能直接套用到源码 tar.gz。

## 6. 验证产物能用

从本仓库根目录执行：

```powershell
$outputDirectory = Join-Path (Split-Path (Get-Location).Path -Parent) 'artifacts'
Get-Item (Join-Path $outputDirectory 'cimbar_js.html')
Get-FileHash (Join-Path $outputDirectory 'cimbar_js.html') -Algorithm SHA256
Start-Process (Join-Path $outputDirectory 'cimbar_js.html')
```

在 Edge/Chrome 中选择一个有内容的测试文件，确认文件名显示正确、出现彩色条码且画面持续变化。关闭网络后重新打开单文件并重复选择文件，可检查离线使用。不要只验证 HTML 能打开或按钮能点击。

本次用 Edge 自动化验证了 **65,536 字节**测试文件：运行时初始化成功、文件读入成功、两次条码截图不同、没有外部 HTTP 请求或编码运行时错误。`file://` 下出现 ServiceWorker 无法注册的提示，是 PWA 注册受文件协议限制；这次离线编码仍通过验证。若要测试 PWA 或网站资源包，应使用 HTTP/HTTPS，而不是文件协议。

网站资源可从 `artifacts/web/` 启动本地 HTTP 服务（宿主机安装 Python 3 时）：

```powershell
python -m http.server 8080 --directory (Join-Path $outputDirectory 'web')
```

访问 `http://localhost:8080/`。网站测试与单文件离线测试应分别执行。

本次单文件 SHA-256 为 `c02512dbb09b38c7f83564b43a73a28388619f9e9d01ab837dc9d1bc1cc1ed8d`，仅标识本次产物。日期、源码、工具链或构建参数变化后，摘要可能变化，不应将此摘要用作所有后续构建的固定通过条件。

本手册落库后，已再次运行仓库内 `scripts/build-web.ps1`，输出到独立验证目录；构建成功，单文件 HTML 的 SHA-256 与上述浏览器验证过的产物一致。

## 7. 缓存与成功记录

本次最终日志为当前电脑的 `../build-tools/html-build4.log`，验证记录位于 `../artifacts/html-verification.json`、`build-report.json` 和 `html-preview.png`。这些外部文件用于追溯，本仓库内的手册与脚本才是下次执行入口。

保留命名卷能复用项目编译结果。怀疑旧编译缓存导致问题时，传入一个新的 `-CacheVolume` 名称进行独立构建即可；不必先删除旧卷。首次下载与首次编译的耗时，不代表增量构建耗时。宿主临时镜像包、分块下载目录不是构建输入；OpenCV 源码压缩包和 Docker 中的编译镜像则是构建输入。
