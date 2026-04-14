@echo off
:: ============================================================
::  Racing Tech — USB Relay Controller  v1.0
::  Double-click to run  |  Requires Windows 10 / 11
::  No installation needed — single file
:: ============================================================
setlocal
set "SELF=%~f0"
set "RTPS=%TEMP%\rt_relay_%RANDOM%.ps1"
powershell -NoProfile -Command "& { $f=$env:SELF; $t=$env:RTPS; $ln=[System.IO.File]::ReadAllLines($f,[System.Text.Encoding]::UTF8); $i=0; foreach($l in $ln){ if($l -eq '#__PS1__'){ [System.IO.File]::WriteAllLines($t,$ln[($i+1)..($ln.Length-1)],[System.Text.Encoding]::UTF8); break }; $i++ } }"
if not exist "%RTPS%" (echo ERROR: Script extraction failed. Check PowerShell is available. & pause & exit /b 1)
powershell -NoProfile -ExecutionPolicy Bypass -STA -File "%RTPS%"
del /f /q "%RTPS%" 2>nul
exit /b

#__PS1__
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# ==============================================================
#  RACING TECH  —  USB Relay Controller  v1.0
#  Brand: Racing Orange #FF6600  |  Creator Blue #1A5CAA
# ==============================================================

#region Colors
$BgMain  = [Drawing.Color]::FromArgb( 10,  14,  26)   # very dark navy
$BgPanel = [Drawing.Color]::FromArgb( 15,  21,  38)   # nav panel
$BgCard  = [Drawing.Color]::FromArgb( 20,  28,  48)   # card bg
$BgInput = [Drawing.Color]::FromArgb(  8,  12,  22)   # inputs / log
$Orange  = [Drawing.Color]::FromArgb(255, 102,   0)   # Racing Orange
$Blue    = [Drawing.Color]::FromArgb( 26,  92, 170)   # Creator Blue
$Green   = [Drawing.Color]::FromArgb(  0, 210,  90)   # connected
$Red     = [Drawing.Color]::FromArgb(220,  50,  50)   # error / off
$White   = [Drawing.Color]::White
$TextMid = [Drawing.Color]::FromArgb(170, 185, 210)
$TextDim = [Drawing.Color]::FromArgb( 85, 100, 128)
$Border  = [Drawing.Color]::FromArgb( 35,  50,  80)
#endregion

#region Settings
$SettingsPath = "$env:APPDATA\RacingTech\USBRelay.json"

function LoadSettings {
    if (Test-Path $SettingsPath) {
        try { return (Get-Content $SettingsPath -Raw | ConvertFrom-Json) } catch {}
    }
    return [PSCustomObject]@{ Port = ""; BaudRate = 9600 }
}

function SaveSettings($p, $b) {
    $dir = Split-Path $SettingsPath
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [PSCustomObject]@{ Port = $p; BaudRate = $b } | ConvertTo-Json | Set-Content $SettingsPath
}
#endregion

#region Serial
$script:sp = $null

function TryConnect($portName, $baud) {
    try {
        $s = New-Object System.IO.Ports.SerialPort($portName, $baud, 'None', 8, 'One')
        $s.ReadTimeout  = 1500
        $s.WriteTimeout = 1000
        $s.Open()
        $s.DiscardInBuffer()
        $s.Write("AT`r`n")
        Start-Sleep -Milliseconds 600
        $r = $s.ReadExisting()
        if ($r -match "OK") { $script:sp = $s; return $true }
        $s.Close(); $s.Dispose()
    } catch { }
    return $false
}

function Disconnect {
    if ($script:sp) {
        try { if ($script:sp.IsOpen) { $script:sp.Close() } } catch {}
        try { $script:sp.Dispose() } catch {}
        $script:sp = $null
    }
}

