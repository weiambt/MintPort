<p align="center"><img src="docs/icon.png" width="104" alt=""></p>
<h1 align="center">启动岛</h1>
<p align="center">Mac 本地服务与脚本控制台 · Launch Isle</p>
<p align="center">
<a href="https://weiambt.github.io/MintPort/">官网</a> ·
<a href="https://github.com/weiambt/MintPort/releases/latest/download/MintPort-macOS-universal.dmg">下载 DMG</a> ·
<a href="https://github.com/weiambt/MintPort/releases/latest">ZIP 与校验值</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/dark.png">
  <img src="docs/light.png" alt="启动岛的示例项目列表、控制台、启动配置和日志" width="984">
</picture>

## 安装

支持 macOS 14 及以上版本，通用二进制包含 Apple 芯片和 Intel 两种架构。打开 DMG，把启动岛拖入「应用程序」。使用 ZIP 时，解压后移动应用即可。

此版本使用本地 ad hoc 签名，未经 Apple 公证。请从本仓库的 Releases 下载。可在下载目录运行 `shasum -a 256 MintPort-macOS-universal.dmg`，与同一版本的 [SHA256SUMS.txt](https://github.com/weiambt/MintPort/releases/latest/download/SHA256SUMS.txt) 核对。如果 macOS 阻止首次打开，请在确认来源可信后前往「系统设置 → 隐私与安全性」，为启动岛选择「仍要打开」。

## 从 MintPort 升级

MintPort 从 2.0 起更名为启动岛（Launch Isle）。保留相同的应用标识、项目数据、命令 ID、日志目录与 `mintport` 命令名。请退出旧版界面，再打开启动岛。不要使用旧版编辑新配置。若原有 CLI 或 Skill 符号链接指向旧版应用包，请将其改为下方的新路径。首次升级前建议备份 `~/Library/Application Support/MintPort/projects.json`。

## 本地服务

- 按 **⌘N** 添加一条命令，从「所属项目」下拉框选择已有项目，或点右侧的「新建项目…」。新项目随命令一起保存。左侧项目标题可折叠，标题右侧的「…」可编辑项目别名、继续添加命令。项目可以同时包含服务和快捷指令。
- 拖动项目标题调整整组顺序，折叠时也能拖。拖动命令行可在同一项目、同一分类内排序。青绿色横线表示插入位置，松手后自动保存。两个分类共享项目顺序，服务和快捷指令分别排序。
- 在 **编辑配置**（⌘E）里设置显示别名。工作目录从下拉框选择，或点「浏览目录…」指定新路径。已有命令的原名和 CLI 标识会保留。搜索支持原名、别名和端口。
- 为服务填写一行前台命令，或选择、新建一个 Shell 文件。监听端口用于检测，实际端口由命令决定。
- 点单行命令右侧的「编辑」，直接在原处修改。回车保存，Esc 取消。保存不会重启服务，新命令在下次启动时生效。点左侧的终端图标只打开工作目录，不执行命令。
- 控制台支持独立的 HTTP 或 HTTPS 地址、路径、查询参数和片段。点击带地球标记的左侧图标或详情大图标直接打开地址，点名称查看配置。点击文件夹图标打开工作目录。
- 从「发现本地服务」导入本机服务时，补充能复现启动过程的命令。首次启动若检测到 Codex Lens 的运行目录，会预填看板配置。

## 快捷指令

将「运行方式」设为 **快捷指令**，再选择执行类型。

- **交互式终端** 在工作目录中运行命令，适合 Codex CLI。点击运行或单行命令左侧的终端图标时，启动岛都会重新查询 macOS 的文件关联。先看 `.sh`，如果它没有默认应用或关联到编辑器，再看 `.command`。只使用系统登记为可打开 Unix 可执行文件的应用。两者都不符合时会提示你选择终端，不会把命令交给编辑器。
- **后台** 执行一次，保留日志和退出状态，适合打开应用或构建项目。

如需切换终端，在访达选取一个 `.sh` 文件，点「显示简介 → 打开方式」，选择终端后点「全部更改」。这会改变整台 Mac 上当前用户的文件关联。启动岛会在下次点击时使用新设置，无需重启。

「从模板添加」提供打开文本编辑、Codex 新建对话和 Codex 继续对话。Codex 需要本机安装并配置 CLI。

![快捷指令与脚本编辑](docs/task.png)

脚本保留原路径，支持绝对路径或相对于工作目录的路径。可使用系统 sh、bash 或 zsh 的脚本头。无脚本头时默认使用 zsh，扩展名为 bash 时使用 bash。「打开」通过文本编辑查看，「编辑」在应用内保存 UTF-8 原文件。脚本保存独立于命令配置，移除命令会保留脚本文件。

## CLI

启动岛内置命令行和 [mintport-register Skill](Skills/mintport-register/SKILL.md)。以下命令适用于已将应用放入 /Applications 的 Mac。如果安装在个人应用程序目录，请把第一行换成 `app="$HOME/Applications/启动岛.app"`。

```sh
app="/Applications/启动岛.app"
mkdir -p "$HOME/.local/bin" "$HOME/.codex/skills"
ln -s "$app/Contents/Helpers/mintport" "$HOME/.local/bin/mintport"
ln -s "$app/Contents/Resources/mintport-register" "$HOME/.codex/skills/mintport-register"
export PATH="$HOME/.local/bin:$PATH"
```

若以后重新打开终端时找不到命令，可将上面的 PATH 设置加入 Shell 配置。已存在同名链接时，请先确认其指向。使用 Codex 时，在全局 `~/.codex/AGENTS.md` 中加入一行「在本机 Mac 每新启动一个本地服务，都必须使用 mintport-register Skill 注册到 启动岛 并核验结果」。新会话会读取这条约定。手动在终端启动的进程可以用下列命令登记。

```sh
mintport register --command 'npm run dev' --port 5173
mintport register --name 'Codex Lens' --dir "$HOME/.codex-lens" --command 'npx codex-lens-dashboard' --port 3000 --url 'http://localhost:3000/'
mintport register --project '商店' --name 'store-api' --alias '后端' --script ./start.sh --port 8080
mintport register --project '商店' --name 'build' --command 'npm run build' --type task
mintport register --project '商店' --name 'Codex' --command 'codex' --type terminal
mintport list
```

- 注册仅保存配置，不执行命令，也不会重启已有服务。应用在下次刷新时加载新配置，可用 ⌘R 立即刷新。
- 默认使用当前工作目录及文件夹名。指定监听端口时自动生成 localhost 控制台地址。用 `--url` 指定完整链接，无网页时传 `--url ''`。不监听固定 TCP 端口时可省略 `--port`。
- 同一目录、同一名称会复用项目 ID。需要修改已有配置时，在注册命令中加 `--update`。省略端口和自定义链接会保留旧值，自动生成的首页随端口更新。其他项目占用端口时拒绝写入。
- 成功返回 JSON，状态为 `registered`、`unchanged` 或 `updated`。出错时退出码非零。使用 `mintport list` 查看 ID、名称、目录和端口。

## 服务如何运行

- **启动与重启**　启动岛使用 macOS 的 launchd 在当前用户会话中管理前台进程。退出应用后服务仍会运行，重新打开即可继续管理。注销或重启电脑后，配置仍在，服务需手动启动。
- **状态**　已填写端口时，以受管进程组是否监听该 TCP 端口判断就绪。没有端口时只检查进程。端口就绪不保证 HTTP 页面已经加载完毕。按 ⌘R 可立即刷新。
- **外部运行**　端口已有其他进程监听时，不会重复启动。请求重启或关闭会先提示进程和 PID，确认后还会复核端口、进程和工作目录。只向该监听进程发送 SIGTERM。若它由其他守护程序拉起，请通过原来的方式停止。
- **日志**　显示最近约 16 KiB 的标准输出和错误输出。点击「打开日志」查看当前运行的完整文件。每次启动会重置该项目日志。外部进程的原始日志请在原终端查看。
- **移除**　先关闭由启动岛启动的项目，再从更多菜单移除。仅删除该配置及其运行日志，保留源代码。
- **运行环境**　自行安装项目需要的 Node.js、Python 等工具。登录 Shell 不读取仅供交互使用的 `.zshrc`。如果找不到命令，请使用可执行文件绝对路径或在命令中加载对应版本管理器。不要使用后台符号 `&`、`nohup` 或要求输入密码的命令。

## 本地数据

项目和命令都保存在 `~/Library/Application Support/MintPort/projects.json`。每条命令是一条记录，项目顺序取决于各项目第一次出现的位置。拖动排序只调整记录顺序，保留命令 ID 和启动配置，不会重启服务。

配置、运行日志和 launchd 描述文件保存在 `~/Library/Application Support/MintPort/`。应用不需要账号，没有统计上报。命令会以你的用户权限执行，控制台链接交给默认浏览器处理。请仅运行可信命令，避免在配置和日志中写入密钥。分享截图前检查日志与路径。

## 构建与验证

在 Mac 上安装带 Swift 6.1 和 macOS 15.5 SDK 或更新版本的 Xcode Command Line Tools。应用使用 SwiftUI、AppKit 和系统工具，没有第三方运行时依赖。

```sh
./scripts/test.sh
./scripts/build.sh
./scripts/package.sh
```

测试使用临时目录、临时端口和系统 Python 3，覆盖服务发现、配置读写、控制台链接、真实 HTTP 启停、重启换进程、异常退出及外部进程保护。产物位于 `dist/`。构建后可在图形会话运行 `./scripts/preview.sh`，用示例数据生成两套官网截图，无需读取桌面内容。

官网从 `main` 的 `docs/` 部署，使用 [Remix Icon 4.6.0](https://github.com/Remix-Design/RemixIcon) 的内联图标，见 [Apache 2.0 许可](docs/RemixIcon-LICENSE.txt)。
