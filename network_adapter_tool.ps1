<#
Windows 网卡开关工具：选择单个网络连接，启用/禁用网卡，模拟物理插拔。
仅依赖 Windows 自带的 PowerShell 和 .NET WinForms，需要管理员权限。
#>

param(
    [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-IsAdmin)) {
    $argList = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', ('"{0}"' -f $PSCommandPath)
    )
    Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -Verb RunAs -ArgumentList $argList | Out-Null
    exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

function Get-Adapters {
    $adapters = Get-NetAdapter | Select-Object @(
        @{ Name = 'Name'; Expression = { $_.Name } },
        @{ Name = 'Description'; Expression = { $_.InterfaceDescription } },
        @{ Name = 'Status'; Expression = { [string]$_.Status } },
        @{ Name = 'MacAddress'; Expression = { $_.MacAddress } },
        @{ Name = 'Index'; Expression = { [int]$_.ifIndex } }
    )
    return @($adapters)
}

function Set-AdapterEnabled {
    param(
        [Parameter(Mandatory = $true)][int]$Index,
        [Parameter(Mandatory = $true)][bool]$Enabled
    )
    $adapter = Get-NetAdapter -InterfaceIndex $Index -ErrorAction Stop
    if ($Enabled) {
        Enable-NetAdapter -InputObject $adapter -Confirm:$false -ErrorAction Stop
    }
    else {
        Disable-NetAdapter -InputObject $adapter -Confirm:$false -ErrorAction Stop
    }
}

function Invoke-Pulse {
    param(
        [Parameter(Mandatory = $true)][int]$Index,
        [int]$Seconds = 3
    )
    $seconds = [Math]::Max(1, [Math]::Min(30, $Seconds))
    Set-AdapterEnabled -Index $Index -Enabled $false
    try {
        $deadline = (Get-Date).AddSeconds($seconds)
        while ((Get-Date) -lt $deadline) {
            Start-Sleep -Milliseconds 200
        }
    }
    finally {
        Set-AdapterEnabled -Index $Index -Enabled $true
    }
}

if ($SelfTest) {
    Get-Adapters | Format-Table -AutoSize
    exit 0
}

# ---------- 窗体与控件 ----------
$form = New-Object System.Windows.Forms.Form
$form.Text = '网卡开关 · 模拟物理插拔'
$form.Size = New-Object System.Drawing.Size(960, 580)
$form.MinimumSize = New-Object System.Drawing.Size(860, 500)
$form.StartPosition = 'CenterScreen'

$layout = New-Object System.Windows.Forms.TableLayoutPanel
$layout.Dock = 'Fill'
$layout.ColumnCount = 1
$layout.RowCount = 4
$layout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100))) | Out-Null
$layout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 48))) | Out-Null
$layout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100))) | Out-Null
$layout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 60))) | Out-Null
$layout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 130))) | Out-Null
$form.Controls.Add($layout)

# 顶部：刷新按钮 / 权限提示 / 状态
$topPanel = New-Object System.Windows.Forms.Panel
$topPanel.Dock = 'Fill'

$btnRefreshTop = New-Object System.Windows.Forms.Button
$btnRefreshTop.Text = '刷新列表'
$btnRefreshTop.Location = New-Object System.Drawing.Point(12, 10)
$btnRefreshTop.Size = New-Object System.Drawing.Size(92, 28)
$topPanel.Controls.Add($btnRefreshTop)

$adminLabel = New-Object System.Windows.Forms.Label
$adminLabel.Text = '管理员权限：已获取'
$adminLabel.Location = New-Object System.Drawing.Point(116, 16)
$adminLabel.AutoSize = $true
$topPanel.Controls.Add($adminLabel)

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Text = '就绪'
$statusLabel.Anchor = 'Top,Right'
$statusLabel.Location = New-Object System.Drawing.Point(800, 16)
$statusLabel.Size = New-Object System.Drawing.Size(140, 22)
$statusLabel.TextAlign = 'MiddleRight'
$topPanel.Controls.Add($statusLabel)
$layout.Controls.Add($topPanel, 0, 0)

# 中部：网卡列表
$gridPanel = New-Object System.Windows.Forms.Panel
$gridPanel.Dock = 'Fill'
$grid = New-Object System.Windows.Forms.DataGridView
$grid.Dock = 'Fill'
$grid.ReadOnly = $true
$grid.AllowUserToAddRows = $false
$grid.AllowUserToDeleteRows = $false
$grid.RowHeadersVisible = $false
$grid.SelectionMode = 'FullRowSelect'
$grid.MultiSelect = $false
$grid.AutoSizeColumnsMode = 'Fill'
$grid.Columns.Add('Name', '网络连接') | Out-Null
$grid.Columns.Add('Description', '设备描述') | Out-Null
$grid.Columns.Add('Status', '状态') | Out-Null
$grid.Columns.Add('MacAddress', 'MAC 地址') | Out-Null
$grid.Columns.Add('Index', '索引') | Out-Null
$grid.Columns[0].FillWeight = 110
$grid.Columns[1].FillWeight = 200
$grid.Columns[2].FillWeight = 60
$grid.Columns[3].FillWeight = 100
$grid.Columns[4].FillWeight = 35
$gridPanel.Controls.Add($grid)
$layout.Controls.Add($gridPanel, 0, 1)

