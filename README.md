# my-_world

我的第一个 GitHub 仓库。

## 简介

这是一个用于熟悉和验证 GitHub 操作的基础仓库。

## 状态

- 初始化于 2026-11-30

## 网卡开关工具（模拟物理插拔）

`network_adapter_tool.ps1` 是一个 Windows 桌面小工具，可以列出本机所有网络连接，选择其中**单个网卡**执行启用、禁用，或“禁用几秒后自动启用”的模拟插拔操作。

### 运行环境

- Windows 10/11
- 需要管理员权限；普通权限启动时会自动请求 UAC 提权
- 仅依赖系统自带的 PowerShell 和 .NET WinForms，无需安装第三方库

### 启动方式

双击 `run_tool.bat`，或在 PowerShell 中执行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\network_adapter_tool.ps1
```

只做自检、不打开界面（列出网卡后退出）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\network_adapter_tool.ps1 -SelfTest
```

### 使用步骤

1. 点击“刷新列表”，查看本机网卡及状态（`Up` / `Disabled` / `Disconnected`）。
2. 选中一行（一个网络连接）。
3. 选择操作：
   - **启用选中网卡**：等同于重新插上网线/启用设备；
   - **禁用选中网卡**：等同于拔掉网线/禁用设备；
   - **模拟插拔**：先禁用，等待设定秒数（默认 3 秒）后自动启用。

工具通过网卡的 `InterfaceIndex` 定位设备，不依赖可能带中文或空格的网卡名称。

### 等价的命令行操作（可选）

```powershell
Get-NetAdapter | Select-Object Name, InterfaceDescription, Status, ifIndex
Disable-NetAdapter -InterfaceIndex 9 -Confirm:$false
Enable-NetAdapter -InterfaceIndex 9 -Confirm:$false
```

### 安全提示

- 禁用正在使用的网卡会立即中断网络连接；如果你通过远程桌面操作本机，可能因此断开会话。
- “模拟插拔”期间网络会短暂不可用，请在允许中断的窗口期使用。
- 操作前请确认选中的是正确的网络连接。
