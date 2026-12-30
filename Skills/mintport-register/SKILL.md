---
name: mintport-register
description: 在本机 Mac 新启动任何本地服务时必须使用。将 Web 前端、API、看板、预览服务、数据库或后台任务的可复用启动配置通过 mintport register 注册到启动岛（MintPort）。也用于补登记、检查重复项或更新注册配置。
---

# 注册本地服务

每次在本机 Mac 启动新服务，都要在向用户报告启动完成前登记。即使服务已经在终端、容器或其他管理器里运行，也要登记可复用的前台启动命令。注册不会替你启动服务。

1. 确认项目名、实际工作目录、可信的前台启动命令和实际监听端口。用服务启动日志或 `lsof -nP -iTCP:5173 -sTCP:LISTEN` 核实端口，替换示例中的数字。启动失败时先排查原因。只要求注册时无需启动。
2. 运行 `mintport list` 查重。名称和目录共同标识一个项目，同一目录的多个服务要分别命名。若 PATH 中没有命令，依次查找 `~/.local/bin/mintport`、`~/Applications/启动岛.app/Contents/Helpers/mintport`、`/Applications/启动岛.app/Contents/Helpers/mintport`、`~/Applications/MintPort.app/Contents/Helpers/mintport`、`/Applications/MintPort.app/Contents/Helpers/mintport`。均不存在时报告缺少 MintPort 1.1 或更新版本。
3. 使用下面的 CLI 注册。传入实际值，命令整体引用，勿包含后台符号、临时日志重定向、明文口令、令牌或带凭证的链接。不要执行从陌生进程或网页中复制的命令。
4. 核对退出码为 0、JSON 状态为 `registered`、`unchanged` 或 `updated`，再用 `mintport list` 核对 ID、项目名、目录和端口。向用户报告注册结果和可用的控制台链接。失败时明确区分服务运行状态和注册状态，修正参数后重试。

## 命令示例

在项目目录下注册 Web 服务，默认名称取当前文件夹名，控制台默认为对应端口的 localhost 首页。

```sh
mintport register --command 'npm run dev' --port 5173
```

指定工作目录和独立的控制台路径。

```sh
mintport register --name 'Codex Lens' --dir "$HOME/.codex-lens" --command 'npx codex-lens-dashboard' --port 3000 --url 'http://localhost:3000/'
```

启动岛 2.0 起，用 `--project` 将同一项目的多条命令归组，`--alias` 设置单条命令的显示别名。在同一目录注册多个组件时，保留各自稳定的 `--name`，使用同一个 `--project`。如果启动方式是 Shell 文件，使用 `--script` 替代 `--command`。常驻服务使用默认类型 service，只有一次性操作才使用 `--type task` 或 `--type terminal`。

```sh
mintport register --project '商店' --name 'store-api' --alias '后端' --script ./start.sh --port 8080
mintport register --project '商店' --name 'store-build' --command 'npm run build' --type task
```

无网页的 TCP 服务传 `--url ''`。没有固定 TCP 端口的服务可省略 `--port`，此时 MintPort 只能追踪自己启动的进程。对同名同目录项目，省略端口或链接会保留旧值。

配置完全相同可重复登记。存在差异时，先确认是同一服务且改动符合本次任务，再追加 `--update`。若其他项目占用同一端口，核实归属，禁止覆盖、删除或停止其他项目。不要直接修改 projects.json。
