# PetDFY Menu Plus — GitHub Actions 云端编译

大肥鱼（PetDFY）桌宠的功能菜单扩展 tweak。本仓库用 **GitHub Actions 的 macOS 虚拟机**编译出 rootless `.deb`，本地不需要 Mac / Xcode。

## 仓库结构（根目录平铺）

```
.
├── .github/
│   └── workflows/
│       └── build.yml          # Actions 构建流程（macos-latest + theos）
├── Makefile                   # rootless 打包配置
├── control                    # 包名 / 版本 / 依赖
├── PetDFYMenuPlus.plist       # 注入 filter（SpringBoard）
├── Tweak.xm                   # 长按桌宠弹偏好菜单（声音/配色/自主活动/手势/大小/主题/显隐/清历史）
└── class-dump-clean.json      # 本体类名/方法清单（参考）
```

## 一、推送到 GitHub

1. 在 GitHub 仓库（`majiqian5/Maji`）网页端把上述文件上传到**根目录**，覆盖旧文件。
2. 保存后 Actions 会自动触发；也可在 Actions 页手动 `Run workflow`。

## 二、等待 Actions 构建

- 仓库页 → **Actions** 标签 → 看 `Build PetDFY Menu Plus` 运行状态（绿勾即成功）。
- 进入运行记录，底部 **Artifacts** 里下载 `PetDFYMenuPlus-deb`，解压得到 `.deb`。

## 三、装到手机（无根 nathanlr / ElleKit 1.2）

```bash
# 传到手机后用 dpkg 安装（最稳，绕过 Sileo 依赖校验）
dpkg -i /路径/com.yourname.petdfymenoplus_0.2.0_iphoneos-arm64.deb

# 注销 SpringBoard 让注入生效
killall -9 SpringBoard
```

## 四、判断是否注入成功

扩展被注入后会在可写目录写标志文件：

- `/var/mobile/petdfy_mp_probe.txt`
- `/var/jb/var/mobile/petdfy_mp_probe.txt`

重启 SpringBoard 后用 Filza 查看：
- **文件存在**（含 `injected into SpringBoard 0.2.0`）→ dylib 已被 ElleKit 加载。
- 长按桌宠，应弹出「大肥鱼 菜单」；日志出现 `[gesture] 长按菜单手势已挂载到桌宠视图`。
- **文件不存在** → 仍被拒载，把 Actions 日志和设备 `dpkg -l | grep petdfy` 结果发回。

## 说明

- 打包方案：rootless，安装前缀 `/var/jb`，目标进程 `com.apple.springboard`。
- 依赖：`mobilesubstrate`、本体 `com.rein.petdfyvoice`（本体需先装好）。
- 长按桌宠弹出偏好切换菜单；读写优先走本体已坐实 ivar，兜底 CFPreferences。不 hook 本体内部 selector，不依赖本体按钮 identifier。
