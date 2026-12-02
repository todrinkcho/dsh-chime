# @todrink/dsh-chime

[![ci](https://github.com/todrinkcho/dsh-chime/actions/workflows/ci.yml/badge.svg)](https://github.com/todrinkcho/dsh-chime/actions/workflows/ci.yml)
[![npm](https://img.shields.io/npm/v/@todrink/dsh-chime.svg)](https://www.npmjs.com/package/@todrink/dsh-chime)

给 DeepSeek Harness 加一层「跑完了叫我」：任务跑完响一声；Windows 还会在任务栏按钮上留一个彩色圆点，直到你看过为止。macOS 只有声音，没有角标。

| 时机 | 声音 | Windows 任务栏按钮 | macOS |
| --- | --- | --- | --- |
| 一轮任务跑完，并且没有别的 agent 还在跑 | 一声「叮」 | 绿色圆点 | 只有声音 |
| agent 弹问题 / 审批，等你回答 | 两声「叮咚」 | 黄色圆点 | 只有声音 |
| 你把窗口切到前台（= 已读） | — | 圆点消失；问题若还没答，切走后黄点会再出现 | — |

圆点是 Windows 的**任务栏按钮叠加图标**（`ITaskbarList3::SetOverlayIcon`）。Windows 11 把它画在按钮图标的右上角，所以看起来像一个「绿色消息泡」；位置由 Explorer 决定，应用无法微调。Windows 没有「未读数」这类 API，所以它是圆点而不是数字。

IM 机器人（微信 / 飞书 / 钉钉等，经 dsh-im 接入）发起的回复**不提醒**：否则机器人在群里一直回，你的电脑就一直响。桌面窗口里发起的任务，或被目标轮次 / 子代理 / 后台任务唤醒的那一轮，照常提醒。

平台支持：**Windows 桌面端**有声音和任务栏角标；**macOS** 只有声音，没有 Dock 角标；用浏览器打开 `dsh web` 时声音照旧会响，但没有按钮可打角标。

## macOS

已在 macOS 26.4（Apple Silicon，arm64）+ DSH 0.2.2-rc.5 实机验证。

- 只有声音：`assets/done.wav` / `assets/ask.wav` 由 `/usr/bin/afplay` 播放。
- 不做 Dock 角标。Host 半边拿不到 Electron 的 `app` 对象，用 `osascript` 改的也不是应用真正的 Dock 角标，所以宁可明确不做，也不假装能做。
- macOS 助手是 `helper/chime-macos.sh`：读同一份 JSON 命令文件，宿主进程退出它就退出，不会留孤儿进程。声音在后台播放，1.5 秒的提示音不会卡住轮询；两段提示音会排队，不会叠加，也不会互相覆盖。
- `processName` 只在 Windows 生效，macOS 忽略。

## 安装

要求：Windows 10/11 或 macOS + DeepSeek Harness 桌面端；Node 18+（随 DSH 安装）。无需管理员权限、无需构建、无第三方依赖。

**用 npm**（不用下载）：侧栏进 **插件**，点右上 **添加插件**，在包名输入框里填 `@todrink/dsh-chime`（可带版本，如 `@todrink/dsh-chime@1.0.0`），再点 **安装**。也可以让 agent 用 `plugin_manager` 的 `install_bundle`、target 填同一个名字。新版本到 npmmirror 这类镜像要几分钟；如果提示找不到包，在对话框的 **Registry** 里改选官方 npm 源再试。

**用 Release 的 zip**：到 [Releases](https://github.com/todrinkcho/dsh-chime/releases/latest) 下载 `dsh-chime-1.0.4.zip` 解压（里面就是一个 `@todrink/dsh-chime/` 目录），然后把这个目录当 bundle 装上：

- **界面**：**插件** → **添加插件**，选中该目录；
- **让 agent 装**：用 `plugin_manager` 的 `install_bundle`，target 填该目录的绝对路径。

**用 git**：`git clone https://github.com/todrinkcho/dsh-chime.git`，然后按上面两种方式之一装。

到 **插件** 里确认「任务完成提醒与消息泡」这一行已启用，然后发一轮任务、切到别的窗口：Windows 能看到绿点，macOS 会响一声。这是一个只有 Host 半边的 bundle，没有 Client 半边（`dsh.bundle.patch` 指向 `cordis.patch.yml`）。

## 配置

改 `cordis.patch.yml` 的 `config`（在插件管理面板里改也行）：

| 键 | 默认 | 说明 |
| --- | --- | --- |
| `enabled` | `true` | 总开关 |
| `chimeOnDone` | `true` | 完成时是否响 |
| `chimeOnAsk` | `true` | 需要你回答时是否响 |
| `watchApprovals` | `true` | 审批弹窗是否也算「需要你回答」 |
| `ignoreImTurns` | `true` | IM 机器人发起的那一轮跑完时不提醒（不响、不亮绿点） |
| `imRpcIdPrefixes` | 见下 | 判定「来自 IM」的 rpcId 前缀，默认覆盖 dsh-im 全部渠道 |
| `quietMs` | `900` | 最后一个 agent 空闲后等多久再判定「跑完」，避免连续工具调用误报 |
| `processName` | `DeepSeek Harness` | 要打角标的窗口进程名（仅 Windows）。改了安装目录名才需要动 |
| `helperPollMs` | `350` | 助手轮询间隔（毫秒），越小越跟手、越费电 |
| `debug` | `true` | 是否写下面的日志 |

`imRpcIdPrefixes` 默认：`feishu`、`weixin`、`dingtalk`、`wecomapp`、`wecom`、`qq`、`slack`、`telegram`、`discord`、`whatsapp`、`imessage`、`matrix`、`email`、`office`、`im`。桌面窗口发起的 prompt 用裸 UUID，不带渠道前缀，所以不会被误判。

## 日志

都在 `$DSH_HOME/cache/task-chime-badge/`（默认：Windows 为 `%USERPROFILE%\.dsh\cache\task-chime-badge\`，macOS 为 `~/.dsh/cache/task-chime-badge/`），超过 256 KB 自动清空：

- `plugin.log`：Host 侧判断过程（哪个 agent 开始/结束、什么时候判定「跑完」、命令序号）；
- `helper.log`：Windows 助手侧实际动作（找到哪个窗口、打了什么角标、声音是否播放成功、焦点变化）。macOS 助手是一个小 shell 脚本，不单独写日志。

把 `debug` 改成 `false` 就不再写。

## 实现方式

- `index.js`（Host 半边）监听四个接口：
  - `agent/status` 收集所有 running 的 agent，最后一个转 idle 且静默 `quietMs` 后判定「这一轮跑完了」；
  - `session/event` 跟 `turn/start` / `user/message` / `turn/end`，记下这一轮里每条真实 prompt 的 `source.rpcId`，于是「整轮都来自 IM」时能跳过提醒；轮次里没有 prompt（目标轮次、子代理、后台任务唤醒）照常提醒；
  - `user-questions/request` / `approval/request` 在 `next()` 前后包一层：Windows 进入等待亮黄点、答完/取消后清掉；macOS 播放提问提示音。
- 每次状态变化只写一个 JSON 命令文件 `$DSH_HOME/cache/task-chime-badge/command.json`（默认 `~/.dsh/cache/...`），带时间戳递增的 `seq`，先写临时文件再改名，读者不会读到半截。
- `helper/taskbar-helper.ps1`（Windows）是一个隐藏的常驻 PowerShell 进程：轮询命令文件，用 COM 接口 `ITaskbarList3` 打叠加图标，用 `winmm!PlaySound` 播 WAV，并监视前台窗口；宿主进程一消失它自己退出。没有 socket、不联网、不要管理员权限、不动系统提示音。
- `helper/chime-macos.sh`（macOS）轮询同一份命令文件，用 `/usr/bin/afplay` 播放对应的 WAV；播放走后台，轮询不停，两段提示音会排队；宿主进程一消失它就退出。没有角标、不联网、不动系统声音设置。
- 两个声音是合成出来的 WAV（`assets/done.wav`、`assets/ask.wav`），所以既不依赖也不修改你的系统声音方案。

## 限制

- Windows 任务栏角标只在桌面端有效。`ITaskbarList3` 需要真实的任务栏按钮，浏览器标签页没有。
- macOS 只有声音，没有 Dock 角标；见上面的 macOS 小节。
- 是叠加圆点，不是未读数——Windows 没有任务栏角标计数 API。
- 窗口在前台时不显示圆点（等于已读），但声音照响。想「看到」圆点，请在任务跑着的时候切到别的窗口。
- 有全屏应用（浏览器按 F11、游戏）时整个任务栏被盖住，圆点看不见；退出全屏即恢复。
- 角标只打在任务栏按钮上：窗口缩进托盘、或任务栏被隐藏时，没有按钮可打。
- Explorer 重启能自愈（COM 对象失败后重建）；但宿主重启后才会换掉旧的助手进程。

## 排障

| 现象 | 先看 |
| --- | --- |
| 没声音也没圆点 | `plugin.log`：这一轮有没有被判定为「跑完」？`enabled` 是不是 true？ |
| macOS 没声音 | 看 `plugin.log`；用 `/usr/bin/afplay assets/done.wav` 确认音频路径；用 `pgrep -fl chime-macos` 确认助手在跑 |
| 有声音但一直没有圆点（Windows） | `helper.log` 里有没有 `no taskbar window`：窗口是否缩进了托盘、任务栏是否被隐藏、`processName` 是否对 |
| 一轮响两次 | 装了两份插件，两个助手都在跑 |
| 完全没日志 | 插件没激活：看 **插件** 里的那一行，然后重启应用 |

## 卸载

在 **插件** 里停用或删除这个 bundle。助手会随宿主进程一起退出，除了 `$DSH_HOME/cache/task-chime-badge/` 下的日志（默认 `~/.dsh/cache/...`，可以直接删）不留任何东西。

## 许可

[MIT](LICENSE)
