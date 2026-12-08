# Git 与 Worktree

`main` 是稳定集成线。用 `feature/*` 开发功能，`bugfix/*` 修复普通问题，`hotfix/*` 处理紧急问题，`sync/upstream-*` 同步上游，`release/*` 进行发布验证。

`upstream` 指向 [官方仓库](https://github.com/MHSanaei/3x-ui)，`origin` 指向定制项目仓库。同步与推送前分别核实远程目标。提交按可独立审阅的变更拆分，可使用 `feat(custom)`、`fix(custom)`、`docs(custom)`、`build(custom)` 或 `sync(upstream)` 等提交类型。

推送到公开仓库前检查暂存内容。仅纳入源码、项目配置、公开文档和无真实数据的测试素材。账号、令牌、私有服务地址、数据库、证书、私钥、验收日志和机器专用配置保留在本地。

## 并行工作树

并行实现前在集成目录确认 `git status --short --branch`、基线提交与 `git worktree list`。为每个写入任务分配唯一分支、目录和文件范围。当前 Windows 项目的示例命令如下。

```powershell
git worktree add -b feature/backend-example ..\3x-ui-customLOW_worktree\backend-example main
git worktree list
```

每个工作树使用独立的数据库、日志、端口和构建输出。验证已交接的工作树没有待保留的改动或数据后，用 `git worktree remove <path>` 清理。提交、合入和推送按用户授权执行。

## 同步稳定版本

1. 从 `upstream` 获取目标稳定 Release 的 tag，核对官方提交 SHA，从 `main` 创建 `sync/upstream-vX.Y.Z`。
2. 对照 [核心修改记录](../upstream/core-modifications.md) 核查冲突和兼容性，再合并该 tag。
3. 运行 `make verify` 和受影响的专项回归，更新 [基线记录](../upstream/upstream.md) 与 [同步历史](../upstream/sync-history.md)。
4. 通过评审和授权后合入 `main`。