# 操作按钮
$buttonPanel = New-Object System.Windows.Forms.Panel
$buttonPanel.Dock = 'Fill'

$btnEnable = New-Object System.Windows.Forms.Button
$btnEnable.Text = '启用选中网卡'
$btnEnable.Location = New-Object System.Drawing.Point(12, 14)
$btnEnable.Size = New-Object System.Drawing.Size(122, 32)
$buttonPanel.Controls.Add($btnEnable)

$btnDisable = New-Object System.Windows.Forms.Button
$btnDisable.Text = '禁用选中网卡'
$btnDisable.Location = New-Object System.Drawing.Point(144, 14)
$btnDisable.Size = New-Object System.Drawing.Size(122, 32)
$buttonPanel.Controls.Add($btnDisable)

$btnPulse = New-Object System.Windows.Forms.Button
$btnPulse.Text = '模拟插拔'
$btnPulse.Location = New-Object System.Drawing.Point(276, 14)
$btnPulse.Size = New-Object System.Drawing.Size(106, 32)
$buttonPanel.Controls.Add($btnPulse)

$secondsLabel = New-Object System.Windows.Forms.Label
$secondsLabel.Text = '断开秒数：'
$secondsLabel.Location = New-Object System.Drawing.Point(398, 22)
$secondsLabel.AutoSize = $true
$buttonPanel.Controls.Add($secondsLabel)

$numericSeconds = New-Object System.Windows.Forms.NumericUpDown
$numericSeconds.Location = New-Object System.Drawing.Point(472, 17)
$numericSeconds.Size = New-Object System.Drawing.Size(52, 26)
$numericSeconds.Minimum = 1
$numericSeconds.Maximum = 30
$numericSeconds.Value = 3
$buttonPanel.Controls.Add($numericSeconds)

$btnRefreshBottom = New-Object System.Windows.Forms.Button
$btnRefreshBottom.Text = '刷新'
$btnRefreshBottom.Anchor = 'Top,Right'
$btnRefreshBottom.Location = New-Object System.Drawing.Point(840, 14)
$btnRefreshBottom.Size = New-Object System.Drawing.Size(92, 32)
$buttonPanel.Controls.Add($btnRefreshBottom)
$layout.Controls.Add($buttonPanel, 0, 2)

# 日志
$logPanel = New-Object System.Windows.Forms.Panel
$logPanel.Dock = 'Fill'
$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Multiline = $true
$logBox.ReadOnly = $true
$logBox.ScrollBars = 'Vertical'
$logBox.Dock = 'Fill'
$logPanel.Controls.Add($logBox)
$layout.Controls.Add($logPanel, 0, 3)

# ---------- 辅助函数 ----------
function Write-Log {
    param([string]$Message)
    $stamp = Get-Date -Format 'HH:mm:ss'
    $logBox.AppendText("[$stamp] $Message`r`n")
}

function Set-Busy {
    param([bool]$Busy)
    foreach ($control in @($btnEnable, $btnDisable, $btnPulse, $btnRefreshTop, $btnRefreshBottom)) {
        $control.Enabled = -not $Busy
    }
    $statusLabel.Text = if ($Busy) { '处理中...' } else { '就绪' }
}

function Get-SelectedAdapter {
    if ($grid.SelectedRows.Count -ne 1) {
        [System.Windows.Forms.MessageBox]::Show($form, '请先在列表中选中一个网络连接。', '未选择', 'OK', 'Warning') | Out-Null
        return $null
    }
    $row = $grid.SelectedRows[0]
    return @{
        Name  = [string]$row.Cells['Name'].Value
        Index = [int]$row.Cells['Index'].Value
    }
}

function Start-AdapterJob {
    param([hashtable]$Payload)
    if (-not $worker.IsBusy) {
        Write-Log ("开始：$($Payload.Label)")
        Set-Busy $true
        $worker.RunWorkerAsync($Payload)
    }
}

# ---------- 后台任务 ----------
$worker = New-Object System.ComponentModel.BackgroundWorker