function SendCmd($cmd) {
    if (-not $script:sp -or -not $script:sp.IsOpen) { return "NOT_CONNECTED" }
    try {
        $script:sp.DiscardInBuffer()
        $script:sp.Write("$cmd`r`n")
        Start-Sleep -Milliseconds 400
        return $script:sp.ReadExisting().Trim()
    } catch { return "ERROR: $_" }
}
#endregion

#region UI Helpers
function MkLabel($txt, $x, $y, $w, $h, $fs=9, $bold=$false, $clr=$null) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text      = $txt
    $l.Location  = [Drawing.Point]::new($x, $y)
    $l.Size      = [Drawing.Size]::new($w, $h)
    $fstyle = if ($bold) { [Drawing.FontStyle]::Bold } else { [Drawing.FontStyle]::Regular }
    $l.Font      = New-Object Drawing.Font("Segoe UI", $fs, $fstyle)
    $l.ForeColor = if ($clr) { $clr } else { $White }
    $l.BackColor = [Drawing.Color]::Transparent
    return $l
}

function MkBtn($txt, $x, $y, $w, $h, $bg, $fg=$White, $fs=9.5, $bold=$true) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text      = $txt
    $b.Location  = [Drawing.Point]::new($x, $y)
    $b.Size      = [Drawing.Size]::new($w, $h)
    $b.BackColor = $bg
    $b.ForeColor = $fg
    $b.FlatStyle = 'Flat'
    $b.FlatAppearance.BorderSize = 0
    $b.FlatAppearance.MouseOverBackColor = [Drawing.Color]::FromArgb(
        [Math]::Min($bg.R + 25, 255), [Math]::Min($bg.G + 25, 255), [Math]::Min($bg.B + 25, 255))
    $fstyle = if ($bold) { [Drawing.FontStyle]::Bold } else { [Drawing.FontStyle]::Regular }
    $b.Font      = New-Object Drawing.Font("Segoe UI", $fs, $fstyle)
    $b.Cursor    = 'Hand'
    $b.UseVisualStyleBackColor = $false
    return $b
}

function MkPanel($x, $y, $w, $h, $bg) {
    $p = New-Object System.Windows.Forms.Panel
    $p.Location  = [Drawing.Point]::new($x, $y)
    $p.Size      = [Drawing.Size]::new($w, $h)
    $p.BackColor = $bg
    return $p
}
#endregion

#region Form
[System.Windows.Forms.Application]::EnableVisualStyles()
$form = New-Object System.Windows.Forms.Form
$form.Text            = "Racing Tech  -  USB Relay Controller"
$form.ClientSize      = [Drawing.Size]::new(560, 680)
$form.BackColor       = $BgMain
$form.ForeColor       = $White
$form.Font            = New-Object Drawing.Font("Segoe UI", 9)
$form.StartPosition   = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox     = $false
#endregion

#region Header  (y=0 h=68)
$hdr = MkPanel 0 0 560 68 $BgPanel
$hdr.Add_Paint({
    param($s, $e)
    $e.Graphics.SmoothingMode = 'AntiAlias'
    # Orange bottom accent line
    $e.Graphics.FillRectangle([Drawing.SolidBrush]::new($Orange), 0, 65, 560, 3)
    # "RT" monogram
    $fnt = New-Object Drawing.Font("Segoe UI", 20, [Drawing.FontStyle]::Bold)
    $e.Graphics.DrawString("RT", $fnt, [Drawing.SolidBrush]::new($Orange), 18, 13)
    $fnt.Dispose()
    # Vertical separator after RT
    $e.Graphics.FillRectangle([Drawing.SolidBrush]::new($Border), 65, 14, 1, 38)
})
$hdr.Controls.Add((MkLabel "USB RELAY CONTROLLER"         75  8 400 30 14 $true  $Orange))
$hdr.Controls.Add((MkLabel "Serial Port Interface  |  Racing Tech LLC  |  v1.0"  75 38 450 20  8 $false $TextDim))
$form.Controls.Add($hdr)
#endregion

