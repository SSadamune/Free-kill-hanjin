# 新月杀 · 国战的平行时空

这里提供紫乔汉晋扩展的玩家安装文件。开发进度和[问题反馈](https://github.com/SSadamune/Free-kill-hanjin/issues)由[开发仓](https://github.com/SSadamune/Free-kill-hanjin)维护。

## 安装与更新

使用新月杀 v0.5.28，先安装[公共函数库 utility](https://gitee.com/qsgs-fans/utility)和[国战 hegemony](https://gitee.com/qsgs-fans/hegemony)。可以直接使用内置核心，也支持启用外置 freekill-core。

- **游戏内安装**　在扩展管理中使用 `https://github.com/SSadamune/ziqiao_hanjin.git`。以后通过游戏内更新获取公开版本。
- **手动安装**　在 [Releases](https://github.com/SSadamune/ziqiao_hanjin/releases) 下载 `ziqiao_hanjin-v*.zip` 附件，关闭游戏，解压到 `packages/`，确认有 `packages/ziqiao_hanjin/init.lua`。GitHub 自动生成的源码压缩包会多一层带版本号的目录，请选专用附件。
- **从手动安装切换或手动升级**　先关闭游戏，将旧汉晋目录备份并移到 `packages/` 之外。直接在已有目录上克隆失败可能导致该目录被删除。

重启游戏后，在模式选择中查找「汉晋大合集」。服务器同步请使用本仓库地址及对应版本 `release-manifest.json` 中的 `distribution_commit`。
