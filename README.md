<p align="center">
  <img src="site/assets/icon.png" width="96" height="96" alt="PaperTab 图标">
</p>

<h1 align="center">PaperTab</h1>

<p align="center"><strong>轻量原生 macOS 侧边待办，让今天与明天各有一页。</strong></p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13.0%2B-111111?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 13.0+">
  <img src="https://img.shields.io/badge/Arch-Apple%20Silicon%20%26%20Intel-f2c744?style=for-the-badge" alt="支持 Apple Silicon 与 Intel">
  <img src="https://img.shields.io/badge/Swift-Native%20AppKit-f05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 与原生 AppKit">
  <a href="https://github.com/Masked-knight02/PaperTab/releases/latest"><img src="https://img.shields.io/github/v/release/Masked-knight02/PaperTab?style=for-the-badge&label=release&color=f2c744" alt="最新发布版本"></a>
</p>

<p align="center">
  <a href="https://papertab-8h5.pages.dev/">下载页面</a> ·
  <a href="https://github.com/Masked-knight02/PaperTab/releases/latest">获取 macOS 版</a> ·
  <a href="#使用">使用说明</a>
</p>

PaperTab 是一款贴在屏幕边缘的 macOS 桌面待办。米色纸面、手写任务、猫咪头像和斜体 **Masterpiece** 落款，让每天的清单像一张随手可取的便笺。点击 **Today** 处理今天的事，在 **Tomorrow** 写下明天的计划，完成后收回侧边。

## 26 秒，认识 PaperTab

