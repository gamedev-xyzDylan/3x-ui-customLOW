# 上游同步历史

## 2026-12-03

初始化基线选用 [3x-ui v3.12.0](upstream.md)，提交为 `0ed4e0355cf1fe94a396d60cb637745a2ded28ec`。构建验证环境与命令见 [测试与构建](../development/testing.md)。

- 本地 `main` 和 Release 标签指向同一提交，`git fsck --connectivity-only --no-reflogs` 通过。
- 在临时功能分支上验证了 Worktree 的工作目录隔离，随后清理验证目录及分支。
- 使用 Node.js 26.14.0 和 npm 11.21.3 执行了 `npm ci`、`npm run build`、`npm run lint` 和 `npm run typecheck`，均通过。
- 初始化当日未找到 GNU Make，便携 Go 下载超时。

## 2026-12-04

- 重新下载 Go 1.27.4 Windows x64，核对官方 SHA-256 并运行 `go version`。
- 使用便携 GNU Make 4.4.1 和 MinGW-w64 GCC 16.2.0 启用 `CGO_ENABLED=1`，`make build` 通过。
- `go test ./internal/database -run '^(TestBackupSQLite|TestDumpAndRestoreSQLiteRoundTrip$)' -count=1 -v` 通过，覆盖 5 项 SQLite 备份与还原测试。
- 修复 [Windows 端口冲突检查](core-modifications.md) 后，原始 `make verify` 命令退出码为 0。代码生成、双端 lint、格式、类型检查、Go 测试、前端 263 个测试文件中的 2300 项用例、完整构建、Storybook 构建和 OpenAPI 一致性检查均通过。
- Windows amd64 验证 ZIP 通过 SHA-256 校验。用临时 SQLite 数据库和回环端口验证了全新安装、从 `3.11.0` 升级、备份还原及回滚。各阶段均检查了面板登录、订阅监听和 Xray 运行状态。
- 启用 CGO 的 Linux amd64 交叉构建通过。产物经 ELF 头与程序头检查确认为静态链接，并生成 SHA-256 文件。
- Linux 部署脚本语法检查通过，上游安装器函数测试为 59 项通过。
- 本地验证产物、校验文件和完整日志位于 `.cache/release-check-20261204/`。

### Linux 部署验证

- 在 Ubuntu 24.04.5 LTS 的 WSL 2 环境中安装并启用 Docker Engine 29.10.1，用于容器烟测和 systemd 验证。
- `deploy/test/smoke-noninteractive.sh v3.12.0` 退出码为 0。使用已校验的上游发布包缓存，在 Ubuntu 24.04 容器中验证首次非交互安装、面板 HTTP 200 和同版本重装后保留自定义文件。安装器两次均通过自身的发布包校验。日志位于 `.cache/linux-deploy-check/container-smoke.log`。
- 在 WSL Ubuntu 的 systemd 下，使用本地构建的 Linux amd64 产物和仓库 Debian 服务单元，验证了启动、重载、重启和停止操作。运行阶段的面板登录、订阅监听和 Xray 状态检查均通过。日志位于 `.cache/linux-deploy-check/systemd-smoke.log`。

后续每次同步记录日期、起止 tag 与提交、解决过的冲突、数据兼容检查、验证结果和集成提交。
