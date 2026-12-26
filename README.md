# SwitchHostsSwift

[SwitchHosts](https://github.com/oldj/SwitchHosts) 的 **Swift + AppKit 原生实现**，适配 **macOS Catalina (10.15) 及以上**。

原项目由 oldj 开发，基于 Apache-2.0 协议发布；本工程为功能对齐的原生重写版，同样遵循 Apache-2.0。
使用 qwen Go 构建，已成功在实体机上构建成功

## 功能

- **方案管理**：本地 / 远程 / 分组 / 文件夹四类 hosts 方案，树形列表，拖拽排序与移动
- **一键切换**：勾选方案即写入系统 `/etc/hosts`（弹出系统管理员授权框），自动刷新 DNS 缓存
- **系统 hosts 保护**：`/etc/hosts` 中你自己维护的内容原样保留，本应用管理的内容用注释标记包裹：
  `# >>>> SwitchHostsSwift Begin >>>>` … `# <<<< SwitchHostsSwift End <<<<`
- **远程方案**：URL 订阅，自动刷新（1 分钟 / 1 小时 / 24 小时 / 7 天），启用中内容变化自动重新应用
- **分组**：组合多个方案的内容；**文件夹**：单选 / 多选 / 跟随全局三种选择模式
- **编辑器**：hosts 语法高亮（注释 / IP / 域名）、查找替换（⌘F / ⌥⌘F）、自动保存
- **菜单栏托盘**：不开主窗口也能快速切换方案
- **历史记录**：每次成功应用自动快照（最多 100 条），可一键恢复
- **回收站**：删除的方案可恢复、可彻底删除
- **导入导出**：兼容原版 SwitchHosts 的 JSON 备份格式；支持导入 / 导出纯 hosts 文本
- **偏好设置**：顶层单选 / 多选、浅色 / 深色 / 跟随系统、登录时启动、隐藏 Dock 图标
- **中英双语**：跟随系统语言

## 环境要求

- macOS 10.15 (Catalina) 及以上
- 构建：Xcode 11 及以上（Swift 5.1+；新版 Xcode 亦可直接打开）

## 构建与运行

方式一（Xcode）：

1. 打开 `SwitchHostsSwift.xcodeproj`
2. 选择 scheme `SwitchHostsSwift`，⌘R 运行

方式二（命令行）：

```bash
xcodebuild -project SwitchHostsSwift.xcodeproj -scheme SwitchHostsSwift -configuration Release build
# 产物在 DerivedData 中；也可加 -derivedDataPath ./build 指定输出目录：
xcodebuild -project SwitchHostsSwift.xcodeproj -scheme SwitchHostsSwift -configuration Release -derivedDataPath ./build build
open ./build/Build/Products/Release/SwitchHostsSwift.app
```

工程默认使用 ad-hoc 签名（`CODE_SIGN_IDENTITY = "-"`），本地运行无需开发者账号。如需分发，请在 Xcode 中改为你自己的签名配置。

> 新增 / 删除 Swift 源文件后，运行 `python3 scripts/gen_pbxproj.py` 重新生成工程文件。

## 权限说明

- **写入 /etc/hosts**：通过 macOS 标准的 `osascript` 管理员授权弹框完成（输入开机密码或 Touch ID），不安装任何特权守护进程。
- **登录时启动**：通过「系统事件 (System Events)」管理登录项，首次开启时系统会弹出自动化权限请求，请点允许。若拒绝过，可在「系统偏好设置 → 安全性与隐私 → 隐私 → 自动化」中重新勾选。
- 应用未开启沙箱（写入 `/etc/hosts` 需要），数据只存放在本机。

## 数据位置

```
~/Library/Application Support/SwitchHostsSwift/
├── list.json        方案树
├── contents/<id>.txt 每个方案的内容
├── history.json     历史快照
├── trash.json       回收站
└── prefs.json       偏好设置
```

## 与原版的差异

- 提权方式：原版使用特权 helper / 系统授权，本版用 osascript 授权弹框，更轻量。
- 历史恢复只还原系统 hosts 的托管内容，不回滚方案的勾选状态。
- 未实现原版的本地 HTTP API、Alfred workflow、远程域名解析订阅等扩展功能。
- 数据目录独立（SwitchHostsSwift），不会读写原版 SwitchHosts 的数据；可通过「导入备份」迁移。

## 已知限制

本工程在 Linux 环境编写，已做静态语法校验与逐文件自查，但**未经过 Xcode 实际编译**。如构建报错，把错误信息发回来即可修复。

## 目录结构

```
SwitchHostsSwift/
├── App/        入口、AppDelegate、主菜单
├── Models/     HostsItem 数据模型（对齐原版 data.d.ts）、偏好/历史/回收站条目
├── Services/   存储、渲染、系统写入、远程刷新、历史、导入导出、登录项、本地化
└── UI/         主窗口、方案树、编辑器、属性表单、偏好、历史、回收站、托盘
```