#region Connection Panel  (y=82 h=108)
$pConn = MkPanel 16 82 528 108 $BgCard
$pConn.Add_Paint({
    param($s, $e)
    $e.Graphics.DrawRectangle([Drawing.Pen]::new($Border), 0, 0, 527, 107)
    $e.Graphics.FillRectangle([Drawing.SolidBrush]::new($Orange), 0, 0, 3, 108)
})
$pConn.Controls.Add((MkLabel "CONNECTION" 14 7 200 17 7.5 $true $Orange))

# Port combo
$pConn.Controls.Add((MkLabel "Port"   14 32  40 22 9))
$cmbPort = New-Object System.Windows.Forms.ComboBox
$cmbPort.Location      = [Drawing.Point]::new(55, 29)
$cmbPort.Size          = [Drawing.Size]::new(108, 24)
$cmbPort.BackColor     = $BgInput
$cmbPort.ForeColor     = $White
$cmbPort.FlatStyle     = 'Flat'
$cmbPort.DropDownStyle = 'DropDown'
$cmbPort.Font          = New-Object Drawing.Font("Consolas", 9)
$pConn.Controls.Add($cmbPort)

# Baud combo
$pConn.Controls.Add((MkLabel "Baud" 175 32  38 22 9))
$cmbBaud = New-Object System.Windows.Forms.ComboBox
$cmbBaud.Location      = [Drawing.Point]::new(215, 29)
$cmbBaud.Size          = [Drawing.Size]::new(90, 24)
$cmbBaud.BackColor     = $BgInput
$cmbBaud.ForeColor     = $White
$cmbBaud.FlatStyle     = 'Flat'
$cmbBaud.DropDownStyle = 'DropDownList'
$cmbBaud.Font          = New-Object Drawing.Font("Consolas", 9)
@(9600, 19200, 38400, 57600, 115200) | ForEach-Object { [void]$cmbBaud.Items.Add($_) }
$cmbBaud.SelectedIndex = 0
$pConn.Controls.Add($cmbBaud)

# Status LED (round indicator)
$ledConn = MkPanel 318 35 12 12 $Red
$ledPath = New-Object Drawing.Drawing2D.GraphicsPath
$ledPath.AddEllipse(0, 0, 12, 12)
$ledConn.Region = New-Object Drawing.Region($ledPath)
$pConn.Controls.Add($ledConn)

$lblConnStat = MkLabel "Disconnected" 336 31 170 20 9 $false $Red
$pConn.Controls.Add($lblConnStat)

# Button row
$btnConnect    = MkBtn "CONNECT"    14  68 108 28 $Blue
$btnDisconnect = MkBtn "DISCONNECT" 130 68 120 28 ([Drawing.Color]::FromArgb(38, 52, 78)) $TextDim
$btnDisconnect.Enabled = $false
$btnScan       = MkBtn "AUTO SCAN"  258 68 130 28 ([Drawing.Color]::FromArgb(18, 58, 32)) ([Drawing.Color]::FromArgb(0, 200, 80))
$btnRefresh    = MkBtn "o" 396 68 36 28 ([Drawing.Color]::FromArgb(35, 50, 80)) $TextMid 11 $false

$pConn.Controls.AddRange(@($btnConnect, $btnDisconnect, $btnScan, $btnRefresh))
$form.Controls.Add($pConn)
#endregion

#region Relay Panel  (y=204 h=162)
$pRelay = MkPanel 16 204 528 162 $BgCard
$pRelay.Add_Paint({
    param($s, $e)
    $e.Graphics.DrawRectangle([Drawing.Pen]::new($Border), 0, 0, 527, 161)
    $e.Graphics.FillRectangle([Drawing.SolidBrush]::new($Orange), 0, 0, 3, 162)
})
$pRelay.Controls.Add((MkLabel "RELAY CONTROL  -  CHANNEL 1" 14 7 400 17 7.5 $true $Orange))

# ON button (large, left)
$btnOn = MkBtn "ON" 18 32 148 94 ([Drawing.Color]::FromArgb(55, 60, 72)) $TextDim 24 $true
$btnOn.Enabled = $false
$pRelay.Controls.Add($btnOn)

