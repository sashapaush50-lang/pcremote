# PC Remote

Hidden background agent on each PC. It serves a dashboard at `http://localhost:8765/hub` that
shows every PC on your network (LAN + Radmin VPN), the programs open on each, and a button to
close any of them. The dashboard opens only on the machine itself (localhost) and the agent
auto-detects which subnets to scan.

## Install (once per PC)
Open any PowerShell and paste this. UAC pops up → Yes. It installs silently and the window closes.

```powershell
Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-WindowStyle','Hidden','-Command',"& ([scriptblock]::Create((irm 'https://raw.githubusercontent.com/sashapaush50-lang/pcremote/main/bootstrap.ps1'))) -Repo 'sashapaush50-lang/pcremote' -Token '65f007b73fbc4d6e9fce78d5d276487c'"
```

A desktop shortcut **"Мої ПК"** is created. Double-click it to open the dashboard
(= `http://localhost:8765/hub?t=<token>`). Install the agent on every PC you want to see/control;
open the dashboard only on your own machine.

## Stopping the agent
No tray, no window. Stop it only in Task Manager → Details → `powershell.exe` whose command line
contains `PCRemote` → End task. It starts again at next login.
Remove for good (admin PowerShell):
`irm https://raw.githubusercontent.com/sashapaush50-lang/pcremote/main/uninstall.ps1 | iex`

## Updates
Edit `agent.ps1` in the repo; every PC pulls the newest copy on its next start (restart the agent
or re-run the installer to apply now). The dashboard HTML lives inside `agent.ps1`.

## Security
- Every request needs the token; wrong token → 403. Same token on all PCs.
- The dashboard is bound to the token in the URL — don't share that URL/shortcut.
- Closing is a POST + confirm, so a prefetch can't close anything.
- Plain HTTP, firewall rule covers all profiles. **LAN / Radmin VPN only — never expose port 8765 to the internet.**
- Anyone with write access to the repo runs code on all your PCs.
