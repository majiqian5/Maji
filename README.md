# PetDFY Menu Plus — GitHub Actions 云端编译

大肥鱼（PetDFY）桌宠的功能菜单扩展 tweak。本仓库用 **GitHub Actions 的 macOS 虚拟机**编译出 rootless `.deb`，本地不需要 Mac / Xcode。

## 仓库结构

```
.
├── .github/
│   └── workflows/
│       └── build.yml          # Actions 构建流程（macos-latest + theos）
└── PetDFYMenuPlus/
    ├── Makefile               # rootless 打包配置
    ├── control                # 包名 / 版本 / 依赖
    ├── PetDFYMenuPlus.plist   # 注入 filter（SpringBoard）
    ├── Tweak.xm               # 扩展 hook 与动作分支
    └── class-dump-clean.json  # 本体类名/方法清单（参考）
```

## 一、推送到 GitHub

1. 在 GitHub 新建一个私有/公开仓库。
2. 把本目录所有文件 push 上去：

```bash
git init
git add .
git commit -m "PetDFY Menu Plus"
git branch -M main
git remote add origin <你的仓库地址>
git push -u origin main
```

## 二、等待 Actions 构建

- push 后自动触发 `.github/workflows/build.yml`。
- 仓库页 → **Actions** 标签 → 看 `Build PetDFY Menu Plus` 运行状态（绿勾即成功）。
- 进入运行记录，底部 **Artifacts** 里下载 `PetDFYMenuPlus-deb`，解压得到 `.deb`。

## 三、装到手机（无根 nathanlr / ElleKit）

```bash
# 传到手机后用 dpkg 安装（最稳，绕过 Sileo 依赖校验）
dpkg -i /路径/com.yourname.petdfymenoplus_0.0.5_iphoneos-arm64.deb

# 注销 SpringBoard 让注入生效
killall -9 SpringBoard
```

## 说明

- 打包方案：rootless，安装前缀 `/var/jb`，目标进程 `com.apple.springboard`。
- 依赖：`mobilesubstrate`、本体 `com.rein.petdfyvoice`（本体需先装好）。
- 扩展分支里的菜单动作标识（action 串）目前是占位，需在真机抓到本体按钮的真实 `accessibilityIdentifier` 后回填到 `Tweak.xm`。