$lblCmdOn = MkLabel "AT+CH1=1" 18 130 148 16 7 $false $TextDim
$lblCmdOn.TextAlign = 'MiddleCenter'
$pRelay.Controls.Add($lblCmdOn)

# Center status display
$pRelayStatus = MkPanel 184 48 160 60 $BgInput
$pRelayStatus.Add_Paint({
    param($s, $e)
    $e.Graphics.DrawRectangle([Drawing.Pen]::new($Border), 0, 0, 159, 59)
})
$lblStatHead = MkLabel "STATUS" 0 7 160 14 6.5 $true $TextDim
$lblStatHead.TextAlign = 'MiddleCenter'
$lblStatVal  = MkLabel "UNKNOWN" 0 24 160 30 17 $true $TextDim
$lblStatVal.TextAlign = 'MiddleCenter'
$pRelayStatus.Controls.AddRange(@($lblStatHead, $lblStatVal))
$pRelay.Controls.Add($pRelayStatus)

# Relay LED indicator (center, below status box)
$relayLed = MkPanel 254 114 20 20 ([Drawing.Color]::FromArgb(50,55,70))
$ledR2 = New-Object Drawing.Drawing2D.GraphicsPath
$ledR2.AddEllipse(0, 0, 20, 20)
$relayLed.Region = New-Object Drawing.Region($ledR2)
$pRelay.Controls.Add($relayLed)

# OFF button (large, right)
$btnOff = MkBtn "OFF" 362 32 148 94 ([Drawing.Color]::FromArgb(55, 60, 72)) $TextDim 24 $true
$btnOff.Enabled = $false
$pRelay.Controls.Add($btnOff)

$lblCmdOff = MkLabel "AT+CH1=0" 362 130 148 16 7 $false $TextDim
$lblCmdOff.TextAlign = 'MiddleCenter'
$pRelay.Controls.Add($lblCmdOff)

$form.Controls.Add($pRelay)
#endregion

#region Log Panel  (y=380 h=248)
$pLog = MkPanel 16 380 528 248 $BgCard
$pLog.Add_Paint({
    param($s, $e)
    $e.Graphics.DrawRectangle([Drawing.Pen]::new($Border), 0, 0, 527, 247)
    $e.Graphics.FillRectangle([Drawing.SolidBrush]::new($Orange), 0, 0, 3, 248)
})
$pLog.Controls.Add((MkLabel "COMMUNICATION LOG" 14 7 300 17 7.5 $true $Orange))

$btnClear = MkBtn "CLEAR" 460 4 54 22 ([Drawing.Color]::FromArgb(35, 50, 80)) $TextDim 7.5 $false
$pLog.Controls.Add($btnClear)

$rtb = New-Object System.Windows.Forms.RichTextBox
$rtb.Location    = [Drawing.Point]::new(10, 28)
$rtb.Size        = [Drawing.Size]::new(508, 208)
$rtb.BackColor   = $BgInput
$rtb.ForeColor   = $TextMid
$rtb.Font        = New-Object Drawing.Font("Consolas", 8.5)
$rtb.ReadOnly    = $true
$rtb.BorderStyle = 'None'
$rtb.ScrollBars  = 'Vertical'
$rtb.WordWrap    = $false
$pLog.Controls.Add($rtb)

$form.Controls.Add($pLog)
#endregion

#region Footer  (y=642 h=38)
$ftr = MkPanel 0 642 560 38 $BgPanel
$ftr.Add_Paint({
    param($s, $e)
    $e.Graphics.FillRectangle([Drawing.SolidBrush]::new($Orange), 0, 0, 560, 2)
})
$lblFooter = MkLabel "Racing Tech LLC   Grand Rapids, MI   +1 616-327-4440   www.racing-tech.net" 0 10 560 20 7 $false $TextDim
$lblFooter.TextAlign = 'MiddleCenter'
$ftr.Controls.Add($lblFooter)
$form.Controls.Add($ftr)
#endregion

