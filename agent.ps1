# PC Remote agent: hidden background process, no tray. Serves a LAN page of windowed
# programs with a close button, plus /json for the local hub. Kill only via Task Manager.
$port   = 8765
$prefix = if ($env:PCREMOTE_PREFIX) { $env:PCREMOTE_PREFIX } else { "http://+:$port/" }  # override only for local testing
$token  = (Get-Content (Join-Path $PSScriptRoot 'token.txt') -Raw).Trim()

$listener = [System.Net.HttpListener]::new()
$listener.Prefixes.Add($prefix)
$listener.Start()

function Send($res, $body, $type) {
    $b = [Text.Encoding]::UTF8.GetBytes($body)
    $res.ContentType = $type
    $res.Headers['Access-Control-Allow-Origin'] = '*'   # let the hub page read /json cross-origin
    $res.OutputStream.Write($b, 0, $b.Length); $res.Close()
}
$enc = { [Net.WebUtility]::HtmlEncode($args[0]) }

while ($listener.IsListening) {
    try { $ctx = $listener.GetContext() } catch { break }
    $req = $ctx.Request; $res = $ctx.Response
    try {
        if ($req.QueryString['t'] -cne $token) { $res.StatusCode = 403; $res.Close(); continue }

        if ($req.HttpMethod -eq 'POST') {
            # POST + confirm only, so link/iframe prefetch can never close a program.
            $body = [IO.StreamReader]::new($req.InputStream).ReadToEnd()
            if ($body -match '(^|&)kill=(\d+)') { Stop-Process -Id ([int]$Matches[2]) -Force -ErrorAction SilentlyContinue }
            $res.Redirect("/?t=$token"); $res.Close(); continue
        }

        $procs = Get-Process | Where-Object MainWindowTitle | Sort-Object ProcessName

        if ($req.Url.AbsolutePath -eq '/json') {
            $items = $procs | ForEach-Object { @{ id = $_.Id; name = $_.ProcessName; title = $_.MainWindowTitle } }
            $json = @{ host = $env:COMPUTERNAME; procs = @($items) } | ConvertTo-Json -Depth 4 -Compress
            Send $res $json 'application/json; charset=utf-8'; continue
        }

        $rows = $procs | ForEach-Object {
            "<tr><td><b>$(& $enc $_.ProcessName)</b><br><small>$(& $enc $_.MainWindowTitle)</small></td>" +
            "<td><form method=post action='/?t=$token' onsubmit=""return confirm('Close $(& $enc $_.ProcessName)?')"">" +
            "<input type=hidden name=kill value=$($_.Id)><button>X</button></form></td></tr>"
        }
        Send $res @"
<!doctype html><meta name=viewport content="width=device-width,initial-scale=1">
<meta http-equiv=refresh content=10><title>$env:COMPUTERNAME</title>
<style>body{font-family:sans-serif;margin:12px}td{padding:8px 4px;border-bottom:1px solid #ddd}button{font-size:18px;padding:6px 14px;color:#fff;background:#c33;border:0;border-radius:6px}</style>
<h2>$env:COMPUTERNAME</h2><table width=100%>$($rows -join '')</table>
"@ 'text/html; charset=utf-8'
    } catch { try { $res.StatusCode = 500; $res.Close() } catch {} }
}
