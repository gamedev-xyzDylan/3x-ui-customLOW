# 上游基线

- 上游仓库为 [MHSanaei/3x-ui](https://github.com/MHSanaei/3x-ui)，Git 远程名称为 `upstream`。
- 初始基线选用稳定版 [v3.12.0](https://github.com/MHSanaei/3x-ui/releases/tag/v3.12.0)，上游提交为 [`0ed4e0355cf1fe94a396d60cb637745a2ded28ec`](https://github.com/MHSanaei/3x-ui/commit/0ed4e0355cf1fe94a396d60cb637745a2ded28ec)。
- Go 模块为 `github.com/mhsanaei/3x-ui/v3`。工具链以该版本的 `go.mod`、`.nvmrc`、`frontend/package.json` 和 [测试文档](../development/testing.md) 为准。
- GPL-3.0 许可证及版权声明随上游历史保留。许可证文本见 [LICENSE](../../LICENSE)。

在本地可用 `git rev-parse "refs/tags/v3.12.0^{commit}"` 与上面的 SHA 核对。后续按稳定 Release 同步，记录见 [同步历史](sync-history.md)。
