# PaperTab

PaperTab 是一款 macOS 桌面待办。纸页默认从屏幕左侧展开，保留 Today 的米色纸面、手写待办、圆点进度和 Done 分区，并换用猫咪头像和斜体 **Masterpiece** 落款。

## 构建与启动

前往 [PaperTab 下载页](https://papertab-8h5.pages.dev/) 获取 macOS 通用版 ZIP 和安装说明，也可以在 [GitHub Releases](https://github.com/Masked-knight02/PaperTab/releases/latest) 查看发布记录。

需要 macOS 13 或更新版本，以及 Xcode Command Line Tools。构建脚本默认生成同时包含 Apple Silicon 和 Intel 的 `PaperTab.app`。

```sh
xcode-select --install  # 已安装可跳过
./scripts/build.sh
open build/PaperTab.app
```

只需要当前 Mac 的架构时，可以运行 `./scripts/build.sh "$(uname -m)"`。开发构建使用本地临时签名。也可以把生成的 `.app` 拖到「应用程序」。

## 使用

- 点击屏幕边缘的 **Today** 标签展开或收起。鼠标悬停时标签会向外伸出一点。收起在侧面时，按住标签上下拖动可以沿屏幕边缘滑动，两个标签一起移动，松手后记住位置。点击纸页空白或纸页外也会收起，纸页外的点击会照常交给原来的窗口。
- 点输入框或 `+` 写任务，按回车添加。点击任务文字编辑，点击圆圈切换完成状态。把鼠标移到任务上，可加星或删除。**Clear** 会清空当前页的已完成任务。
- 拖动任务前面的编号可以排序。打开 **Tomorrow** 标签可计划明天，也能把未完成任务拖到另一页。到日期后，计划会进入 Today。
- 按住页眉或纸页空白处左右拖动，纸页会跟随鼠标，松手后吸附到对应的屏幕边缘。也可以拖动标签或从菜单栏切换停靠位置。

待办和侧栏位置保存在 `~/Library/Application Support/PaperTab/Notebook.json`。复制该文件即可备份，可通过菜单栏的 **Import Notebook…** 恢复。导入会替换当前清单。首次启动提供几条示例待办，原版 Today 的任务需要另行导入 JSON。

## 下载页部署

`site/` 是 Cloudflare Pages 的静态下载页，安装包从 GitHub Releases 下载。首次部署时，用 Wrangler 登录并创建 Pages 项目。

```sh
wrangler login --scopes account:read user:read pages:write
wrangler pages project create papertab --production-branch main
wrangler pages deploy site --project-name papertab --branch main
```

后续部署只需执行最后一行。发布新版本时，更新 `site/index.html` 中的下载链接、版本号和文件大小。

## 技术选型

使用 Swift 和 AppKit 构建原生窗口与输入控件，采用 Core Text 绘制手写任务，并用 `Codable` 保存本地 JSON。AppKit 的浮动面板只覆盖纸页和标签所在区域。收起后停用全局鼠标监听，时钟每分钟更新一次，减少后台唤醒。应用离线运行，构建无需安装第三方运行时或依赖包。

技术参考见 Apple 的 [AppKit 事件监听](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/EventOverview/MonitoringEvents/MonitoringEvents.html)与 Electron 的[进程模型](https://www.electronjs.org/docs/latest/tutorial/process-model)。

## 设计与字体

头像来自项目内的 `img/头像.JPG`。应用图标是一张微斜的米色纸页，侧边伸出一枚标签，由 `scripts/make-icon.swift` 用代码绘制。修改后运行 `swift scripts/make-icon.swift` 可重新生成 `Resources/AppIcon.icns`。界面参考 1102house 的 [Today](https://1102houseclub.com/a/downloads/-/96c9d84297fea25a/ffad8b92e0e8a077)。

待办里的中文使用喜脉喜欢体，英文使用 Reenie Beanie。两个字体均随应用分发，授权采用 SIL Open Font License。 [喜脉喜欢体授权](Resources/FontQu-Smile-OFL.txt) · [Reenie Beanie 授权](Resources/ReenieBeanie-OFL.txt)
