# PetDFY Rootless 路径垫片 — GitHub Actions 云端编译

为大肥鱼（PetDFY）v26 主内核提供 `jbroot / rootfs` 路径映射符号。原 h211 包自带的 `libpetdfyrootless.dylib` 是**纯 arm64**，在 arm64e 进程（SpringBoard / 设置）下被 dyld 直接拒载，导致主内核与设置面板都起不来。本垫片用 **GitHub Actions 的 macOS 虚拟机**编译出 **arm64 + arm64e 双切片**版本，本地不需要 Mac / Xcode。

## 仓库结构（根目录平铺）

```
.
├── .github/
│   └── workflows/
│       └── build.yml          # Actions 构建流程（macos-latest + theos）
├── Makefile                   # rootless 打包配置，ARCHS=arm64 arm64e
├── control                    # 包名 / 版本 / 依赖
└── shim.mm                    # jbroot / rootfs 路径映射实现
```

## 导出符号

| C++ mangled 符号            | C 链接别名 | 语义 |
| --------------------------- | ---------- | ---- |
| `__Z6jbrootP8NSString`      | `_jbroot`  | 已是 `/var/jb` 下路径则原样返回；否则在前面拼 `/var/jb` 前缀 |
| `__Z6rootfsP8NSString`      | `_rootfs`  | 原样返回路径 |

`install_name`：`/var/jb/usr/lib/libpetdfyrootless.dylib`，安装到 `/var/jb/usr/lib/`。

## 一、推送到 GitHub

1. 在 GitHub 仓库（`majiqian5/Maji`）网页端把上述文件上传到**根目录**，覆盖旧文件。
2. 保存后 Actions 自动触发；也可在 Actions 页手动 `Run workflow`。

## 二、等待 Actions 构建

- 仓库页 → **Actions** 标签 → 看 `Build PetDFY rootless shim` 运行状态（绿勾即成功）。
- 进入运行记录，底部 **Artifacts** 下载 `petdfyrootless-shim`，解压得到：
  - `packages/*.deb`：独立垫片安装包；
  - `.theos/obj/**/*.dylib`：双切片 `libpetdfyrootless.dylib`（用于解包进 h211 修复包替换原纯 arm64 垫片）。

## 三、校验产物（回传前可在 Actions 记录里核对）

- `lipo -info libpetdfyrootless.dylib` 应为 `arm64 arm64e`；
- `nm -g` 应能看到 `__Z6jbrootP8NSString`、`__Z6rootfsP8NSString`、`_jbroot`、`_rootfs` 四个导出。

## 备注

- 本机（Linux + clang 11.1.0）编出的 arm64e 切片链接期报 `incompatible arm64e ABI compiler`，ABI 不可靠，**不可直接装机**；必须以本仓库 CI 在 macOS 工具链下编出的产物为准。
