# 汉晋发行维护

[开发仓](https://github.com/SSadamune/Free-kill-hanjin)管理源码、PR、验收和版本标签。[发行仓](https://github.com/SSadamune/ziqiao_hanjin)的默认分支为 `master`。首次发行前只有筹备说明，勿在新月杀中安装。发行之后客户端更新会检出 `master`，服务器应使用发行仓的地址和提交哈希。背景见 [#146](https://github.com/SSadamune/Free-kill-hanjin/issues/146)。

## 日常预演

开发仓的 PR 和主线推送会执行 [Validate distribution](../../.github/workflows/validate-release.yml)。普通预演只读公开发行仓，在临时 Git 仓构造快照，校验文件名与内容。它不推送、不上传 ZIP、不读取发布凭据。工作流合入默认分支后，可用 Actions 的 Run workflow 手动生成七天有效的测试附件。

在干净工作区中执行以下命令可以验证本地打包与同步。最后一步需要网络读取发行仓，永远不要在本地设置正式工作流的环境变量来模拟发布。

```powershell
python -m unittest discover -s tests/python -p test_release.py
python scripts/verify_release.py
python scripts/publish_release.py
```

构建复用 `build_release.py`，预演产物在 `.dev/release/preview.zip`。脚本核对工作区与 HEAD、锁定依赖、包名、静态模块、资源清单、路径大小写及字节。GitHub 托管环境另用 Lua 5.4 检查运行脚本语法。只比较同一版本同一构建环境的摘要，本地 Git 换行设置和压缩库版本可能影响跨环境的 ZIP 摘要。

## 版本与权限

- `vX.Y.Z-beta.N` 和 `vX.Y.Z-rc.N` 仅生成七天有效的 Actions 测试附件，不更新服务器地址、发行仓和 Releases。公开仓库的工作流附件不适合保密联测。不要把测试版本推到发行仓的 `master`。
- `vX.Y.Z` 是递增的公开版本，三个数字不带多余的前导零。只有开发仓的新建稳定标签推送事件可触发 [Publish distribution](../../.github/workflows/publish-release.yml)。标签必须指向已经进入 `main` 的提交。普通分支、PR、手动预演均无发布步骤。
- 开发仓变量 `HANJIN_PUBLISH_ENABLED` 初始为 `false`。只有明确批准首次公开发行，且迁移和发行流程已合入主线、联测差异已核对、目标版本已验收，才将其改为 `true`。关闭时推送的标签不会因重新打开开关而自动发布。
- 开发仓环境 `hanjin-release` 只允许 `v*.*.*` 标签。创建发行标签限管理员。环境变量 `HANJIN_APP_CLIENT_ID` 与环境密钥 `HANJIN_APP_PRIVATE_KEY` 用于换取短期令牌。专用私有 GitHub App 只安装在发行仓，只需 Contents 读写及 GitHub 默认元数据读取权限。轮换时先生成新密钥并替换环境密钥，核验后撤销旧密钥。不要把密钥放进仓库、命令行参数、日志或普通构建环境。
- 发行仓禁止删除和强推 `master`、改写和删除版本标签。请勿手工编辑发行文件或添加开发目录。运行文件来自同一 ZIP，仓库另有[玩家说明](distribution-readme.md)。如已确定授权范围，发行仓根目录已有的 LICENSE 会保留。

## 获准公开发行后

1. 按[项目测试规范](testing.md)核对目标代码的验收记录，包含版本、依赖、测试结论及剩余限制。版本标签的 `Validation` 行记录证据，工作流检查其存在，维护者负责核对内容。不要写入私密信息。只读预演不能替代游戏验收。
2. 从开发仓对已验收的完整提交 SHA 创建附注标签。首行以 `feat: ` 或 `fix: ` 开头并写玩家能理解的摘要，空行后附 `Validation: ` 和对应的公开记录或说明。GitHub Release 会显示这段文字。使用 `git push origin refs/tags/<版本>` 单独推送该标签。不要批量推送标签。
3. 工作流串行校验来源，并在两个干净环境核对 ZIP 摘要。随后在发行仓用一次原子推送追加提交及同名标签。**此时游戏已经可以获取新版本**，无需等待 GitHub Release 发布。发行仓提交首行用于游戏内更新记录。
4. 工作流上传 `ziqiao_hanjin-vX.Y.Z.zip`、同名 `.sha256` 及 `release-manifest.json` 到 Release 草稿。上传后重新核对 Release ID、标题、正文、预发布标记和三份附件的服务器端摘要，仅按已核验的 ID 转为公开，随后回读确认。清单记录源码提交、发行提交、构建时间、依赖和 ZIP 摘要。服务器锁定 `distribution_commit`，不要使用 `source_commit`。
5. 在独立客户端验证公网安装、更新、服务器按哈希同步、旧版回退和再次更新。移走旧 ZIP 安装目录后再试游戏内克隆。不要在玩家现有安装上检验清理逻辑。

## 中断与回退

- 校验或原子推送失败时先查日志。仓库头已变化时核对版本顺序，禁止强推。如果尚未推送，修复环境问题后可重跑原任务。
- Git 已更新而附件未齐时，先暂停后续版本。重跑同一任务会验证标签、提交、源码和 ZIP，再续传缺失附件。现有附件摘要或说明冲突时停止，由维护者核查草稿。已公开版本不可被覆盖。
- [GitHub 上传返回 502](https://docs.github.com/en/rest/releases/assets#upload-a-release-asset) 可能留下空占位附件。脚本拒绝覆盖同名附件。维护者须先确认上传任务已结束，核对发行仓、版本标签和 Release ID，确认仍为草稿。仅可手动删除与待补传文件同名、`state=starter` 且 `size=0` 的占位附件，再重跑原任务。已上传但摘要冲突的附件须另行核查，不按占位附件清理。
- 服务器紧急回退可以指定历史发行提交。面向所有玩家的回退应在开发仓提交恢复改动，经验证后发布一个更高的修复版本。不能移动历史标签或倒退 `master`。
