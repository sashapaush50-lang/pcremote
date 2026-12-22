# Autostart entry. Pulls the newest agent.ps1 from GitHub, caches it, runs the cache.
# Offline or GitHub down -> runs the last cached copy, so the tray always comes up.
$dir = Join-Path $env:ProgramData 'PCRemote'
$raw = (Get-Content (Join-Path $dir 'repo.txt') -Raw).Trim()   # e.g. https://raw.githubusercontent.com/owner/name/main
$cache = Join-Path $dir 'agent.ps1'
try {
    Invoke-WebRequest "$raw/agent.ps1" -UseBasicParsing -TimeoutSec 15 -OutFile "$cache.new"
    Move-Item "$cache.new" $cache -Force
} catch { }   # keep whatever is cached
if (Test-Path $cache) { & $cache }
