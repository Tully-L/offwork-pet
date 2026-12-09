# OffworkPet 下班倒计时桌宠：Mac 桌面角落的仓鼠，告诉你还有多久下班、今天摸了多少鱼

macOS 桌面右下角的透明悬浮桌宠：头顶气泡显示下班倒计时、今日摸鱼指数和打工人台词；菜单栏可改上下班时间、开演示模式。

## 环境

macOS 13+，Swift 6（只装 CommandLineTools 即可，不需要 Xcode）。

## 构建

```bash
./scripts/build_app.sh          # release 编译 → dist/OffworkPet.app（含 Info.plist、图片、ad-hoc 签名）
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

演示时虚拟时间从 17:25:00（或 `OFFWORK_FAKE_NOW`）按 60 倍速走，「快下班」窗口缩为 3 分钟，几秒内能看到 working → soon → off；摸鱼指数用 38%~45% 的演示值；周末自动按周五演示。

## 测试

CLT 没有 XCTest / Swift Testing 模块，`swift test` 不可用，测试是一个可执行 target（自写断言，失败退出码 1）：

```bash
swift run OffworkCoreTests      # 输出 "OffworkCoreTests: N passed, 0 failed"
```

## 结构

- `Sources/OffworkCore`：纯逻辑（状态判定、倒计时、摸鱼统计与落盘、台词、配置解析、演示时钟），可注入 now / calendar，不依赖 AppKit。
- `Sources/OffworkPet`：AppKit 界面（NSPanel 悬浮窗、气泡、呼吸动画、菜单栏、通知、摸鱼采样）。
- `Sources/OffworkCoreTests`：核心逻辑测试。
- `Resources/pet_working.png` / `pet_soon.png` / `pet_off.png`：宠物图（目前是纯色占位方块，512x512 透明 PNG，替换同名文件后重新构建即可）。

## 规则说明

- 状态：working（上班中）、soon（下班前 30 分钟内）、off（到点后 / 周末）。运行中切到 off 时发一条系统通知。
- 摸鱼指数：上班时段内每秒采样，前台是摸鱼 App（微信、小红书、QQ、哔哩哔哩、网易云音乐、QQ音乐、抖音、Steam 等）或键鼠空闲超过 180 秒算摸鱼；指数 = 摸鱼秒数 / 已采样秒数。不需要任何系统权限。
- 统计存在 `~/Library/Application Support/OffworkPet/stats-YYYY-MM-DD.json`，重启接着算，跨天自动换新文件。
- 设置存 UserDefaults（`startTime` / `offTime`）。
