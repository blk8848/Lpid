# Lpid

macOS 菜单栏端口与系统监控工具。点击状态栏图标弹出面板，查看监听端口、CPU/内存占用、网速。

## 功能

- **监听端口**：显示当前 TCP 监听端口及对应进程名，支持一键终止进程
- **系统资源**：实时 CPU 使用率、内存占用（含进度条）
- **网速监控**：实时上下行网速
- **状态栏摘要**：可在状态栏直接显示网速 / CPU / 磁盘空间，自由开关

## 截图

状态栏图标 → 点击弹出面板，面板包含端口列表、系统资源、网速等信息。

## 系统要求

- macOS 12 Monterey 及以上
- 不需要 Xcode，仅需 Command Line Tools（包含 `swiftc`）

## 编译 & 运行

```bash
# 编译打包为 .app
bash build.sh

# 运行
open Lpid.app

# 或直接编译不打包
swiftc -O -o .build/Lpid Sources/Lpid/*.swift -framework AppKit -framework Foundation
.build/Lpid
```

> 首次启动时 macOS 可能弹出权限提示（如访问网络、lsof），需手动允许。

## 项目结构

```
Lpid/
├── build.sh                     # 编译 & 打包脚本
├── Package.swift                # Swift Package 描述
├── Lpid.app/                    # 打包产物
│   └── Contents/
│       ├── Info.plist
│       ├── MacOS/Lpid
│       └── Resources/AppIcon.icns
├── Sources/Lpid/
│   ├── main.swift               # 入口
│   ├── AppDelegate.swift        # 状态栏、Popover、定时器、设置
│   ├── PopoverController.swift  # 面板 UI（端口卡片、资源行、按钮）
│   ├── PortMonitor.swift        # 通过 lsof 获取监听端口
│   └── SystemMonitor.swift      # CPU/内存/磁盘/网速采集
└── tools/
    └── GenerateIcon.swift       # 生成 AppIcon.icns
```

## 使用说明

- 点击菜单栏 **Lpid 图标** 展开/收起面板
- 端口列表中的 **🗑 按钮** 可终止对应进程
- ⚙ 状态栏显示 区域可开关状态栏上的网速 / CPU / 磁盘显示
- 点击底部 **刷新按钮** 手动刷新，底部 **✕ 按钮** 退出程序
- 数据每 2 秒自动刷新

## 许可证

MIT
