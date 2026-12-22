# Run ONCE per PC, as admin. Installs a hidden agent (no window, no tray), opens the LAN port
# on ALL network profiles, and self-updates agent.ps1 from GitHub on every launch.
param(
    [Parameter(Mandatory)][string]$Repo,    # "owner/name"
    [Parameter(Mandatory)][string]$Token,   # same string on every PC
    [string]$Branch = 'main',
    [switch]$Hub                             # create the desktop dashboard shortcut (only on your own PC)
)
$ErrorActionPreference = 'Stop'
$Port = 8765
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
      ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this in an elevated PowerShell (Run as administrator).'
}
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$raw = "https://raw.githubusercontent.com/$Repo/$Branch"
$dir = Join-Path $env:ProgramData 'PCRemote'
New-Item -ItemType Directory -Force $dir | Out-Null

# stop any previous instance so a re-run cleanly replaces it
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -match 'PCRemote\\(launcher|agent)\.ps1' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

$raw          | Set-Content (Join-Path $dir 'repo.txt')  -Encoding ascii
$Token.Trim() | Set-Content (Join-Path $dir 'token.txt') -Encoding ascii
Invoke-WebRequest "$raw/launcher.ps1" -UseBasicParsing -OutFile (Join-Path $dir 'launcher.ps1')
Invoke-WebRequest "$raw/agent.ps1"    -UseBasicParsing -OutFile (Join-Path $dir 'agent.ps1')

# wscript runs the hidden PowerShell with NO console flash (window style 0, no wait)
$vbs = 'CreateObject("WScript.Shell").Run "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ""' + "$dir\launcher.ps1" + '""", 0, False'
$vbs | Set-Content (Join-Path $dir 'launcher.vbs') -Encoding ascii

# bind without admin + let the LAN in on EVERY profile (Radmin VPN counts as Public)
cmd /c "netsh http delete urlacl url=http://+:$Port/" 2>$null | Out-Null
cmd /c "netsh http add urlacl url=http://+:$Port/ sddl=D:(A;;GX;;;WD)" | Out-Null
netsh advfirewall firewall delete rule name="PC Remote" 2>$null | Out-Null
netsh advfirewall firewall add rule name="PC Remote" dir=in action=allow protocol=TCP localport=$Port profile=any | Out-Null

$run = "wscript.exe `"$dir\launcher.vbs`""
New-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run' -Name PCRemote -Value $run -PropertyType String -Force | Out-Null

Start-Process wscript.exe "`"$dir\launcher.vbs`""

# Desktop shortcut that opens the dashboard on THIS machine only (localhost) — only with -Hub.
if ($Hub) {
    $hubUrl = "http://localhost:$Port/hub?t=$($Token.Trim())"
    $lnk = Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) 'Мої ПК.url'
    "[InternetShortcut]`r`nURL=$hubUrl" | Set-Content $lnk -Encoding ascii
    Write-Host "PC Remote installed on $env:COMPUTERNAME. Open the 'Мої ПК' shortcut on the desktop."
} else {
    Write-Host "PC Remote agent installed on $env:COMPUTERNAME (background only, no shortcut)."
}