#region Logging
function Log($msg, $type = "INFO") {
    $ts = Get-Date -Format "HH:mm:ss"
    $tsClr  = [Drawing.Color]::FromArgb(65, 85, 115)
    $msgClr = switch ($type) {
        "TX"    { [Drawing.Color]::FromArgb(100, 160, 255) }
        "RX"    { [Drawing.Color]::FromArgb( 70, 215, 120) }
        "OK"    { $Orange }
        "ERROR" { $Red }
        "SCAN"  { [Drawing.Color]::FromArgb(220, 200,  50) }
        default { $TextMid }
    }
    $rtb.SelectionStart  = $rtb.TextLength
    $rtb.SelectionLength = 0
    $rtb.SelectionColor  = $tsClr
    $rtb.AppendText("[$ts] ")
    $rtb.SelectionColor  = $msgClr
    $rtb.AppendText("$msg`n")
    $rtb.ScrollToCaret()
}
#endregion

#region State helpers
function SetConnected($yes) {
    $ledConn.BackColor       = if ($yes) { $Green } else { $Red }
    $lblConnStat.ForeColor   = if ($yes) { $Green } else { $Red }
    $lblConnStat.Text        = if ($yes) { "Connected" } else { "Disconnected" }
    $btnConnect.Enabled      = -not $yes
    $btnDisconnect.Enabled   = $yes
    $btnScan.Enabled         = -not $yes
    $btnOn.Enabled           = $yes
    $btnOff.Enabled          = $yes
    if (-not $yes) {
        $lblStatVal.Text      = "UNKNOWN"
        $lblStatVal.ForeColor = $TextDim
        $relayLed.BackColor   = [Drawing.Color]::FromArgb(50, 55, 70)
        $btnOn.BackColor      = [Drawing.Color]::FromArgb(55, 60, 72)
        $btnOn.ForeColor      = $TextDim
        $btnOff.BackColor     = [Drawing.Color]::FromArgb(55, 60, 72)
        $btnOff.ForeColor     = $TextDim
    }
}

function SetRelay($on) {
    if ($on) {
        $lblStatVal.Text      = "ON"
        $lblStatVal.ForeColor = $Orange
        $relayLed.BackColor   = $Orange
        $btnOn.BackColor      = $Orange
        $btnOn.ForeColor      = $White
        $btnOff.BackColor     = [Drawing.Color]::FromArgb(38, 52, 78)
        $btnOff.ForeColor     = $TextDim
    } else {
        $lblStatVal.Text      = "OFF"
        $lblStatVal.ForeColor = $Blue
        $relayLed.BackColor   = $Blue
        $btnOn.BackColor      = [Drawing.Color]::FromArgb(38, 52, 78)
        $btnOn.ForeColor      = $TextDim
        $btnOff.BackColor     = $Blue
        $btnOff.ForeColor     = $White
    }
}
#endregion

#region Events

$btnRefresh.Add_Click({
    $cmbPort.Items.Clear()
    $pts = [System.IO.Ports.SerialPort]::GetPortNames() | Sort-Object
    $pts | ForEach-Object { [void]$cmbPort.Items.Add($_) }
    Log "Port list refreshed: $($pts -join ', ')"
})

$btnConnect.Add_Click({
    $pName = $cmbPort.Text.Trim()
    $baud  = [int]$cmbBaud.SelectedItem
    if (-not $pName) { Log "Select a COM port first." "ERROR"; return }
    Log "Connecting to $pName @ $baud baud ..."
    if (TryConnect $pName $baud) {
        Log "Connected to $pName  OK" "OK"
        SaveSettings $pName $baud
        SetConnected $true
    } else {
        Disconnect
        Log "No relay response on $pName. Check USB connection." "ERROR"
        SetConnected $false
    }
})

$btnDisconnect.Add_Click({
    Disconnect
    SetConnected $false
    Log "Disconnected."
})

