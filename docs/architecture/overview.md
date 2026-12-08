# 3x-ui-custom 架构概览

项目以 [固定上游版本](../upstream/upstream.md) 为基础。独立业务优先在需要时新增 Custom 模块。扩展现有入站、客户端、节点或订阅行为时，沿用对应的上游服务。每项核心修改登记在 [核心修改记录](../upstream/core-modifications.md)。

## 实际代码入口

- `main.go` 启动面板与订阅服务，并负责命令行入口及进程生命周期。
- `internal/web/web.go` 的 `initRouter` 初始化面板路由。控制器负责 HTTP，服务层负责业务、事务与数据访问。管理 API 沿用面板鉴权及中间件。
- `internal/database/db.go` 初始化数据库及 schema，`internal/database/migrate_data.go` 执行数据迁移。默认使用 SQLite，也支持 PostgreSQL。
- `internal/web/runtime/` 分派本地与远程节点操作。Xray 配置变更沿用 `XrayService`，进程管理与热更新能力集中在 `internal/xray/`。
- `internal/sub/` 提供独立的终端用户订阅服务。验证链接行为时同时覆盖面板分享和订阅输出。
- `frontend/` 是 React、TypeScript、Ant Design 和 Vite 工程。Vite 构建结果进入 `internal/web/dist/`，随后由 Go 二进制嵌入。

详细调用链及运行时说明见 [上游架构文档](../architecture.md)。同步上游后，按新的固定版本重新核对这些路径。

## 定制扩展

- 独立业务在有具体需求时使用 `internal/custom/` 及对应的前端 Custom 目录，走现有路由、权限、事务与 Runtime。
- 修改 API DTO 时沿用 `make gen`。数据库变更随功能提交提供迁移、旧库兼容验证和必要的回滚说明。
- 定制发布使用项目自己的构建产物、版本、校验和与升级路径。发布流程见 [发布与部署](../development/release.md)。
