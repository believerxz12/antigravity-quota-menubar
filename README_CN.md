# Antigravity Quota Bar

[English](./README.md) · **简体中文**

一款极轻量级的 macOS 原生顶部菜单栏实时配额监控小应用（纯 Swift + AppKit，零第三方依赖），用于实时显示 **Google Antigravity** 各模型组的 5 小时 / 每周剩余额度与重置倒计时，并且 **打开 Antigravity 时自动出现，关闭 Antigravity 时自动隐藏**。

---

## 核心特性

- **随 Antigravity 自动显隐**：基于 macOS 原生 `NSWorkspace` 事件监听 `com.google.antigravity` 启动与退出——关闭 Antigravity 后立即移除菜单栏图标并停止一切轮询（零 CPU / 零网络开销）。
- **100% 官方数据来源**：本地调用官方 `agy usage --json` CLI，无需开启 Electron 调试端口、不注入 Antigravity 窗口 DOM、不消耗额外 Token，不怕官方更新界面导致失效。
- **原生轻量体验（约 230 KB）**：纯 Swift + AppKit（`LSUIElement`，不占 Dock 栏），Retina 矢量进度圆环，自动适配深色/浅色模式，点击展开原生毛玻璃进度条卡片与重置倒计时。
- **可自定义**：
  - **菜单栏样式**：`5h + 每周双显`（默认：双圆环 + `5h 93.6% · 7d 96.6%`）、`全组双显`（`G 93.6/96.6% · C 100/100%`）、`极简单数`、`仅显示双圆环图标`（外环 5 小时，内环每周）
  - **自动刷新频率**：`每 30 秒`、`每 60 秒`（默认）、`每 2 分钟`、`仅手动刷新`
  - **登录自启**：下拉菜单一键开关 LaunchAgent

---

## 环境要求

- **macOS 13.0+**（Apple Silicon / Intel 均支持）
- **Google Antigravity 桌面端**（`com.google.antigravity`）
- **官方 Antigravity CLI（`agy`）**：
  ```bash
  curl -fsSL https://antigravity.google/cli/install.sh | bash
  ```
- **Xcode Command Line Tools**（源码编译时需要）：
  ```bash
  xcode-select --install
  ```

---

## 一键编译安装

```bash
git clone https://github.com/believerxz12/antigravity-quota-menubar.git
cd antigravity-quota-menubar
./install.sh
```

脚本会自动完成编译、本地签名、安装至 `~/Applications/AntigravityQuotaBar.app`、注册用户级 LaunchAgent 并立即启动。打开 Antigravity 后即可在屏幕顶部菜单栏看到实时额度小图标。

---

## 一键卸载

```bash
./uninstall.sh
```

或手动执行：

```bash
launchctl bootout "gui/$(id -u)" ~/Library/LaunchAgents/com.local.antigravity-quota-bar.plist 2>/dev/null || true
rm -f ~/Library/LaunchAgents/com.local.antigravity-quota-bar.plist
rm -rf ~/Applications/AntigravityQuotaBar.app
```

---

## 隐私与安全

- 零第三方库依赖（仅使用 macOS 自带 Swift / AppKit / Foundation）。
- 所有配额数据直接由本机已登录的官方 `agy` CLI 读取，不上传任何数据、不修改 `Antigravity.app` 本体。

---

## 开源协议

[MIT](./LICENSE)
