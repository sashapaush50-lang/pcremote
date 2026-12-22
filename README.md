# PC Remote

Hidden background agent on each PC + one local dashboard (`hub.html`) that shows every PC,
the programs open on it, and a button to close each one.

## Setup (once)
1. Create a GitHub repo and upload `agent.ps1`, `launcher.ps1`, `bootstrap.ps1`, `uninstall.ps1`
   (public is fine — no secret lives in them).
2. On each PC, open an **admin** PowerShell and run (with YOUR repo):

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/OWNER/REPO/main/bootstrap.ps1))) -Repo 'OWNER/REPO' -Token '65f007b73fbc4d6e9fce78d5d276487c'
```

   It prints a line like `{ name: "DESKTOP-ABC", ip: "192.168.0.101" },` — paste it into the
   `PCS` list at the top of `hub.html`.
3. On your main PC, open `hub.html` in a browser. Auto-refreshes every 10 s.

## Stopping it
No tray icon, no window. Only way to stop: Task Manager → Details → `powershell.exe` whose
command line contains `PCRemote` → End task. It starts again at next login.
Remove for good: admin PowerShell → `irm https://raw.githubusercontent.com/OWNER/REPO/main/uninstall.ps1 | iex`

## Updates
Edit `agent.ps1` in the repo; every PC pulls the newest copy on its next start.

## Security
- Every request needs the token; wrong token → 403. Same token on all PCs and in `hub.html`.
- Closing is POST + confirm, so prefetch can't close anything.
- Plain HTTP, firewall rule private/domain only. **LAN only — never expose port 8765 to the internet.**
- Anyone with write access to the repo runs code on all your PCs.
