# Run ONCE per PC, as admin. Downloads the launcher, sets autostart, opens the LAN port.
# After this, every launch self-updates agent.ps1 from GitHub.
param(
    [Parameter(Mandatory)][string]$Repo,    # "owner/name"
    [Parameter(Mandatory)][string]$Token,   # same string on every PC
    [string]$Branch = 'main'
)
$Port = 8765   # fixed: agent.ps1 listens on 8765
$ErrorActionPreference = 'Stop'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
      ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this in an elevated PowerShell (Run as administrator).'
}
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$raw = "https://raw.githubusercontent.com/$Repo/$Branch"
$dir = Join-Path $env:ProgramData 'PCRemote'
New-Item -ItemType Directory -Force $dir | Out-Null

$raw          | Set-Content (Join-Path $dir 'repo.txt')  -Encoding ascii
$Token.Trim() | Set-Content (Join-Path $dir 'token.txt') -Encoding ascii
Invoke-WebRequest "$raw/launcher.ps1" -UseBasicParsing -OutFile (Join-Path $dir 'launcher.ps1')
Invoke-WebRequest "$raw/agent.ps1"    -UseBasicParsing -OutFile (Join-Path $dir 'agent.ps1')

# Let the listener bind without admin, and let the LAN in on the private/domain profile only.
cmd /c "netsh http delete urlacl url=http://+:$Port/" 2>$null | Out-Null
cmd /c "netsh http add urlacl url=http://+:$Port/ sddl=D:(A;;GX;;;WD)" | Out-Null
netsh advfirewall firewall delete rule name="PC Remote" 2>$null | Out-Null
netsh advfirewall firewall add rule name="PC Remote" dir=in action=allow protocol=TCP localport=$Port profile=private,domain | Out-Null

$run = "powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$dir\launcher.ps1`""
New-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run' -Name PCRemote -Value $run -PropertyType String -Force | Out-Null

Start-Process powershell "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$dir\launcher.ps1`""
$ip = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.PrefixOrigin -in 'Dhcp','Manual' -and $_.IPAddress -notlike '169.254*' } | Select-Object -First 1).IPAddress
Write-Host "PC Remote installed on $env:COMPUTERNAME (hidden, no tray; stop it in Task Manager)."
Write-Host "Add this line to hub.html PCS list:  { name: `"$env:COMPUTERNAME`", ip: `"$ip`" },"
