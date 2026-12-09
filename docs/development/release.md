# 发布与部署

定制发布使用自己的二进制、校验文件及发布渠道。定制安装、升级、备份、回滚和 systemd 单元随已验证的部署实现交付。上游发布脚本只用于查阅其支持的构建方式。

定制稳定版沿用三段数字版本号，同一主版本和次版本系列的定制补丁号从 `1001` 递增。首版为 `v3.12.1001`。上游标签与提交单独记在[上游基线](../upstream/upstream.md)。

## Linux 安装和升级

在定制源码目录运行以下命令，将 `owner/repo` 替换为实际发布仓库。

```bash
sudo env XUI_RELEASE_REPOSITORY=owner/repo bash ./install.sh
```

可追加 `dev-latest` 或定制仓库中已发布的版本标签。安装器校验 Linux 包的 `.sha256`，检查包内 `custom-release` 中的仓库和标签，再安装面板、命令行脚本和服务单元。安装完成后，定制源会写入本发行版的 x-ui 服务环境文件。稳定版、开发版和指定版本共用此配置。

已有安装首次迁移时，先备份数据库和配置，然后用上述定制安装器重装。主面板和节点都需要完成这一步，且使用相同的定制发布仓库，才能从主面板发起批量节点更新。旧节点会拒绝新的更新请求。

Cloud-init 同样要求填写 `XUI_RELEASE_REPOSITORY`。发布工作流将 Docker 镜像推送至定制仓库对应的 `ghcr.io/owner/repo`，使用已发布的定制镜像标签重建容器。源码开发环境可以用项目自带的 Compose 配置重新构建镜像。

## 发布验证

1. 从通过 `make verify` 的集成提交生成定制产物和 SHA-256。
2. 记录定制版本、上游 tag 和 SHA、定制提交、构建时间、工具链、依赖锁文件和迁移版本。
3. 在 Staging 备份数据库和配置，验证安装、健康检查、升级及回滚。需要时用备份还原与旧二进制兼容的数据。
4. 经用户批准后部署到生产，执行健康检查。保留可恢复的版本、数据库和配置备份。

在 WSL 中运行 `bash deploy/test/custom-release.sh`，使用离线容器检查安装、更新、缺源、缺包和校验失败。定制包实际发布后，可用 `XUI_RELEASE_REPOSITORY=owner/repo bash deploy/test/smoke-noninteractive.sh <tag>` 回验已发布的产物。
