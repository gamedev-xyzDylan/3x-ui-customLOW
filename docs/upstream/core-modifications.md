# 上游核心修改记录

基线为 [3x-ui v3.12.0](upstream.md)。初始化阶段的变更面向项目文档及 Codex 配置，上游业务源码没有差异。

后续有意修改核心代码时，在此记录路径、行为变化、修改原因、相关验证和上游同步风险。重点覆盖路由与鉴权、公共模型与迁移、Runtime、Xray 生命周期、订阅格式及前端路由。

## 2026-12-04 Windows 端口冲突检查

- `internal/web/service/xray_bind_conflict.go` 通过按平台定义的错误码识别套接字绑定失败。`xray_bind_errno_windows.go` 使用 Winsock 错误码，`xray_bind_errno_nonwindows.go` 使用系统调用错误码。
- Windows 上现有的 TCP 和 UDP 端口占用测试曾复现漏报。修复后，`go test ./internal/web/service -run '^TestUnbindableSockets' -count=5` 通过。同步上游时复核 Windows 错误码映射及端口占用测试。

## 2026-12-07 面板广告移除

- 移除登录页和仪表盘的付费赞助卡片，以及赞助商页面、导航和命令面板入口。
- 移除 `/sponsors` 和 `/sponsors/logo/:name`、后端赞助清单和图片代理、对应的 OpenAPI 定义及翻译。同步上游时检查是否重新引入这些入口或外部赞助源。面板导航和 HTTP 路由各有回归检查。
- 移除后台桌面侧栏和移动端抽屉的上游捐赠按钮、样式和各语言的捐赠标签。侧栏测试和 Chromium 验证均覆盖两种布局。
- Windows 完整 `make verify` 通过。Chromium 使用隔离验收库验证了登录、仪表盘、赞助接口返回 404 及 Xray 运行。现有 Windows 验收面板使用新版构建和原验收库重新启动，同一地址的登录页回验通过。

## 2026-12-08 全仓推广入口清理

- 删除 GitHub 赞助配置、多语言 README 的捐赠按钮及素材、项目热度徽章和第三方推广区。
- 删除文档站导航、首页和帮助文档里的捐赠、上游社群引流及热度统计。保留技术文档、问题报告及许可证入口。
- 面板侧栏底部的版本徽章改为静态版本信息。同步上游时检查仓库首页、文档站和面板导航是否重新引入推广内容。
- WSL 完整 `make verify` 通过。文档站的类型检查、113 项测试及静态构建通过，导出文件中未找到已清理的推广链接。Windows 本机验收包和已解包的 README 同步更新。

## 2026-12-08 定制安装与更新源

- `install.sh`、`update.sh` 和 `x-ui.sh` 通过 `release-source.sh` 使用显式定制发布仓库。发布包内附校验文件对应的内容、仓库和标签标识、生命周期脚本及服务单元。校验和解包在停止服务前完成。
- 面板通过已安装的定制更新器升级。节点批量更新调用 `/panel/api/server/updateCustomPanel` 并校验主节点和目标节点的发布仓库一致。旧节点或重定向响应会返回更新失败。
- 同步上游时复核脚本下载、面板版本检查、节点 RPC、cloud-init、发布包布局和 Docker 镜像命名。`deploy/test/custom-release.sh` 覆盖主要的离线安装、更新和拒绝路径。
- WSL 完整 `make verify`、离线容器烟测和文档站静态构建通过。节点回归测试覆盖旧接口缺失和重定向。日志见 `.cache/wsl-verify/custom-release-final-verify.log`、`custom-release-smoke.log` 和 `custom-release-docs.log`。

## 定制稳定版号

- `internal/config/version` 使用 `3.12.1001`。沿用现有三段数字比较规则，补充面板对定制补丁号的升级与降序回归检查。