[![点击观看 PaperTab 宣传片](site/assets/papertab-film-poster.jpg)](https://papertab-8h5.pages.dev/#film-title)

从写下待办、加星高亮到勾选完成，再看看 Tomorrow 的计划如何进入 Today。

[▶ 在线播放宣传片](https://papertab-8h5.pages.dev/#film-title) · [打开 MP4 原片](https://papertab-8h5.pages.dev/assets/papertab-film.mp4?v=2)

## 功能

| 功能 | 使用体验 |
| --- | --- |
| 今天与明天 | Today 管理当前任务，Tomorrow 提前安排明天，到日期后计划会移入 Today。 |
| 屏幕边缘停靠 | 纸页可以停靠在左侧或右侧，点击标签即可展开。 |
| 随手收起 | 点击纸页空白或纸页外收起，纸页外的点击会照常传递给原窗口。 |
| 自由调整位置 | 拖动纸页可切换停靠侧，收起时按住标签上下拖动，松手后记住位置。 |
| 任务整理 | 添加、编辑、加星、拖动排序，也能将未完成任务拖到另一页。 |
| 完成进度 | 圆点进度与百分比随勾选更新，已完成任务集中在 Done 分区。 |
| 中英文手写 | 中文使用喜脉喜欢体，英文使用 Reenie Beanie，支持混排。 |
| 本地保存 | 待办、停靠侧与标签位置保存在本机 JSON 文件中，可备份和导入。 |

<details>
<summary>查看 Today 界面</summary>

<p align="center">
  <img src="site/assets/papertab.jpg" width="322" alt="Today 纸页，包含猫咪头像、进度圆点、手写待办与 Done 分区">
</p>

</details>

## 下载与安装

需要 **macOS 13 或更新版本**，通用版支持 **Apple Silicon 和 Intel**。1.0.0 版本的 ZIP 安装包约 **6.7 MB**。

1. 前往下载页或 GitHub Releases 获取 ZIP。
2. 解压，将 `PaperTab.app` 拖入「应用程序」。
3. 打开应用，点击屏幕边缘的 Today 标签开始使用。

当前发布版使用本地临时签名。首次启动如果被 macOS 阻止，请在确认下载来源可信后，前往「系统设置」→「隐私与安全性」，点击「仍要打开」。

[下载页面](https://papertab-8h5.pages.dev/) · [GitHub Releases](https://github.com/Masked-knight02/PaperTab/releases/latest)

## 使用

| 操作 | 方法 |
| --- | --- |
| 展开或收起 | 点击 **Today** 标签。鼠标悬停时标签会向外伸出一点。 |
| 打开明日计划 | 点击 **Tomorrow** 标签。Tomorrow 标签比 Today 略小。 |
| 新建任务 | 点输入框或 `+`，输入后按回车添加。 |
| 编辑文字 | 点击任务文字，修改后按回车确认。 |
| 完成或恢复任务 | 点击任务前的圆圈。 |
| 加星或删除 | 鼠标移到任务上，点击星标或删除按钮。 |
| 调整任务顺序 | 拖动任务前面的编号。 |
| 跨页安排 | 将未完成任务拖到另一页。 |
| 清理已完成任务 | 点击 **Clear**，清空当前页 Done 分区。 |
| 左右停靠 | 按住页眉或纸页空白处左右拖动，松手后吸附到对应屏幕边缘。也可拖动标签，或通过菜单栏切换。 |
| 上下移动标签 | 收起纸页后，按住任一标签上下拖动，两个标签一起移动，位置限制在屏幕范围内。 |
| 退出应用 | 点击菜单栏图标，选择 **Quit PaperTab**。 |

首次启动提供几条示例待办。原版 Today 的任务需要另行导入 JSON。

## 数据与备份

应用离线运行，待办和侧栏位置保存在以下文件。

```text
~/Library/Application Support/PaperTab/Notebook.json
```

复制该文件即可备份。从菜单栏选择 **Import Notebook…** 可以恢复 JSON 清单，导入会替换当前清单。

## 从源码构建

需要 Xcode Command Line Tools。构建脚本默认生成同时包含 Apple Silicon 和 Intel 的通用版应用。

```sh
git clone https://github.com/Masked-knight02/PaperTab.git
cd PaperTab
xcode-select --install  # 已安装可跳过
./scripts/build.sh
open build/PaperTab.app
```

只构建当前 Mac 的架构时，可以使用以下命令。

```sh
./scripts/build.sh "$(uname -m)"
```

构建脚本会打包头像、字体与应用图标，并进行本地临时签名。生成的应用位于 `build/PaperTab.app`。

## 技术选型

使用 **Swift + AppKit** 构建原生窗口与输入控件，通过 **Core Text** 绘制手写任务，用 `Codable` 读写本地 JSON。构建无需安装第三方运行时或依赖包。

浮动面板只覆盖纸页和标签所在区域。收起后停用全局鼠标监听并暂停头像浮动动画，时钟每分钟更新一次，减少后台唤醒。

技术参考见 Apple 的事件监听文档。[AppKit 事件监听](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/EventOverview/MonitoringEvents/MonitoringEvents.html)

## 下载页部署

`site/` 是 Cloudflare Pages 的静态下载页，包含宣传片、封面与界面预览，安装包从 GitHub Releases 下载。

本项目已创建 Pages 项目 `papertab`，更新网页后运行以下命令重新部署。

```sh
wrangler pages deploy site --project-name papertab --branch main
```

首次在新电脑使用 Wrangler 时，先登录授权。

```sh
wrangler login --device --scopes account:read user:read pages:write
```

发布新版本时，更新 `site/index.html` 中的下载链接、版本号和文件大小。

## 设计与字体

头像来自项目内的 `img/头像.JPG`。应用图标上，米色纸页印着 **PaperTab**，第一条待办写着「出去旅游吧」。图标由 `scripts/make-icon.swift` 绘制。修改后运行以下命令可重新生成 `Resources/AppIcon.icns`，然后重新构建应用。

```sh
swift scripts/make-icon.swift
./scripts/build.sh
```

界面参考 1102house 的 Today。[Today 原作](https://1102houseclub.com/a/downloads/-/96c9d84297fea25a/ffad8b92e0e8a077)

待办里的中文使用喜脉喜欢体，英文使用 Reenie Beanie。两个字体随应用分发，均采用 SIL Open Font License。[喜脉喜欢体授权](Resources/FontQu-Smile-OFL.txt) · [Reenie Beanie 授权](Resources/ReenieBeanie-OFL.txt)
