# MoonDraw shell (M4)

前端始终是 `dist/index.html`（由 `tools/build-exe.ps1` 把 JS/CSS 内联成的单文件）。这里提供两种“双击即用”的壳，共用同一份前端。

| 方案 | 产物 | 体积 | 前提 | 本机验证 |
| --- | --- | --- | --- | --- |
| `launcher/`（已交付） | `MoonDraw.exe` | 460 KiB（内含 218 KB 前端） | 目标机有 Edge 或 Chrome（Win10/11 默认有） | 构建、内嵌、解包、浏览器解析全部验证；窗口弹出受沙箱限制，见下 |
| `tauri/`（已出 NSIS 安装包） | `src-tauri/target/release/moondraw-shell.exe`；`bundle/nsis/MoonDraw_0.25.0_x64-setup.exe` | 42.4 MB exe / 38.0 MiB 安装包 | Rust 1.95+、Node/npm、WebView2 运行时、依赖下载 | ✅ 通过 rsproxy 镜像拉取 379 个 crate，`cargo build --release` 成功，启动 3 秒后进程存活；`@tauri-apps/cli` 2.13.1 + NSIS 3.13 成功生成安装包 |

## launcher：零依赖便携壳

```powershell
pwsh -NoProfile -File ..\..\tools\build-exe.ps1
dist\MoonDraw.cmd             # 双击运行（已验证出窗口）
dist\MoonDraw.exe             # 直接跑；若本机策略不允许 exe 拉起浏览器则无窗口
dist\MoonDraw.exe --where     # 把解析结果写到同目录 where.txt
dist\MoonDraw.exe --dump-html # 把内嵌前端释放到同目录
```

`MoonDraw.cmd` 与 `MoonDraw.exe` 是同一份前端的两个入口：

| 入口 | 机制 | 本机验证 |
| --- | --- | --- |
| `MoonDraw.cmd` | shell 里 `start <browser> --app=...` | ✅ 窗口出现，渲染像素已核对 |
| `MoonDraw.exe` | 内嵌前端 → 解包 → 自己 spawn 浏览器 | ⚠️ 解包与解析正确，**拉起浏览器这一步在本机被拦** |

**为什么两个都要**：`MoonDraw.exe` 是真正的单文件（460 KB，拷走就能跑），但某些环境（这台就属于）不允许一个 GUI 子进程再拉起浏览器——Chrome 以 `0x80000003` 直接退出，Edge 报 `%TEMP% is not writable` 后停白页。同一条命令从 shell 执行则一切正常。所以 `MoonDraw.cmd` 作为兜底入口，代价是闪一下控制台。

行为（exe 路径）：

1. 把内嵌的 `moondraw.html` 释放到 **exe 同目录**（便携语义）；该目录只读时依次回退到 `%LOCALAPPDATA%\MoonDraw`、`%TEMP%\MoonDraw`。
2. 在 html 旁边建 `profile\` 作为浏览器用户目录，并写入 Chromium 约定的 `First Run` 标记，避免全新 profile 卡在首启白页。
3. 找浏览器：Chrome 优先，其次 Edge（Win10/11 必然存在）。
4. 以 `--app=` 模式启动，得到无地址栏、无标签页的应用窗口——渲染引擎和 WebView2 是同一个 Chromium。

零 crate 依赖（本机无 crates.io），只用 `std` + 两个 Win32 调用（`MessageBoxW`、`CommandExt::creation_flags`）。

### 踩过的四个坑（都写进代码注释了）

1. **直接 `CreateProcess` 拉起浏览器会让 Chrome 以 `0x80000003` 退出**；经由 `cmd /C start` 才稳定。
2. **`CREATE_NO_WINDOW` 会让 `start` 用 `SW_HIDE` 创建子窗口**——进程起来了但永不可见；改 `DETACHED_PROCESS`。
3. **`FreeConsole` 之后的继承句柄是死的**，子进程会误判；改为 GUI 子系统 + 给子进程空 stdio。
4. **全新 profile 的 Edge 会停在白页**（标题一直是 URL）；写 `First Run` 标记 + `--disable-features=msEdgeFirstRunExperience,msEdgeWelcomePage` 解决。

## tauri：正式壳（release exe + NSIS 安装包）

前端零改动——Tauri 只是把仓库根目录的 `dist/index.html` 塞进 WebView2。

```powershell
pwsh -NoProfile -File ../../tools/build-exe.ps1   # 先生成根 dist/index.html
cd shell/tauri
npm install --registry https://registry.npmmirror.com   # 或官方源；锁定在 package-lock.json
npx tauri build --bundles nsis
```

若环境变量 `PATH` 里没有 npm（如某些非交互子进程），可直接用 Node 调 CLI：

```powershell
$env:CARGO_SOURCE_CRATES_IO_REPLACE_WITH = 'rsproxy-sparse'
$env:CARGO_SOURCE_RSPROXY_SPARSE_REGISTRY = 'sparse+https://rsproxy.cn/index/'
cd shell/tauri
node node_modules/@tauri-apps/cli/tauri.js build --bundles nsis
```

本机已构建：`src-tauri/target/release/moondraw-shell.exe`（42.4 MB，profile 使用 `codegen-units = 16` / `lto = false` 以缩短链接时间）与 `src-tauri/target/release/bundle/nsis/MoonDraw_0.25.0_x64-setup.exe`（37.98 MiB / 39,819,610 字节）。`tauri build` 首次会从 GitHub Releases 下载 NSIS 3.13 与 `nsis_tauri_utils` 0.6.1（带哈希校验），再调用 `makensis` 产出安装包。release exe 启动 3 秒后进程保持存活（窗口交互需桌面环境人工确认）；NSIS 安装包已实测静默安装/卸载：`/S /NS /D=<目录>` 安装 exit 0（生成 `moondraw-shell.exe` 42,401,792 字节与 `uninstall.exe`），`uninstall.exe /S` 卸载 exit 0 且等待自删除后残留文件 0（运行环境需要可写的 TEMP；当前沙箱默认 TEMP 下 NSIS 无法解包，需 `TEMP/TMP` 指向可写目录）；交互式安装向导仍需桌面环境人工确认。

修复与踩坑记录：

1. `tauri.conf.json` 的 `frontendDist` 改为 `../../../dist`（原 `../dist` 指向不存在的 `shell/tauri/dist`）；
2. 生成 `icons/icon.ico`（32×32 32bpp DIB）；
3. `Cargo.lock` 固定 `cargo-platform 0.3.3`（0.3.5 要求 rustc 1.97，本机为 1.95）；
4. crates.io 直连超时，使用 `rsproxy.cn` 稀疏索引镜像拉取依赖；
5. 原 release profile 的 fat LTO 链接超过 20 分钟仍无结果，改为 `lto = false` 后构建很快完成；
6. 应用标识原为 `com.moondraw.app`，tauri CLI 警告 `.app` 后缀与 macOS 应用包扩展名冲突，改为 `com.moondraw.desktop`；
7. `shell/tauri/package.json`、`tauri.conf.json` 与 `src-tauri/Cargo.toml` 版本号同步为 `0.25.0`，`package-lock.json` 锁定 `@tauri-apps/cli` 2.13.1；
8. NSIS 静默安装（`/S`）在默认沙箱 TEMP 下直接 exit 2，把 `TEMP`/`TMP` 指向可写目录后正常。
