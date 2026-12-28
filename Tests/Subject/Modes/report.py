"""Offline report for run.sh --tap-modes OUT; retain test failures and image credits."""
import base64
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import hashlib
from html import escape
import json
from pathlib import Path
import subprocess
import sys
import tempfile

folder, dest = map(Path, sys.argv[1:3])
data = json.loads((folder/'modes.json').read_text())
cases = data['cases']
origins = ('推荐','强选候选','指定参考框')
modes = [r['mode'] for r in data['coverage']]

def reason(c, r):
    why = []
    if not c['recognized']: why.append('首次识别未达标（'+str(c.get('detectedKind','未检出'))+'，IoU '+format(c['iou'],'.3f')+'）')
    if c.get('lockedIoU',0) < c['minimumIoU']: why.append('稳定帧主体定位未达标')
    if r.get('retained',1) < .98: why.append('参考主体被截断')
    if not r.get('matched'): why.append(r['status'])
    return '；'.join(why) or r['status']

samples=[]; thumbs={}; files=set(); credits={}
for c in cases:
    p=c['prefix']+'-source.jpg'; files.add(p)
    meta=json.loads((Path('TestAssets')/c['file']).with_suffix('.json').read_text())
    credits[c['file']]=meta
    for r in c.get('trials',[]):
        if r['source'] not in origins or r['title'] not in modes: raise ValueError(r)
        pick=r['prefix']+'-pick.jpg' if 'goal' in r else None
        end=r['prefix']+'-end.jpg' if 'liveIoU' in r else None
        files.update(k for k in (pick,end) if k)
        samples.append(dict(scene=c['name'],title=r['title'],origin=r['source'],rank=r['rank'],ok=r['pass'],
            note=r['note'],reason=reason(c,r),tap=c['tap'],expected=c['expected'],box=c.get('box'),
            score=r.get('vision'),goal=r.get('goal'),end=r.get('end'),error=r.get('error'),live=r.get('liveIoU'),
            iou=c['iou'],moving=r.get('moving'),steps=r.get('steps',[]),images=[p,pick,end]))
