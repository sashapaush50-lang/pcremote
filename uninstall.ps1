# Run as admin to remove PC Remote from this PC.
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -match 'PCRemote\\(launcher|agent)\.ps1' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Remove-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run' -Name PCRemote -ErrorAction SilentlyContinue
cmd /c "netsh http delete urlacl url=http://+:8765/" 2>$null | Out-Null
netsh advfirewall firewall delete rule name="PC Remote" 2>$null | Out-Null
Remove-Item (Join-Path $env:ProgramData 'PCRemote') -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "PC Remote removed from $env:COMPUTERNAME."
