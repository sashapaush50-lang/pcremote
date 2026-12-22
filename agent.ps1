# PC Remote agent: hidden background process, no tray, no window. Kill only via Task Manager.
# Serves:  /hub (the dashboard, auto-detects subnets)  /json (data)  POST / (close a program)
$port  = 8765
$prefix = if ($env:PCREMOTE_PREFIX) { $env:PCREMOTE_PREFIX } else { "http://+:$port/" }
$token = (Get-Content (Join-Path $PSScriptRoot 'token.txt') -Raw).Trim()

# own LAN subnets (first 3 octets of each real IPv4) -> the hub scans these automatically
$subnets = Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.PrefixOrigin -in 'Dhcp','Manual' -and $_.IPAddress -notlike '169.254*' -and $_.IPAddress -ne '127.0.0.1' } |
    ForEach-Object { ($_.IPAddress -split '\.')[0..2] -join '.' } | Select-Object -Unique
$subnetsJs = '["' + (($subnets | ForEach-Object { $_ }) -join '","') + '"]'

$HUB = @'
<!doctype html><html lang=uk><meta charset=utf-8><meta name=viewport content="width=device-width,initial-scale=1">
<title>Мої ПК</title>
<style>
:root{color-scheme:dark}*{box-sizing:border-box}
body{font-family:system-ui,"Segoe UI",sans-serif;margin:0;background:#0f1115;color:#e6e8ec}
header{position:sticky;top:0;background:#0f1115;border-bottom:1px solid #222733;padding:14px 20px;display:flex;align-items:center;gap:14px;flex-wrap:wrap;z-index:5}
header h1{margin:0;font-size:20px;font-weight:650}
.meta{color:#8b93a1;font-size:13px}
.dot{display:inline-block;width:8px;height:8px;border-radius:50%;background:#2ecc71;margin-right:5px}
.dot.scan{background:#f1c40f;animation:p 1s infinite}@keyframes p{50%{opacity:.3}}
button.refresh{margin-left:auto;background:#1c2230;color:#cfd4dd;border:1px solid #2b3345;border-radius:8px;padding:7px 14px;font-size:13px;cursor:pointer}
button.refresh:hover{background:#242c3d}
main{padding:16px 20px;display:grid;grid-template-columns:repeat(auto-fill,minmax(340px,1fr));gap:16px;max-width:1400px}
.pc{background:#161a22;border:1px solid #232a37;border-radius:14px;overflow:hidden;transition:opacity .2s}
.pc.offline{opacity:.45}
.pc .hd{display:flex;align-items:baseline;gap:8px;padding:12px 14px;border-bottom:1px solid #222733}
.pc .hd b{font-size:16px}.pc .hd .ip{color:#8b93a1;font-size:12px;margin-left:auto}.pc .hd .off{color:#e74c3c;font-size:12px;font-weight:600}
ul.procs{list-style:none;margin:0;padding:6px 0;max-height:60vh;overflow:auto}
ul.procs li{display:flex;align-items:center;gap:10px;padding:8px 14px}ul.procs li:hover{background:#1b212c}
.pname{font-weight:600;font-size:14px;line-height:1.2}.ptitle{color:#8b93a1;font-size:12px;line-height:1.3;word-break:break-word}
.grow{flex:1;min-width:0}
.x{flex:none;width:30px;height:30px;border:0;border-radius:8px;background:#2a1618;color:#ff6b6b;font-size:16px;cursor:pointer}
.x:hover{background:#c0392b;color:#fff}.x:disabled{opacity:.4;cursor:default}
.empty{color:#8b93a1;font-size:13px;padding:14px}#none{color:#8b93a1;padding:30px 20px}
</style>
<header><h1>Мої ПК</h1><span class="meta" id=status><span class="dot scan"></span>пошук…</span>
<button class=refresh id=rescan>Сканувати мережу</button></header>
<main id=app></main>
<div id=none hidden>Жодного ПК не знайдено. Перевір, що агент встановлено і ти в тій самій мережі / Radmin VPN.</div>
<script>
const TOKEN="__TOKEN__", SUBNETS=__SUBNETS__;
const PORT=8765, PROBE_TIMEOUT=1200, CONCURRENCY=80, FAST_MS=4000, SCAN_MS=30000, MISS_OFF=2;
const esc=s=>String(s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const app=document.getElementById('app');
const machines=new Map();
async function getJson(ip){const r=await fetch(`http://${ip}:${PORT}/json?t=${TOKEN}`,{cache:"no-store",signal:AbortSignal.timeout(PROBE_TIMEOUT)});if(!r.ok)throw 0;return r.json();}
function makeCard(ip){const el=document.createElement('div');el.className='pc';
 el.innerHTML=`<div class=hd><b>…</b><span class=ip>${ip}</span></div><ul class=procs></ul>`;app.appendChild(el);
 const m={host:ip,online:true,misses:0,el,hostEl:el.querySelector('b'),ipEl:el.querySelector('.ip'),procsEl:el.querySelector('ul.procs'),sig:''};
 machines.set(ip,m);return m;}
function paint(m,data){m.host=data.host||m.host;m.hostEl.textContent=m.host;
 const sig=JSON.stringify(data.procs);if(sig===m.sig)return;m.sig=sig;const procs=data.procs||[];
 m.procsEl.innerHTML=procs.length?procs.map(p=>`<li data-id=${p.id}><div class="grow"><div class=pname>${esc(p.name)}</div><div class=ptitle>${esc(p.title)}</div></div><button class=x title="Закрити">✕</button></li>`).join(""):`<li class=empty>немає відкритих вікон</li>`;
 m.procsEl.querySelectorAll('li[data-id]').forEach(li=>{const id=+li.dataset.id;const name=li.querySelector('.pname').textContent;li.querySelector('.x').onclick=()=>kill(m,id,name,li);});}
function setOnline(m,on){if(m.online===on)return;m.online=on;m.el.classList.toggle('offline',!on);
 let off=m.el.querySelector('.hd .off');if(!on&&!off){off=document.createElement('span');off.className='off';off.textContent='offline';m.ipEl.before(off);}if(on&&off)off.remove();}
async function kill(m,id,name,li){if(!confirm(`Закрити «${name}» на ${m.host}?`))return;
 const ip=m.ipEl.textContent;li.querySelector('.x').disabled=true;li.style.opacity=.4;
 await fetch(`http://${ip}:${PORT}/?t=${TOKEN}`,{method:"POST",mode:"no-cors",headers:{"Content-Type":"application/x-www-form-urlencoded"},body:"kill="+id}).catch(()=>{});
 setTimeout(()=>refreshOne(ip),700);}
async function refreshOne(ip){const m=machines.get(ip);if(!m)return;
 try{paint(m,await getJson(ip));m.misses=0;setOnline(m,true);}catch{if(++m.misses>=MISS_OFF)setOnline(m,false);}}
async function refreshKnown(){await Promise.all([...machines.keys()].map(refreshOne));updateStatus(false);}
async function pool(items,n,fn){let i=0;const w=async()=>{while(i<items.length){const k=i++;await fn(items[k]);}};await Promise.all(Array.from({length:Math.min(n,items.length)},w));}
async function discover(){updateStatus(true);const ips=SUBNETS.flatMap(s=>Array.from({length:254},(_,i)=>`${s}.${i+1}`));
 await pool(ips,CONCURRENCY,async ip=>{if(machines.has(ip))return;try{const d=await getJson(ip);paint(makeCard(ip),d);}catch{}});updateStatus(false);}
function updateStatus(scanning){const on=[...machines.values()].filter(m=>m.online).length;
 document.getElementById('none').hidden=machines.size>0;
 document.getElementById('status').innerHTML=`<span class="dot${scanning?' scan':''}"></span>${on} онлайн · оновлено ${new Date().toLocaleTimeString()}`;}
document.getElementById('rescan').onclick=discover;
(async()=>{await discover();setInterval(refreshKnown,FAST_MS);setInterval(discover,SCAN_MS);})();
</script></html>
'@

$listener = [System.Net.HttpListener]::new()
$listener.Prefixes.Add($prefix)
$listener.Start()

function Send($res, $body, $type) {
    $b = [Text.Encoding]::UTF8.GetBytes($body)
    $res.ContentType = $type
    $res.Headers['Access-Control-Allow-Origin'] = '*'
    $res.OutputStream.Write($b, 0, $b.Length); $res.Close()
}
$enc = { [Net.WebUtility]::HtmlEncode($args[0]) }

while ($listener.IsListening) {
    try { $ctx = $listener.GetContext() } catch { break }
    $req = $ctx.Request; $res = $ctx.Response
    try {
        if ($req.QueryString['t'] -cne $token) { $res.StatusCode = 403; $res.Close(); continue }
        $path = $req.Url.AbsolutePath

        if ($req.HttpMethod -eq 'POST') {
            $body = [IO.StreamReader]::new($req.InputStream).ReadToEnd()
            if ($body -match '(^|&)kill=(\d+)') { Stop-Process -Id ([int]$Matches[2]) -Force -ErrorAction SilentlyContinue }
            $res.StatusCode = 204; $res.Close(); continue
        }

        if ($path -eq '/hub') {
            Send $res ($HUB.Replace('__TOKEN__', $token).Replace('__SUBNETS__', $subnetsJs)) 'text/html; charset=utf-8'; continue
        }

        $procs = Get-Process | Where-Object MainWindowTitle | Sort-Object ProcessName

        if ($path -eq '/json') {
            $items = $procs | ForEach-Object { @{ id = $_.Id; name = $_.ProcessName; title = $_.MainWindowTitle } }
            $json = @{ host = $env:COMPUTERNAME; procs = @($items) } | ConvertTo-Json -Depth 4 -Compress
            Send $res $json 'application/json; charset=utf-8'; continue
        }

        # any other GET -> send them to the hub
        $res.Redirect("/hub?t=$token"); $res.Close()
    } catch { try { $res.StatusCode = 500; $res.Close() } catch {} }
}