with tempfile.TemporaryDirectory() as td:
    def compact(name):
        output=Path(td)/name
        subprocess.run(['sips','-Z','500','-s','format','jpeg','-s','formatOptions','68',str(folder/name),'--out',str(output)],
                       check=True,stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
        content=output.read_bytes(); key=hashlib.sha256(content).hexdigest()[:20]
        return name,key,'data:image/jpeg;base64,'+base64.b64encode(content).decode()
    images={}
    with ThreadPoolExecutor(max_workers=4) as workers:
        for name,key,uri in workers.map(compact,sorted(files)): thumbs[name]=key; images[key]=uri
for r in samples: r['images']=[thumbs[k] if k else None for k in r['images']]

def fraction(group): return f"{sum(s['ok'] for s in group)}/{len(group)}" if group else '—'
matrix=[]
for name in modes:
    group=[s for s in samples if s['title']==name]
    matrix.append('<tr><th>'+name+'</th>'+''.join('<td>'+fraction([s for s in group if s['origin']==k])+'</td>' for k in origins)+
        '<td>'+fraction(group)+'</td><td>'+fraction([s for s in group if s['moving']])+'</td></tr>')
matrix.append('<tr><th>合计</th>'+''.join('<td>'+fraction([s for s in samples if s['origin']==k])+'</td>' for k in origins)+
              '<td>'+fraction(samples)+'</td><td>'+fraction([s for s in samples if s['moving']])+'</td></tr>')
misses='、'.join(escape(c['name']) for c in cases if not c.get('trials')) or '无'
sources=''.join('<li><a href="'+escape(m['source'],quote=True)+'">'+escape(m['title'])+'</a> · '+escape(m['artist'])+' · '+
                ('<a href="'+escape(m['terms'],quote=True)+'">'+escape(m['license'])+'</a>' if m.get('terms') else escape(m['license']))+'</li>'
                for m in credits.values())
summary=f"{len(credits)} 张实拍照片 · {len(cases)} 次点击 · 首次识别达标 {sum(c['recognized'] for c in cases)}/{len(cases)} · 逐候选回放通过 {fraction(samples)}。"
payload=json.dumps(dict(samples=samples,images=images,modes=modes,origins=origins),ensure_ascii=False,separators=(',',':')).replace('<','\\u003c')
page='''<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Aim · 点击单主体构图模式实测</title><style>*{box-sizing:border-box}body{margin:0 auto;max-width:1250px;background:#f6f5ef;color:#202820;padding:28px;font:16px/1.65 system-ui,sans-serif}header{padding:10px 0 18px;border-bottom:2px solid #386044}h1{font-size:clamp(25px,4vw,40px);line-height:1.2}h2{font-size:21px}a{color:#1d6240}table{border-collapse:collapse;width:100%;text-align:left}td,th{border-bottom:1px solid #c8cfc5;padding:4px 8px;font-variant-numeric:tabular-nums}tbody tr:last-child{font-weight:bold}select,button{font:inherit;color:inherit;padding:5px 8px;margin:2px;border:1px solid #97a798;background:white;border-radius:5px}.pics{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:10px}figure{margin:0}figure img{display:block;width:100%;height:auto}figcaption,small{color:#48594c}section,details{margin:18px 0}summary{cursor:pointer;font-weight:600}.pic{background:#ddd;position:relative}.pic svg{position:absolute;inset:0;width:100%;height:100%;pointer-events:none}label{display:inline-block;margin:2px 8px 2px 0}#choice{max-width:100%}#status{font-weight:650}#case{border-top:1px solid #b4bfb4;padding-top:12px}@media(max-width:680px){body{padding:12px}td,th{font-size:12px;padding:4px 2px}.pics{grid-template-columns:1fr}.pics img{max-height:none}}</style>
<header><small>Aim / 本地点选 / 实景回放</small><h1>点一个主体，逐个选构图</h1><p>__SUMMARY__</p></header>
<h2>覆盖矩阵</h2><p>每格为通过/实际试选次数。推荐指本次运行中界面实际可选的方案（含横滑卡片），强选候选来自真正的合格候选池；指定参考框由测试预先定义。后两类不算推荐命中。</p>
<table><thead><tr><th>标题</th><th>推荐</th><th>强选候选</th><th>指定参考框</th><th>全部</th><th>其中需移动</th></tr></thead><tbody>__TABLE__</tbody></table>
<p>未形成任何拍摄方案的点击：__MISSES__。这些计入点击分母，不虚构为某种模式的拍摄尝试。</p>
<h2>逐图核对</h2><label>构图 <select id="mode"></select></label><label>来源 <select id="origin"></select></label><label>结果 <select id="result"><option>全部</option><option>仅失败</option><option>仅通过</option></select></label>
<section><label>场景 <select id="choice"></select></label><button id="prev">上一项</button><button id="next">下一项</button> <span id="total"></span></section>
<section id="case"><h2 id="title"></h2><p id="status"></p><p id="note"></p><label><input type="checkbox" id="marks" checked>原图显示点击点（黄）、标注框（绿）、识别框（白）</label>
<div class="pics" id="pics"></div><p id="measure"></p></section>
<details><summary>验收口径与未测内容</summary><p>点选类别正确，首次和稳定帧 IoU 达到人物/宠物 0.80、普通物体 0.50 的原有门槛；候选保留标注框至少 98%。只有引导报告就绪、最终取景中心每轴误差 ≤5%、视野偏差 ≤4%、终帧主体 IoU ≥0.50，且非原景确实执行了移动，才算全链路通过。无可信主体不代填人工框。失败样本保留，未就绪不提供假成片。</p><p>每个候选独立起步；非原景从目标水平偏移约 8%，按提示每步移动取景宽度的 3.5%，最多 10 步。测试主摄模型支持 1× 至 1.6× 及 2×，光照和姿态固定。照片裁取模拟运动，不包含真实视差、换镜和相册快门。模式名及右侧美学分来自算法/指定方案；图像能对齐不等于构图语义正确或真人更喜欢。</p></details>
<details><summary>素材来源与署名</summary><p>照片为原作的缩放和裁切，按对应许可使用。报告在本地展示。</p><ul>__SOURCES__</ul></details>
<script type="application/json" id="payload">__DATA__</script><script>
const {samples,images,modes,origins}=JSON.parse(document.getElementById('payload').textContent), $=id=>document.getElementById(id);
const option=(s,text,value=text)=>s.add(new Option(text,value)); for(const [id,items] of [['mode',modes],['origin',origins]]){option($(id),'全部');for(const k of items)option($(id),k)}
let visible=[],idx=0;const f=(n,d=3)=>n==null?'—':Number(n).toFixed(d);
function filter(){visible=samples.filter(r=>($('mode').value==='全部'||r.title===$('mode').value)&&($('origin').value==='全部'||r.origin===$('origin').value)&&($('result').value==='全部'||r.ok===($('result').value==='仅通过')));idx=0;$('choice').replaceChildren();visible.forEach((r,i)=>option($('choice'),r.scene+' · '+r.title+' · '+r.origin+(r.rank?' #'+r.rank:''),String(i)));draw()}
function draw(){$('total').textContent=visible.length?((idx+1)+' / '+visible.length+' 项'):'无此组合'; $('case').hidden=!visible.length;$('prev').disabled=idx<=0;$('next').disabled=idx+1>=visible.length;if(!visible.length)return;const r=visible[idx];$('choice').value=String(idx);$('title').textContent=r.scene+' · '+r.title;
$('status').textContent=(r.ok?'通过':'未通过')+'｜'+r.origin+(r.rank?' · 第 '+r.rank+' 位':'')+'｜'+(r.moving==null?'未执行':r.moving?'需要移动':'静止原景');$('note').textContent=r.note+' '+r.reason;$('pics').replaceChildren();
for(const [i,caption] of ['原图与点选','目标构图','引导就绪的模拟成片'].entries()){const fig=document.createElement('figure'),box=document.createElement('div'),cap=document.createElement('figcaption');box.className='pic';cap.textContent=caption;if(r.images[i]){const img=new Image();img.src=images[r.images[i]];img.alt=caption;box.append(img);if(i===0&&$('marks').checked){const ns='http://www.w3.org/2000/svg',svg=document.createElementNS(ns,'svg');svg.setAttribute('viewBox','0 0 1000 1000');svg.setAttribute('preserveAspectRatio','none');for(const [v,color] of [[r.expected,'#37e780'],[r.box,'#fff']]){if(!v)continue;const a=document.createElementNS(ns,'rect');for(const [k,t] of Object.entries({x:1000*v[0],y:1000*v[1],width:1000*(v[2]-v[0]),height:1000*(v[3]-v[1]),fill:'none',stroke:color,'stroke-width':2,'vector-effect':'non-scaling-stroke'}))a.setAttribute(k,t);svg.append(a)}const c=document.createElementNS(ns,'circle');for(const [k,t] of Object.entries({cx:r.tap[0]*1000,cy:r.tap[1]*1000,r:8,fill:'#ffd000',stroke:'black'}))c.setAttribute(k,t);svg.append(c);box.append(svg)}}else{box.textContent='无对应图像'}fig.append(cap,box);$('pics').append(fig)}
$('measure').textContent='首次 IoU '+f(r.iou)+' · 终帧 IoU '+f(r.live)+' · 取景中心最大轴误差 '+(r.error==null?'—':f(r.error*100,1)+'%')+' · 方向 '+(r.steps.join(' → ')||'无')+' · Vision 原始分 '+f(r.score)}
for(const i of ['mode','origin','result'])$(i).onchange=filter;$('choice').onchange=()=>{idx=+$('choice').value;draw()};$('marks').onchange=draw;$('prev').onclick=()=>{idx--;draw()};$('next').onclick=()=>{idx++;draw()};filter();
</script></html>'''
dest.parent.mkdir(parents=True,exist_ok=True)
dest.write_text(page.replace('__SUMMARY__',escape(summary)).replace('__TABLE__',''.join(matrix)).replace('__MISSES__',misses)
                .replace('__SOURCES__',sources).replace('__DATA__',payload),encoding='utf-8')
print(summary,Counter(s['origin'] for s in samples),dest.stat().st_size,'bytes')