$btnScan.Add_Click({
    $btnScan.Text    = "SCANNING ..."
    $btnScan.Enabled = $false
    $form.Cursor     = 'WaitCursor'
    [System.Windows.Forms.Application]::DoEvents()

    $pts = [System.IO.Ports.SerialPort]::GetPortNames() | Sort-Object
    if ($pts.Count -eq 0) {
        Log "No COM ports found on this system." "ERROR"
    } else {
        Log "Auto-scan started  |  testing: $($pts -join ', ')" "SCAN"
    }

    $found = $null
    foreach ($p in $pts) {
        Log "  Testing $p ..." "SCAN"
        [System.Windows.Forms.Application]::DoEvents()
        try {
            $s = New-Object System.IO.Ports.SerialPort($p, 9600, 'None', 8, 'One')
            $s.ReadTimeout  = 800
            $s.WriteTimeout = 500
            $s.Open()
            $s.DiscardInBuffer()
            $s.Write("AT`r`n")
            Start-Sleep -Milliseconds 700
            $r = $s.ReadExisting()
            $s.Close(); $s.Dispose()
            if ($r -match "OK") {
                Log "  $p  RELAY DETECTED  ( $($r.Trim()) )" "OK"
                $found = $p
                break
            } else {
                Log "  $p  no relay  ( '$($r.Trim())' )" "INFO"
            }
        } catch {
            Log "  $p  skipped: $($_.Exception.Message)" "INFO"
        }
    }

    if ($found) {
        $cmbPort.Text          = $found
        $cmbBaud.SelectedIndex = 0  # 9600
        Log "Auto-connecting to $found ..." "SCAN"
        [System.Windows.Forms.Application]::DoEvents()
        if (TryConnect $found 9600) {
            Log "Connected to $found  OK" "OK"
            SaveSettings $found 9600
            SetConnected $true
        } else {
            Log "Connection failed after detection." "ERROR"
        }
    } else {
        Log "No relay found. Check USB cable and device power." "ERROR"
    }

    $btnScan.Text    = "AUTO SCAN"
    $btnScan.Enabled = $true
    $form.Cursor     = 'Default'
})

$btnOn.Add_Click({
    Log "TX  AT+CH1=1" "TX"
    $r = SendCmd "AT+CH1=1"
    Log "RX  $r" "RX"
    SetRelay $true
})

$btnOff.Add_Click({
    Log "TX  AT+CH1=0" "TX"
    $r = SendCmd "AT+CH1=0"
    Log "RX  $r" "RX"
    SetRelay $false
})

$btnClear.Add_Click({ $rtb.Clear() })

$form.Add_FormClosing({ Disconnect })
#endregion

#region Startup
$cfg = LoadSettings
Log "Racing Tech  USB Relay Controller  v1.0" "OK"
Log "────────────────────────────────────────────────────" "INFO"

$pts = [System.IO.Ports.SerialPort]::GetPortNames() | Sort-Object
$pts | ForEach-Object { [void]$cmbPort.Items.Add($_) }
if ($pts.Count -gt 0) {
    Log "Available COM ports: $($pts -join ', ')"
} else {
    Log "No COM ports detected. Connect device and click refresh (o)." "ERROR"
}

if ($cfg.Port) {
    $cmbPort.Text = $cfg.Port
    if ($pts -contains $cfg.Port) {
        Log "Last used port: $($cfg.Port) @ $($cfg.BaudRate) baud  -  click CONNECT or AUTO SCAN" "OK"
    } else {
        Log "Saved port $($cfg.Port) is not currently available." "ERROR"
    }
    if ($cfg.BaudRate -and $cmbBaud.Items.Contains([int]$cfg.BaudRate)) {
        $cmbBaud.SelectedItem = [int]$cfg.BaudRate
    }
}

SetConnected $false
Log "Click AUTO SCAN to detect relay automatically." "INFO"
#endregion

[void]$form.ShowDialog()
$form.Dispose()
