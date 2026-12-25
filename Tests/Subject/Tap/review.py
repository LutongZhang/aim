"""Pack real trial images into a self-contained, offline preference ballot.
Usage: python3 review.py TRIAL_DIRECTORY OUTPUT.html [BEFORE_TRIAL_DIRECTORY]
"""
import base64
import hashlib
import json
import sys
from pathlib import Path
from html import escape

trial, output = map(Path, sys.argv[1:3])
baseline = Path(sys.argv[3]) if len(sys.argv) == 4 else None
rows = json.loads((trial/'metrics.json').read_text())
old = {r['file']+r['name']:r for r in json.loads((baseline/'metrics.json').read_text())} if baseline else {}
assets, credits = {}, {}
def photo(folder, prefix, role):
    path = folder / (prefix+'-'+role+'.jpg')
    if not path.exists(): return None
    data = path.read_bytes()
    key = hashlib.sha256(data).hexdigest()[:20]
    if key not in assets: assets[key] = 'data:image/jpeg;base64,' + base64.b64encode(data).decode()
    return key
for r in rows:
    r['images'] = {'source': photo(trial,r['prefix'],'source'),
                   'pick': photo(trial,r['prefix'],'pick') if 'goal' in r else None,
                   'end': photo(trial,r['prefix'],'end') if 'liveIoU' in r else None}
    prev = old.get(r['file']+r['name'])
    if prev:
        r['beforeIoU'] = prev['iou']
        r['images']['before'] = photo(baseline,prev['prefix'],'pick') if 'goal' in prev else None
    m = json.loads((Path('TestAssets')/r['file']).with_suffix('.json').read_text())
    credits[r['file']] = m
review_id = hashlib.sha256(json.dumps(rows,sort_keys=True).encode()).hexdigest()[:16]
keys = ('recognized','complete','matched')
def counts(rs): return ' / '.join(str(sum(bool(r.get(k)) for r in rs)) for k in keys)
lead = f'样本 {len(rows)} 次点击；定位达标 / 首选保住主体 / 模拟成片匹配：{counts(rows)}。'
if old: lead += ' 修改前：'+counts(old.values())+'。'
credit_html=''.join('<li><a href="'+escape(c['source'],quote=True)+'">'+escape(c['title'])+'</a> · '+escape(c['artist'])+' · '+escape(c['license'])+
                    (' · <a href="'+escape(c['terms'],quote=True)+'">许可条款</a>' if c.get('terms') else '')+'</li>' for c in credits.values())
