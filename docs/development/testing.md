# 测试与构建

以固定上游版本的 [Makefile](../../Makefile) 和 [CI](../../.github/workflows/ci.yml) 为入口。当前基线要求 Go 1.27.4、Node.js 26、npm 11 或更高版本，以及 Bash、GNU Make。SQLite 测试需要启用 CGO 并提供 C 编译器。CI 使用 Linux，在 Windows 上可以用已有的 Linux 开发环境执行同样的命令。

## 在 WSL 2 中运行

Windows 开发环境默认在 `Ubuntu-24.04` 中运行常规测试和完整验证。双击项目根目录的 [verify-wsl.cmd](../../verify-wsl.cmd) 可执行完整的 `make verify`。运行结果会显示在窗口中，并单独保存为 `.cache/wsl-verify/make-verify-*.log`。窗口会在完成后等待按键关闭。

也可以在项目根目录的 PowerShell 中直接调用 WSL 脚本。

```powershell
wsl.exe -d Ubuntu-24.04 -u xui-verify --cd "$($PWD.Path)" --exec /bin/bash scripts/verify-wsl.sh
```

不指定参数时运行 `make verify`。只跑 Go 或前端测试时，在命令末尾加 `test-go` 或 `test-fe`。脚本会把当前源码和未提交改动复制到 Ubuntu 的临时目录，在其中安装锁定的前端依赖、检查生成文件并执行 Make 目标。Windows 工作区继续用于编辑源码和日常面板验收。

Ubuntu 内的 `/opt/3x-ui-verify/bin` 提供 Go 1.27.4、Node.js 26.14.0 和 golangci-lint 2.15.0。GCC、GNU Make 和 Playwright 的 Linux 运行库由 Ubuntu 软件包提供。依赖缓存和 Chromium 由 `xui-verify` 用户在 WSL 虚拟磁盘中复用。

## 启动 WSL 验收面板

双击项目根目录的 [start-wsl-acceptance.cmd](../../start-wsl-acceptance.cmd)。它在 `Ubuntu-24.04` 中运行当前版本的 Linux amd64 包，等登录页就绪后用 Windows 默认浏览器打开。首次解包需要 `.cache/custom-release-v<版本>/` 中的 `x-ui-linux-amd64.tar.gz` 和同名 `.sha256` 文件。

新验收库使用 [http://127.0.0.1:32153/acceptance-wsl/](http://127.0.0.1:32153/acceptance-wsl/)。首次运行会在启动窗口显示用户名 `wsl-acceptance` 和随机密码。已有教程验收库会直接复用，位置为 `~/.local/share/3x-ui-customlow/acceptance/data/x-ui.db`。在启动面板的窗口按 `Ctrl+C` 停止。重复双击会打开已经运行的同一个验收面板。

## 通用构建命令

从仓库根目录安装前端锁定依赖，随后构建前端和 Go 代码。

```bash
npm ci --prefix frontend
make build
```

完整验证还使用 CI 固定的 golangci-lint v2.15.0 和 Playwright Chromium。它涵盖生成检查、lint、格式、类型检查、测试、构建、Storybook 和 OpenAPI 一致性校验。

```bash
(cd frontend && npx playwright install chromium)
make verify
```

## 按变更范围验证

- Web 或服务变更运行受影响的 Go 包测试。需要嵌入前端目录的单独 Go 测试可先运行 `make dist-stub`。
- 模型或迁移变更验证新库和历史库，重复运行迁移检查幂等性，涉及 SQL 方言时覆盖 SQLite 与 PostgreSQL。
- 运行时变更验证热应用和重启回退。有多节点、真实 Xray 进程或并发变更时，选择 `make node-e2e`、`make xray-e2e` 或 `make race`。
- 前端变更运行 `make lint-fe format-check typecheck test-fe`。后端 DTO 变更先运行 `make gen`，审阅生成的差异，并用 `make gen-check` 核对已集成的生成结果。
- 修改分享链接或订阅输出时运行 `internal/sub` 及受影响的链接生成测试，并验证各受影响的输出格式。

测试使用临时数据库、配置目录和端口。现场数据及凭据保留在各自环境。
