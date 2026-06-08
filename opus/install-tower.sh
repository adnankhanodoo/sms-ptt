#!/bin/bash
# SMS IoT PTT - Opus Tower (2G/3G — 16kbps)
set -e
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
log()  { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
info() { echo -e "${BLUE}[→]${NC} $1"; }

echo ""
echo "╔══════════════════════════════════════════╗"
echo "║   SMS IoT PTT - Opus Tower Setup         ║"
echo "║   Best for: 2G/3G slow network           ║"
echo "║   Bitrate: 16kbps | Latency: ~150ms      ║"
echo "╚══════════════════════════════════════════╝"
echo ""

if ! command -v node &>/dev/null; then
  curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
  sudo apt-get install -y nodejs
fi
log "Node.js $(node --version)"

sudo apt-get install -y -qq ffmpeg
log "FFmpeg installed"

DIR="$HOME/sms-ptt-opus"
mkdir -p "$DIR" && cd "$DIR"
log "Install dir: $DIR"

cat > package.json << 'EOF'
{"name":"sms-ptt-opus","version":"1.0.0","dependencies":{"ws":"^8.0.0"}}
EOF

cat > server.js << 'EOF'
const WebSocket=require('ws'),http=require('http'),fs=require('fs'),path=require('path'),{spawn}=require('child_process');
const PORT=8090;
const httpServer=http.createServer((req,res)=>{
  fs.readFile(path.join(__dirname,'client.html'),(err,data)=>{
    if(err){res.writeHead(404);res.end('Not found');return;}
    res.writeHead(200,{'Content-Type':'text/html','Cache-Control':'no-cache'});res.end(data);
  });
});
const wss=new WebSocket.Server({server:httpServer});
wss.on('connection',(ws,req)=>{
  console.log(`[${new Date().toLocaleTimeString()}] Client: ${req.socket.remoteAddress}`);
  const ffmpeg=spawn('ffmpeg',['-re','-f','webm','-i','pipe:0','-f','alsa','-ar','16000','-ac','1','default']);
  ffmpeg.stderr.on('data',()=>{});
  ffmpeg.on('exit',code=>console.log(`ffmpeg exited: ${code}`));
  ws.on('message',data=>{if(ffmpeg.stdin.writable)ffmpeg.stdin.write(Buffer.from(data));});
  ws.on('close',()=>{try{ffmpeg.stdin.end();}catch(e){}ffmpeg.kill();});
  ws.on('error',()=>{});
});
httpServer.listen(PORT,'0.0.0.0',()=>console.log(`\n🗼  SMS IoT PTT (Opus 16kbps) on http://0.0.0.0:${PORT}\n`));
EOF

cat > client.html << 'HTMLEOF'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><title>SMS IoT PTT</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
*{margin:0;padding:0;box-sizing:border-box}
body{font-family:'Segoe UI',sans-serif;background:#0f1117;color:#e0e0e0;display:flex;align-items:center;justify-content:center;height:100vh;user-select:none}
.card{background:#1a1d27;border:1px solid #2a2d3a;border-radius:16px;padding:40px;text-align:center;width:320px}
h1{font-size:22px;color:#fff;margin-bottom:6px}.sub{font-size:13px;color:#666;margin-bottom:32px}
.btn{width:160px;height:160px;border-radius:50%;border:none;cursor:pointer;font-size:56px;display:flex;align-items:center;justify-content:center;margin:0 auto 24px;transition:all 0.1s;touch-action:none;outline:none}
.btn.idle{border:3px solid #333;background:#1e2130}
.btn.ready{border:3px solid #22c55e;background:#0f2a1a;box-shadow:0 0 24px #22c55e55}
.btn.active{border:3px solid #ef4444;background:#2a0f0f;box-shadow:0 0 40px #ef444499;transform:scale(0.94)}
.btn:disabled{opacity:.35;cursor:not-allowed}
.lbl{font-size:16px;font-weight:600;margin-bottom:4px}.hint{font-size:11px;color:#444;margin-bottom:24px}
.dots{display:flex;gap:16px;justify-content:center;margin-bottom:16px}
.di{display:flex;align-items:center;gap:6px;font-size:12px;color:#666}
.dot{width:8px;height:8px;border-radius:50%;background:#333}
.dot.g{background:#22c55e;box-shadow:0 0 6px #22c55e}.dot.r{background:#ef4444;box-shadow:0 0 8px #ef4444}
.log{background:#0f1117;border-radius:8px;padding:8px;font-size:11px;color:#555;text-align:left;max-height:80px;overflow-y:auto;font-family:monospace}
.ok{color:#22c55e}.info{color:#3b82f6}.warn{color:#f59e0b}
</style>
</head>
<body>
<div class="card">
  <h1>📱 SMS IoT PTT</h1>
  <p class="sub">2G/3G — Press and hold to speak</p>
  <button class="btn idle" id="btn" disabled>🎙️</button>
  <div class="lbl" id="lbl">Starting...</div>
  <div class="hint" id="hint">Please wait</div>
  <div class="dots">
    <div class="di"><div class="dot" id="dM"></div><span>Mic</span></div>
    <div class="di"><div class="dot" id="dC"></div><span>Tower</span></div>
    <div class="di"><div class="dot" id="dP"></div><span>PTT</span></div>
  </div>
  <div class="log" id="log"></div>
</div>
<script>
let ws,stream,recorder,connected=false;
function L(m,t){const e=document.getElementById('log'),d=document.createElement('div');d.className=t||'';d.textContent='['+new Date().toLocaleTimeString()+'] '+m;e.appendChild(d);e.scrollTop=e.scrollHeight;}
function D(id,c){document.getElementById(id).className='dot'+(c?' '+c:'');}
function UI(bc,l,h,en){const b=document.getElementById('btn');b.className='btn '+bc;b.disabled=!en;document.getElementById('lbl').textContent=l;document.getElementById('hint').textContent=h;}
function connectWS(){
  ws=new WebSocket('ws://'+location.hostname+':8090');ws.binaryType='arraybuffer';
  ws.onopen=()=>{connected=true;D('dC','g');UI('ready','Hold to Talk','Press and hold',true);L('Tower connected','ok');};
  ws.onclose=()=>{connected=false;D('dC','');UI('idle','Reconnecting...','Please wait',false);L('Reconnecting...','warn');setTimeout(connectWS,2000);};
  ws.onerror=()=>{};
}
async function init(){
  try{
    stream=await navigator.mediaDevices.getUserMedia({audio:{echoCancellation:true,noiseSuppression:true,autoGainControl:true}});
    D('dM','g');L('Mic ready','ok');connectWS();
  }catch(e){L('Mic error: '+e.message,'warn');}
}
function pttOn(){
  if(!connected||!stream)return;
  const mime=MediaRecorder.isTypeSupported('audio/webm;codecs=opus')?'audio/webm;codecs=opus':'audio/webm';
  recorder=new MediaRecorder(stream,{mimeType:mime,audioBitsPerSecond:16000});
  recorder.ondataavailable=e=>{if(e.data.size>0&&ws.readyState===1)e.data.arrayBuffer().then(b=>ws.send(b));};
  recorder.start(100);
  D('dP','r');UI('active','🔴 Transmitting','Release to stop',true);L('PTT ON — 16kbps Opus','info');
}
function pttOff(){
  if(recorder&&recorder.state!=='inactive')recorder.stop();
  D('dP','');if(connected)UI('ready','Hold to Talk','Press and hold',true);L('PTT OFF','info');
}
const B=document.getElementById('btn');
B.addEventListener('mousedown',pttOn);B.addEventListener('mouseup',pttOff);B.addEventListener('mouseleave',pttOff);
B.addEventListener('touchstart',e=>{e.preventDefault();pttOn();},{passive:false});
B.addEventListener('touchend',e=>{e.preventDefault();pttOff();},{passive:false});
document.addEventListener('keydown',e=>{if(e.code==='Space'&&!e.repeat){e.preventDefault();pttOn();}});
document.addEventListener('keyup',e=>{if(e.code==='Space'){e.preventDefault();pttOff();}});
init();
</script>
</body>
</html>
HTMLEOF

npm install --silent
log "Dependencies installed"

mkdir -p ~/.config/systemd/user
cat > ~/.config/systemd/user/sms-ptt.service << SVCEOF
[Unit]
Description=SMS IoT PTT Tower (Opus)
After=network.target
[Service]
WorkingDirectory=${DIR}
ExecStart=/usr/bin/node server.js
Restart=always
RestartSec=5
[Install]
WantedBy=default.target
SVCEOF

systemctl --user daemon-reload
systemctl --user enable --now sms-ptt
sudo loginctl enable-linger "$USER" 2>/dev/null || true

TOWER_IP=$(hostname -I | awk '{print $1}')
echo ""
log "Opus Tower complete! Client URL: http://$TOWER_IP:8090"
