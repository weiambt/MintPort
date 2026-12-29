<p align="center"><img src="docs/icon.png" width="104" alt=""></p>
<h1 align="center">MintPort</h1>
<p align="center">Mac 上的本地项目管理器。保存启动方式，查看运行状态，一键打开控制台。</p>
<p align="center">
<a href="https://weiambt.github.io/MintPort/">官网</a> ·
<a href="https://github.com/weiambt/MintPort/releases/latest/download/MintPort-macOS-universal.dmg">下载 DMG</a> ·
<a href="https://github.com/weiambt/MintPort/releases/latest">ZIP 与校验值</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/dark.png">
  <img src="docs/light.png" alt="MintPort 的示例项目列表、控制台、启动配置和日志" width="984">
</picture>

## 安装

支持 macOS 14 及以上版本，通用二进制包含 Apple 芯片和 Intel 两种架构。打开 DMG，把 MintPort 拖入「应用程序」。使用 ZIP 时，解压后移动应用即可。

此版本使用本地 ad hoc 签名，未经 Apple 公证。请从本仓库的 Releases 下载。可在下载目录运行 `shasum -a 256 MintPort-macOS-universal.dmg`，与同一版本的 [SHA256SUMS.txt](https://github.com/weiambt/MintPort/releases/latest/download/SHA256SUMS.txt) 核对。如果 macOS 阻止首次打开，请在确认来源可信后前往「系统设置 → 隐私与安全性」，为 MintPort 选择「仍要打开」。

## 从第一个项目开始

按 **⌘N** 新建项目，或点击「发现本地服务」，从当前用户的 TCP 监听端口里选择服务。导入时会尝试从进程读取目录，请自行补充能复现启动过程的命令。选择项目后按 **⌘E** 查看或编辑配置。

| 字段 | 示例 | 说明 |
| --- | --- | --- |
| 项目名称 | Codex Lens | 可按名称或端口搜索 |
| 工作目录 | `~/.codex-lens` | 使用存在的绝对路径或以 `~/` 开头的目录 |
| 启动命令 | `npx codex-lens-dashboard` | 用登录模式的 zsh 执行，使用前台命令 |
| 监听端口 | `3000` | 可选，只负责检测。端口由项目的命令或配置决定 |
| 控制台链接 | `http://localhost:3000/` | 可选，点击标题下的链接或「打开控制台」即可访问 |

首次启动如果检测到本机已有 Codex Lens 运行目录，会建立上述配置。MintPort 不会自动运行命令。控制台支持独立的 HTTP 或 HTTPS 地址，包括路径、查询参数和片段，例如 `http://localhost:8080/admin?tab=logs#today`。保存后链接立即更新，工作目录和命令在下次启动时生效。

## 服务如何运行

- **启动与重启**　MintPort 使用 macOS 的 launchd 在当前用户会话中管理前台进程。退出应用后服务仍会运行，重新打开即可继续管理。注销或重启电脑后，配置仍在，服务需手动启动。
- **状态**　已填写端口时，以受管进程组是否监听该 TCP 端口判断就绪。没有端口时只检查进程。端口就绪不保证 HTTP 页面已经加载完毕。按 ⌘R 可立即刷新。
- **外部运行**　端口已有其他进程监听时，不会重复启动。请求重启或关闭会先提示进程和 PID，确认后还会复核端口、进程和工作目录。只向该监听进程发送 SIGTERM。若它由其他守护程序拉起，请通过原来的方式停止。
- **日志**　显示最近约 16 KiB 的标准输出和错误输出。点击「打开日志」查看当前运行的完整文件。每次启动会重置该项目日志。外部进程的原始日志请在原终端查看。
- **移除**　先关闭由 MintPort 启动的项目，再从更多菜单移除。仅删除该配置及其运行日志，保留源代码。
- **运行环境**　自行安装项目需要的 Node.js、Python 等工具。登录 Shell 不读取仅供交互使用的 `.zshrc`。如果找不到命令，请使用可执行文件绝对路径或在命令中加载对应版本管理器。不要使用后台符号 `&`、`nohup` 或要求输入密码的命令。

## 本地数据

配置、运行日志和 launchd 描述文件保存在 `~/Library/Application Support/MintPort/`。应用不需要账号，没有统计上报。命令会以你的用户权限执行，控制台链接交给默认浏览器处理。请仅运行可信命令，避免在配置和日志中写入密钥。分享截图前检查日志与路径。

## 构建与验证

在 Mac 上安装带 Swift 6.1 和 macOS 15.5 SDK 或更新版本的 Xcode Command Line Tools。应用使用 SwiftUI、AppKit 和系统工具，没有第三方运行时依赖。

```sh
./scripts/test.sh
./scripts/build.sh
./scripts/package.sh
```

测试使用临时目录、临时端口和系统 Python 3，覆盖服务发现、配置读写、控制台链接、真实 HTTP 启停、重启换进程、异常退出及外部进程保护。产物位于 `dist/`。构建后可在图形会话运行 `./scripts/preview.sh`，用示例数据生成两套官网截图，首次可能需要屏幕录制权限。

官网从 `main` 的 `docs/` 部署，使用 [Remix Icon 4.6.0](https://github.com/Remix-Design/RemixIcon) 的内联图标，见 [Apache 2.0 许可](docs/RemixIcon-LICENSE.txt)。
