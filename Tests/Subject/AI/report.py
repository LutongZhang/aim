"""Build a standalone review of live replies, including rejected plans and missing subjects."""
import base64
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from html import escape
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile

src, dest = map(Path,sys.argv[1:])
cases = json.loads((src/'results.json').read_text())
def allplans(c): return c.get('plans',[])
raw = [p for c in cases for p in allplans(c)]
shown = [p for p in raw if p['shown']]
first = [p for p in shown if p['shownRank']==1]
sent = [c for c in cases if 'transport' in c]
complete = [c for c in sent if 'rawCount' in c]
model = ', '.join(sorted(set(str(c['transport'].get('responseModel','')) for c in complete))) or '无成功回包'
ok = lambda p: p.get('chainPass') is True
sources = {}
images = set()
for c in cases:
    c['sourceImage'] = c['prefix']+'-source.jpg'
    images.add(c['sourceImage'])
    sources[c['file']] = json.loads((Path('TestAssets')/c['file']).with_suffix('.json').read_text())
    for p in allplans(c):
        p.pop('trace',None)
        if p.get('prefix'):
            for key,tag in [('pickImage','pick'),('endImage','end')]:
                name = p['prefix']+'-'+tag+'.jpg'
                if (src/name).is_file(): p[key]=name;images.add(name)
with tempfile.TemporaryDirectory() as temp:
    def thumb(name):
        path=Path(temp)/name
        subprocess.run(['sips','-Z','510','-s','format','jpeg','-s','formatOptions','70',str(src/name),'--out',str(path)],check=True,capture_output=True)
        return name,'data:image/jpeg;base64,'+base64.b64encode(path.read_bytes()).decode()
    with ThreadPoolExecutor(max_workers=4) as pool: thumbs=dict(pool.map(thumb,sorted(images)))
summary=(f'{len(cases)} 次点击 · {len(sent)} 次真实请求 · {len(complete)} 个成功解析的模型回包 · '
         f'{sum(bool(c.get("shownCount")) for c in cases)} 次点击有可展示的 AI 推荐。')
def count(items):
    return '；'.join(f'{escape(k)} {v}' for k,v in Counter(items).most_common()) or '无'
