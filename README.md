# HotkeyClash（中文版）

找出 Mac 上互相冲突的键盘快捷键。基于 [Wunderlandmedia/HotkeyClash](https://github.com/Wunderlandmedia/HotkeyClash) 的开源菜单栏工具，本仓库提供简体中文界面，并补强了对 Option（Alt）+Space 等易漏扫快捷键的支持。

## 功能

- 通过辅助功能 API 扫描运行中应用的菜单栏快捷键
- 解析 Karabiner-Elements、skhd、Keyboard Maestro、BetterTouchTool、Hammerspoon、Alfred 配置
- 读取 AltTab、讯飞 / 搜狗 / 微信输入法等偏好中的全局快捷键
- 读取 macOS 系统快捷键（聚焦、调度中心、截屏、窗口平铺等）
- 区分「真实冲突」（全局 vs 全局）与「潜在重叠」（菜单 vs 菜单）
- 根据键盘事件层级提示更可能生效的一方，并可实测按键
- 支持按应用 / 动作 / 组合键搜索，并导出 Markdown 报告

## 相对原版的改动

1. **界面与文案中文化**（设置、引导、冲突列表、通知、导出等）
2. **扫描补强**
   - 菜单项同时读取 `AXMenuItemCmdGlyph`（修复 Space / 方向键等漏扫）
   - 系统快捷键 ID 对照表扩展，并识别 Globe（地球键）修饰位
   - 新增 AltTab、中文输入法偏好扫描（常见 Option/Alt+Space 来源）

## 安装与构建

需要 Xcode 16+、macOS 14+。

```bash
cd HotkeyClash
xcodebuild -scheme HotkeyClash -configuration Release build
```

### 打 DMG（带版本号 / 分架构）

默认打 Universal；需要单架构时传 `arm` 或 `intel`：

```bash
./scripts/package-dmg.sh            # installers/HotkeyClash-<VERSION>-universal.dmg
./scripts/package-dmg.sh arm        # installers/HotkeyClash-<VERSION>-arm.dmg
./scripts/package-dmg.sh intel      # installers/HotkeyClash-<VERSION>-intel.dmg
```

正式公证发版仍用 `./scripts/build-release.sh`。

首次使用请在「系统设置 → 隐私与安全性 → 辅助功能」中允许 HotkeyClash，以便扫描应用菜单快捷键。配置文件与系统快捷键无需该权限。

## 扫描来源

| 来源 | 方式 |
|------|------|
| 运行中的应用 | 辅助功能 API（菜单栏） |
| Karabiner-Elements | `~/.config/karabiner/karabiner.json` |
| skhd | `~/.config/skhd/skhdrc` |
| Keyboard Maestro | 宏 plist |
| BetterTouchTool | SQLite（只读） |
| Hammerspoon | `~/.hammerspoon/init.lua` |
| Alfred | workflow `info.plist` |
| AltTab | `com.lwouis.alt-tab-macos` 偏好 |
| 中文输入法 | 讯飞 / 搜狗 / 微信输入法偏好 |
| macOS 系统快捷键 | `com.apple.symbolichotkeys` |

## 许可

与上游一致，GPL-2.0。详见 [LICENSE](LICENSE)。