$worker.DoWork += {
    param($sender, $eventArgs)
    $payload = $eventArgs.Argument
    try {
        switch ($payload.Action) {
            'refresh' {
                $eventArgs.Result = @{ Ok = $true; Action = 'refresh'; Data = (Get-Adapters) }
            }
            'enable' {
                Set-AdapterEnabled -Index $payload.Index -Enabled $true
                $eventArgs.Result = @{ Ok = $true; Action = 'enable'; Label = $payload.Label }
            }
            'disable' {
                Set-AdapterEnabled -Index $payload.Index -Enabled $false
                $eventArgs.Result = @{ Ok = $true; Action = 'disable'; Label = $payload.Label }
            }
            'pulse' {
                Invoke-Pulse -Index $payload.Index -Seconds $payload.Seconds
                $eventArgs.Result = @{ Ok = $true; Action = 'pulse'; Label = $payload.Label }
            }
        }
    }
    catch {
        $eventArgs.Result = @{ Ok = $false; Action = $payload.Action; Label = $payload.Label; Message = $_.Exception.Message }
    }
}

$worker.RunWorkerCompleted += {
    param($sender, $eventArgs)
    Set-Busy $false
    $result = $eventArgs.Result
    if ($result -and $result.Ok) {
        Write-Log ("完成：$($result.Label)")
        if ($result.Action -eq 'refresh') {
            $grid.Rows.Clear()
            foreach ($adapter in $result.Data) {
                $rowIndex = $grid.Rows.Add(
                    [string]$adapter.Name,
                    [string]$adapter.Description,
                    [string]$adapter.Status,
                    [string]$adapter.MacAddress,
                    [int]$adapter.Index
                )
                switch ($adapter.Status) {
                    'Up'        { $grid.Rows[$rowIndex].DefaultCellStyle.ForeColor = [Drawing.Color]::FromArgb(10, 125, 40) }
                    'Disabled'  { $grid.Rows[$rowIndex].DefaultCellStyle.ForeColor = [Drawing.Color]::Gray }
                    default     { $grid.Rows[$rowIndex].DefaultCellStyle.ForeColor = [Drawing.Color]::FromArgb(178, 106, 0) }
                }
            }
            Write-Log ("共发现 $($result.Data.Count) 个网络连接。")
        }
        else {
            Refresh-Grid
        }
    }
    else {
        $message = if ($result -and $result.Message) { $result.Message } else { '未知错误' }
        Write-Log ("失败：$($result.Label) - $message")
        [System.Windows.Forms.MessageBox]::Show($form, $message, '操作失败', 'OK', 'Error') | Out-Null
    }
}

function Refresh-Grid {
    Start-AdapterJob @{ Action = 'refresh'; Label = '刷新列表' }
}

# ---------- 按钮事件 ----------
$btnRefreshTop.Add_Click({ Refresh-Grid })
$btnRefreshBottom.Add_Click({ Refresh-Grid })

$btnEnable.Add_Click({
    $adapter = Get-SelectedAdapter
    if ($adapter) {
        Start-AdapterJob @{
            Action = 'enable'
            Label  = "启用「$($adapter.Name)」"
            Index  = $adapter.Index
        }
    }
})

$btnDisable.Add_Click({
    $adapter = Get-SelectedAdapter
    if (-not $adapter) { return }
    $text = "即将禁用网卡「$($adapter.Name)」。",
            '',
            '这等同于拔掉网线/断开网卡，当前网络可能立即中断。',
            '如果你正通过远程桌面连接本机，请谨慎操作。',
            '',
            '确定继续吗？'
    $answer = [System.Windows.Forms.MessageBox]::Show(
        $form, ($text -join "`r`n"), '确认禁用', 'OKCancel', 'Warning'
    )
    if ($answer -eq [System.Windows.Forms.DialogResult]::OK) {
        Start-AdapterJob @{
            Action = 'disable'
            Label  = "禁用「$($adapter.Name)」"
            Index  = $adapter.Index
        }
    }
})

$btnPulse.Add_Click({
    $adapter = Get-SelectedAdapter
    if (-not $adapter) { return }
    $seconds = [int]$numericSeconds.Value
    $text = "将禁用网卡「$($adapter.Name)」约 $seconds 秒后自动启用。",
            '',
            '这等同于物理插拔一次网线，期间网络会短暂中断。',
            '',
            '确定继续吗？'
    $answer = [System.Windows.Forms.MessageBox]::Show(
        $form, ($text -join "`r`n"), '确认模拟插拔', 'OKCancel', 'Warning'
    )
    if ($answer -eq [System.Windows.Forms.DialogResult]::OK) {
        Start-AdapterJob @{
            Action  = 'pulse'
            Label   = "模拟插拔「$($adapter.Name)」"
            Index   = $adapter.Index
            Seconds = $seconds
        }
    }
})

Write-Log '工具已启动。'
Refresh-Grid
[System.Windows.Forms.Application]::Run($form)