body=f'''<h1>点选单个主体后，AI 推荐了什么</h1><p>{summary}</p>
<p>接口：OpenAI Responses · 服务端返回模型：{escape(model)}。方案均来自实际回包。本地候选不计入；以平面照片回放验证可裁切目标，需视差或改变机位的参考图单列。</p>
<table><thead><tr><th>阶段</th><th>实际结果</th></tr></thead><tbody>
<tr><td>模型提出 → App 可展示</td><td>{len(raw)} → {len(shown)} 个方案</td></tr>
<tr><td>可展示的首选</td><td>{len(first)} 个；全链路验证通过 {sum(map(ok,first))} 个</td></tr>
<tr><td>全部可展示方案</td><td>全链路通过 {sum(map(ok,shown))}；其中实际执行移动 {sum(ok(p) and bool(p.get('moving')) for p in shown)} 个</td></tr>
<tr><td>被客户端过滤</td><td>{count(p['status'] for p in raw if not p['shown'])}</td></tr>
<tr><td>展示后的回放状态</td><td>{count(p['status'] for p in shown)}</td></tr>
<tr><td>有主体框外的其他必选目标</td><td>{sum(bool(p.get('otherRequiredOutsideLock')) for p in shown)} / {len(shown)} 个可展示方案</td></tr>
<tr><td>仅一个必选锚点，且拍到推荐取景</td><td>{sum(ok(p) and len(p.get('requiredLabels',[]))==1 for p in shown)} 个（单个锚点是比单一人物多特征更严格的统计）</td></tr>
</tbody></table>'''
sources_html=''.join(f'<li><a href="{escape(m["source"],quote=True)}">{escape(m["title"])}</a> · {escape(m["artist"])} · {escape(m["license"])}</li>' for m in sources.values())
payload=json.dumps(dict(cases=cases,images=thumbs),ensure_ascii=False,separators=(',',':')).replace('<','\\u003c')
page='''<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Aim · AI 单主体构图实测</title>
<style>*{box-sizing:border-box}body{max-width:1160px;margin:auto;padding:24px;background:#f7f7f2;color:#20271f;font:16px/1.6 system-ui,sans-serif}h1,h2{line-height:1.3}h1{font-size:clamp(24px,4vw,38px)}h2{font-size:21px}a{color:#21583f}td,th{padding:5px 12px;text-align:left;border-bottom:1px solid #c5cbbc}table{border-collapse:collapse;width:100%}select{font:inherit;max-width:100%;padding:4px}label{display:inline-block;margin:4px 8px 4px 0}.photos{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:12px}figure{margin:0}.box{position:relative}.box img{width:100%;display:block}.box svg{position:absolute;inset:0;width:100%;height:100%}figcaption,small{color:#475545}details{margin:18px 0}summary{cursor:pointer}#why{white-space:pre-wrap}.pill{font-weight:650}@media(max-width:680px){body{padding:12px}.photos{grid-template-columns:1fr}td,th{padding:4px;font-size:14px}}</style>
__BODY__<h2>逐图查看</h2><label>场景 <select id="scene"></select></label><label>模型原始方案 <select id="plan"></select></label><p id="status" class="pill"></p><p id="why"></p>
<label><input type="checkbox" id="marks" checked>标记：原图白线为实际点选锁，绿线为人工标注，黄点为点击；未展示方案的预览以虚线画在原图上。</label>
<div class="photos"><figure><figcaption>原图与点击</figcaption><div class="box" id="orig"></div></figure><figure><figcaption>模型的推荐取景</figcaption><div id="pick"></div></figure><figure><figcaption>引导就绪的模拟成片</figcaption><div id="end"></div></figure></div>
<p id="metric"></p><p id="req"></p><details><summary>口径与限制</summary><p>同一批 28 张静态照片，30 次点击。未锁定不发图；有框但未达到人工门槛的点击仍会发送，并保留其失败。请求上传完整视场的 JPEG（最长边 1000 像素）和实测主体框，不提供人工标注。每个模型方案依次通过协议、人物保护、点选绑定和人像三分校验，再在测试镜头上核对视野。只有达到了「就绪」才生成末帧图。</p><p>全链路通过要求：初次与稳定帧框达到既有类别 IoU 门槛，推荐与成片各保留 ≥98% 人工标注主体，成片中心偏差 ≤5%、视野偏差 ≤4%、终帧主体 IoU ≥0.50；非原景需实际执行移动。模型首案和第一个通过客户端过滤的方案分开标注。参考机位是估计图，不算已复现。回放不含真实视差、快门或人工审美投票。框外其他必选目标按与点选框完全不相交计数。</p></details><details><summary>照片署名</summary><ul>__CREDITS__</ul></details>
<details id="blind"><summary>盲比原图与 AI 首选：哪张更好看？</summary><p>仅比较客户端首选为裁切且改变了取景的照片。左右随机；投票后揭晓。这里判断目标图的视觉偏好，不代表真机能拍到。票数只存在本次页面中。</p><p id="bcount"></p><div style="display:grid;grid-template-columns:1fr 1fr;gap:12px"><figure><figcaption>左图</figcaption><div id="bleft"></div></figure><figure><figcaption>右图</figcaption><div id="bright"></div></figure></div><p><button id="voteL">左图更好</button> <button id="voteT">平局</button> <button id="voteR">右图更好</button> <button id="bnext" disabled>下一张</button></p><p id="bout"></p></details>
<script type="application/json" id="data">__JSON__</script><script>
const {cases,images}=JSON.parse(document.getElementById('data').textContent),$=k=>document.getElementById(k);
cases.forEach((c,i)=>$('scene').add(new Option(c.prefix+' · '+c.name,i)));function img(id,key,empty){const e=$(id);e.replaceChildren();if(!images[key]){e.textContent=empty;return}const im=new Image();im.alt=id;im.src=images[key];im.style.width='100%';e.append(im)}
function change(){const c=cases[+$('scene').value];$('plan').replaceChildren();for(const [n,p] of (c.plans||[]).entries())$('plan').add(new Option('#'+p.rank+' '+p.title+(p.shown?' · 展示 #'+p.shownRank:' · 未展示'),n));render()}
function render(){const c=cases[+$('scene').value],p=(c.plans||[])[+$('plan').value];$('status').textContent=c.status+(p?' ｜ '+p.status:'');$('why').textContent=p?(p.reason||'')+' ｜ 首锚点：'+(p.primaryLabel||'—')+'；必选：'+(p.requiredLabels||[]).join('、'):'';
img('orig',c.sourceImage,''); img('pick',p?.pickImage,p?'未进入客户端展示列表':'无 AI 方案');img('end',p?.endImage,'没有经引导就绪的成片');
if($('marks').checked){const ns='http://www.w3.org/2000/svg',s=document.createElementNS(ns,'svg');s.setAttribute('viewBox','0 0 1000 1000');s.setAttribute('preserveAspectRatio','none');for(const [v,col,dash] of [[c.expected,'#32f08c',false],[c.locked,'#fff',false],[p&&!p.shown?p.window:null,'#ffde59',true]]){if(!v)continue;const r=document.createElementNS(ns,'rect');for(const [k,x] of Object.entries({x:v[0]*1000,y:v[1]*1000,width:(v[2]-v[0])*1000,height:(v[3]-v[1])*1000,fill:'none',stroke:col,'stroke-width':2,'vector-effect':'non-scaling-stroke','stroke-dasharray':dash?'7 4':'none'}))r.setAttribute(k,x);s.append(r)}const pt=document.createElementNS(ns,'circle');for(const [k,x] of Object.entries({cx:c.tap[0]*1000,cy:c.tap[1]*1000,r:9,fill:'#ffcf38',stroke:'#322300'}))pt.setAttribute(k,x);s.append(pt);$('orig').append(s)}
const n=x=>x==null?'—':Number(x).toFixed(3);$('metric').textContent='点击 IoU '+n(c.iou)+(p?' · 模型首锚 IoU '+n(p.rawPrimaryIoU)+' · 推荐内保留 '+n(p.retained)+' · 终帧 IoU '+n(p.liveIoU)+' · 中心误差 '+n(p.error)+' · 移动 '+((p.steps||[]).join(' → ')||'无'):'');$('req').textContent=c.transport?'HTTP '+c.transport.http+' · '+(c.transport.responseID||c.transport.requestID||'未返回 ID'):'未调用服务'}
$('scene').onchange=change;$('plan').onchange=render;$('marks').onchange=render;change()
const ballot=cases.flatMap(c=>{const p=(c.plans||[]).find(p=>p.shownRank===1);return p?.preview==='crop'&&p.window[2]-p.window[0]<.999&&p.pickImage?[{c,p,left:Math.random()<.5}]:[]});
let bi=0;const votes={ai:0,original:0,tie:0};function ballotView(){if(!ballot.length){$('blind').hidden=true;return}const {c,p,left}=ballot[bi];img('bleft',left?p.pickImage:c.sourceImage,'');img('bright',left?c.sourceImage:p.pickImage,'');$('bcount').textContent='第 '+(bi+1)+' / '+ballot.length+' 组';$('bout').textContent='';for(const k of ['voteL','voteR','voteT'])$(k).disabled=false;$('bnext').disabled=true}
function vote(which){const {c,p,left}=ballot[bi];const key=which==='tie'?'tie':((which==='left')===left?'ai':'original');votes[key]++;$('bout').textContent=c.name+' · '+p.title+'：AI 首选在'+(left?'左侧':'右侧')+'。累计：AI '+votes.ai+'，原图 '+votes.original+'，平局 '+votes.tie+'。';for(const k of ['voteL','voteR','voteT'])$(k).disabled=true;$('bnext').disabled=bi+1>=ballot.length}
$('voteL').onclick=()=>vote('left');$('voteR').onclick=()=>vote('right');$('voteT').onclick=()=>vote('tie');$('bnext').onclick=()=>{bi++;ballotView()};ballotView()
</script></html>'''
dest.parent.mkdir(parents=True,exist_ok=True)
dest.write_text(page.replace('__BODY__',body).replace('__CREDITS__',sources_html).replace('__JSON__',payload),encoding='utf-8')
# Preserve the exact model output text and only the transport fields needed for
# offline replay. Never archive request bodies, authorization, or image uploads.
with zipfile.ZipFile(dest.with_name('replies.zip'),'w',zipfile.ZIP_DEFLATED) as archive:
    for c in sent:
        prefix=c['prefix'];meta=c['transport']
        archive.writestr(prefix+'-transport.json',json.dumps(meta,ensure_ascii=False))
        path=src/(prefix+'-response.json')
        if not path.exists(): continue
        obj=json.loads(path.read_bytes())
        if meta['http']!=200:
            safe={'error':{'code':meta.get('error','provider_error')}}
        else:
            safe={k:obj[k] for k in ('id','status','model','usage') if k in obj}
            safe['output']=[{'content':[{k:part[k] for k in ('type','text') if k in part}
                              for part in msg.get('content',[]) if part.get('type') in ('output_text','refusal')]}
                            for msg in obj.get('output',[])]
        archive.writestr(prefix+'-response.json',json.dumps(safe,ensure_ascii=False))
print(summary,model)
