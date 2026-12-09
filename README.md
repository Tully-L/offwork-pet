# OffworkPet 下班倒计时桌宠：Mac 桌面角落的奶黄麻薯团子，告诉你还有多久下班、今天摸了多少鱼

<p align="center"><img src="docs/demo.gif" width="320"> <img src="docs/cover.png" width="320"></p>

macOS 桌面右下角的透明悬浮桌宠：按一天的时间段切换 8 种状态（上午、午饭、犯困、回血、倒计时、下班、加班、摸鱼），头顶气泡显示下班倒计时、今日摸鱼指数和打工人台词；菜单栏可改上下班时间、桌宠大小（大/中/小）、锁定位置（鼠标点穿）、开演示模式。

## 下载即用

到 [Releases](https://github.com/Tully-L/offwork-pet/releases) 下载 `OffworkPet.zip`，解压后把 `OffworkPet.app` 拖进「应用程序」。

App 没有 Apple 开发者签名，第一次打开会提示「无法验证开发者」，在终端执行一次再打开即可：

```bash
xattr -cr /Applications/OffworkPet.app
```

## 环境

macOS 13+，Swift 6（只装 CommandLineTools 即可，不需要 Xcode）。

## 构建

```bash
./scripts/build_app.sh          # release 编译（Apple 芯片 + Intel 通用）→ dist/OffworkPet.app（含 Info.plist、图片、ad-hoc 签名）；加 --zip 同时打包 dist/OffworkPet.zip
open dist/OffworkPet.app
```

## 调试运行

```bash
swift run OffworkPet            # 在仓库根目录跑，图片回退读 Resources/
```

## 演示模式（录视频用）

- 菜单栏时钟图标 → 「演示模式（60 倍速）」。
- 或启动时带环境变量：

```bash
OFFWORK_DEMO=1 ./dist/OffworkPet.app/Contents/MacOS/OffworkPet
OFFWORK_DEMO=1 OFFWORK_FAKE_NOW=17:29:50 ./dist/OffworkPet.app/Contents/MacOS/OffworkPet
```

演示时虚拟时间从 17:25:00（或 `OFFWORK_FAKE_NOW`）按 60 倍速走，倒计时窗口缩为 3 分钟，几秒内能看到 revive → countdown → offwork，再过约 15 秒进入 overtime（演示按「人在用电脑」处理）；摸鱼指数用 38%~45% 的演示值；周末自动按周五演示。

### 状态巡游（录视频用）

```bash
OFFWORK_DEMO_TOUR=1 ./dist/OffworkPet.app/Contents/MacOS/OffworkPet
```

每 4 秒切一个状态，按 morning → lunch → sleepy → revive → slacking → countdown → offwork → overtime 循环；每个状态用它的典型虚拟时间（如 countdown 固定从剩 18 分钟开始走），倒计时和台词里的分钟数跟着变。巡游中进入 offwork 的通知只发一次。

## 测试

CLT 没有 XCTest / Swift Testing 模块，`swift test` 不可用，测试是一个可执行 target（自写断言，失败退出码 1）：

```bash
swift run OffworkCoreTests      # 输出 "OffworkCoreTests: N passed, 0 failed"
```

## 结构

- `Sources/OffworkCore`：纯逻辑（状态判定、倒计时、摸鱼统计与落盘、台词、配置解析、演示时钟），可注入 now / calendar，不依赖 AppKit。
- `Sources/OffworkPet`：AppKit 界面（NSPanel 悬浮窗、气泡、呼吸动画、菜单栏、通知、摸鱼采样）。
- `Sources/OffworkCoreTests`：核心逻辑测试。
- `Resources/pet_<状态>.png`：8 张宠物图（morning / lunch / sleepy / revive / countdown / offwork / overtime / slacking），透明底，形象由即梦 AI 生成。想换成自己的角色，替换同名图片后重新构建即可；代码只按文件名加载，按图片实际宽高比缩放、底部对齐，不要求正方形。

## 规则说明

- 状态（默认上班 09:00、下班 17:30）：

| 状态 | 时间 | 示例台词 |
|---|---|---|
| morning | 上班前 ~ 午饭开始（11:30） | 人在工位，魂在被窝 |
| lunch | 午饭开始 ~ 午饭结束（13:30） | 干饭不积极，思想有问题 |
| sleepy | 午饭结束 ~ 犯困结束（16:00） | 我没睡，我在思考 |
| revive | 犯困结束 ~ 下班前 30 分钟 | 再撑一下，胜利在望 |
| countdown | 下班前 30 分钟 ~ 下班 | 最后 {剩余分钟} 分钟，谁也别叫我 |
| offwork | 下班后 15 分钟内，或下班后键鼠空闲满 3 分钟；周末（显示「今天不上班」） | 下班！别找我！ |
| overtime | 下班超过 15 分钟且 3 分钟内有键鼠操作 | 我是谁，我在哪 |
| slacking | 上班时段内前台是摸鱼 App，优先于时间状态，但不覆盖 offwork / overtime | 摸鱼中，勿扰 |

- 每个状态至少 5 句台词，每分钟轮换一句。
- 改下班时间后 revive / countdown 跟着变。午饭、犯困分界配置重叠或倒挂时按时间顺序截断（倒计时窗口优先），不会崩溃，比如下班 16:00 时 revive 直接被挤掉。
- 系统通知只在运行中进入 offwork 那一刻发一次（启动即 offwork、加班后离开电脑都不发）。
- 锁定位置（鼠标点穿）：菜单开启后桌宠不接收鼠标，点击直接落到下面的窗口；关闭后可拖动。
- 摸鱼指数：上班时段内每秒采样，前台是摸鱼 App（微信、小红书、QQ、哔哩哔哩、网易云音乐、QQ音乐、抖音、Steam 等）或键鼠空闲超过 180 秒算摸鱼；指数 = 摸鱼秒数 / 已采样秒数。不需要任何系统权限。
- 统计存在 `~/Library/Application Support/OffworkPet/stats-YYYY-MM-DD.json`，重启接着算，跨天自动换新文件。
- 桌宠大小：菜单「大小」可切 大（280x272）/ 中（200x186，默认）/ 小（150x108，气泡只显示倒计时），切换时右下角原地缩放。
- 设置存 UserDefaults（`startTime` / `offTime` / `clickThrough` / `petSize`，菜单可改）。午饭开始、午饭结束、犯困结束没做菜单，可用命令改（值为 HH:MM）：

```bash
defaults write com.tully.offworkpet lunchStart 12:00
defaults write com.tully.offworkpet lunchEnd 13:00
defaults write com.tully.offworkpet sleepyEnd 15:30
```

## 协议

[MIT](LICENSE)