page = r'''<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Aim · 单主体实拍偏好盲评</title>
<style>*{box-sizing:border-box}body{margin:0 auto;padding:24px;max-width:1250px;background:#f5f4f0;color:#202621;font:16px/1.6 system-ui,sans-serif}header{border-bottom:2px solid #273c32;padding:14px 0}h1{margin:0;font-size:clamp(24px,4vw,38px)}h2{font-size:21px}p{margin:.55em 0}small,figcaption{color:#4b5b52}section,details{padding:14px 0}figure{margin:0}button{padding:9px 16px;margin:3px;border-radius:7px;border:1px solid #8c9c92;background:white;color:#23372b;font:inherit;cursor:pointer}button:disabled{opacity:.45}button[aria-pressed=true]{background:#264f3b;color:white}.pair,.review{display:grid;grid-template-columns:1fr 1fr;gap:12px}.photo{width:100%;height:clamp(150px,34vw,460px);object-fit:contain;background:#202322;display:block}.review .photo{height:clamp(130px,22vw,300px)}figcaption{padding:3px 0}fieldset{border:0;padding:10px 0}a{color:#145b40}table{border-collapse:collapse;width:100%}th,td{border-bottom:1px solid #bcc8bf;text-align:left;padding:5px}.active{font-weight:650}output{display:block}details>summary{cursor:pointer;font-weight:650}#reveal[hidden],#panel[hidden]{display:none}@media(max-width:650px){body{padding:12px}.pair{gap:4px}td,th{padding:3px;font-size:12px}}</style>
<header><small>Aim · 本地取景 / 视觉复核</small><h1>为点中的主体，选一张你愿意留下的照片</h1></header>
<p>每组是同一场景的原片与按首选提示得到的模拟成片，左右随机。只比较照片：主体是否突出、边缘是否切得生硬、背景是否分散注意力。没有明显差别就选平局。</p>
<section id="panel"><small id="counter"></small><h2 id="subject"></h2><div class="pair"><figure><img class="photo" id="left" alt="左图"><figcaption>左图</figcaption></figure><figure><img class="photo" id="right" alt="右图"><figcaption>右图</figcaption></figure></div>
<fieldset id="vote"><button data-v="left">左图更好</button><button data-v="tie">平局</button><button data-v="right">右图更好</button></fieldset>
<button id="prev">上一组</button><button id="next">下一组</button><button id="finish">查看结果与逐图复核</button><output id="progress"></output>
<button id="tech">跳过盲评，只看技术结果（会揭晓来源）</button></section>
<section id="reveal" hidden><h2>你的盲评结果</h2><p id="tally"></p><button id="download">导出本次评价 JSON</button><p>平局不计胜；未生成可匹配成片的样本单列，不算审美胜利。个人偏好不能代替多人评审。</p>
<h2>技术复核</h2><p>__LEAD__</p><p>用真实照片模拟点击与镜头平移；首选来自 App 共用的本地排序器。点选框与人工标注比较；首选检查重复识别同一目标并保留 ≥98% 的标注框；就绪后检查取景中心每轴误差 ≤5%、视野误差 ≤4%、目标框 IoU ≥0.50。动物/人物首次定位门槛为 0.80，普通物体为 0.50。全景未移动单列。未检验光学视差、对焦曝光和真机相册成片。</p>
<div id="evidence"></div></section>
<details><summary>素材来源与许可</summary><p>图像为原作的缩放、裁切及同图移动回放。图像按对应原作许可使用。</p><ul>__CREDIT__</ul></details>
<script type="application/json" id="payload">__DATA__</script><script>
const {rows,assets,id}=JSON.parse(document.querySelector('#payload').textContent), $=s=>document.querySelector(s);
const available=rows.filter(r=>r.matched&&r.images.end), store='aim-local-blind-'+id;
let state;try{state=JSON.parse(localStorage.getItem(store))}catch{}
if(!state||!Array.isArray(state.items)||state.items.length!==available.length){
 const items=available.map(r=>({key:r.prefix,swap:Math.random()<.5,vote:null}));
 for(let i=items.length-1;i>0;i--){const j=Math.floor(Math.random()*(i+1));[items[i],items[j]]=[items[j],items[i]]}
 state={id,items,pos:0,done:false}
}
const save=()=>{try{localStorage.setItem(store,JSON.stringify(state))}catch{}};
const byId=new Map(rows.map(r=>[r.prefix,r]));
function render(){
 if(state.done||!state.items.length){show();return}
 const p=state.pos,item=state.items[p],r=byId.get(item.key);
 $('#subject').textContent='点选主体：'+r.name;$('#counter').textContent='第 '+(p+1)+' / '+state.items.length+' 组';
 $('#left').src=assets[r.images[item.swap?'end':'source']];$('#right').src=assets[r.images[item.swap?'source':'end']];
 for(const b of document.querySelectorAll('[data-v]'))b.setAttribute('aria-pressed',b.dataset.v===item.vote);
 $('#prev').disabled=p===0;$('#next').disabled=p===state.items.length-1; const n=state.items.filter(x=>x.vote).length;
 $('#finish').disabled=n!==state.items.length;$('#progress').textContent='已评价 '+n+' 组。选择会保存在当前浏览器，不上传。';save()
}
$('#prev').onclick=()=>{state.pos--;render()};$('#next').onclick=()=>{state.pos++;render()};
for(const b of document.querySelectorAll('[data-v]'))b.onclick=()=>{state.items[state.pos].vote=b.dataset.v;if(state.pos<state.items.length-1)state.pos++;render()};
function decision(x){return !x.vote?'未评价':x.vote==='tie'?'平局':(x.vote==='left')===x.swap?'推荐胜':'原片胜'}
function show(){
 state.done=true;save();$('#panel').hidden=true;$('#reveal').hidden=false;const results=state.items.map(decision);
 const n=v=>results.filter(x=>x===v).length;$('#tally').textContent='推荐胜 '+n('推荐胜')+' / 原片胜 '+n('原片胜')+' / 平局 '+n('平局')+'；未投票 '+n('未评价')+'；无匹配成片 '+(rows.length-state.items.length)+'。';
 const root=$('#evidence');root.replaceChildren();
 for(const r of rows){const d=document.createElement('details'),s=document.createElement('summary');s.textContent=r.name+' · '+r.status+' · 定位 IoU '+r.iou.toFixed(3);d.append(s);
 const info=document.createElement('p');info.textContent='首次定位 '+(r.beforeIoU===undefined?'':r.beforeIoU.toFixed(3)+' → ')+r.iou.toFixed(3)+'；首选 '+(r.title||'无')+'；'+(r.moving?'回放提示 '+(r.steps||[]).join(' → '):r.goal?'原景静止':'无方案')+(r.error!==undefined?'；取景中心最大轴误差 '+(100*r.error).toFixed(1)+'%':'');d.append(info);
 const g=document.createElement('div');g.className='review';for(const [k,label] of [['source','原图'],['before','修改前首选'],['pick','当前首选'],['end','按实际提示的模拟成片']]){if(!r.images[k])continue;const f=document.createElement('figure'),img=new Image(),cap=document.createElement('figcaption');img.className='photo';img.loading='lazy';img.src=assets[r.images[k]];img.alt=label;cap.textContent=label;f.append(img,cap);g.append(f)}d.append(g);root.append(d)}
}
$('#tech').onclick=show;$('#finish').onclick=show;$('#download').onclick=()=>{const a=document.createElement('a'),url=URL.createObjectURL(new Blob([JSON.stringify({id,when:new Date().toISOString(),votes:state.items.map(x=>({subject:byId.get(x.key).name,decision:decision(x)})),total:rows.length},null,2)],{type:'application/json'}));a.href=url;a.download='aim-blind-votes.json';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000)};
render();
</script></html>'''
data=json.dumps(dict(rows=rows,assets=assets,id=review_id),ensure_ascii=False,separators=(',',':')).replace('<','\\u003c')
output.write_text(page.replace('__LEAD__',escape(lead)).replace('__CREDIT__',credit_html).replace('__DATA__',data))
print(output, output.stat().st_size, 'bytes;', len(rows), 'clicks')
