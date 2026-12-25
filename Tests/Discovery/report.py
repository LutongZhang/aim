"""Render held-out annotations after the blind run. No network or external packages."""
from pathlib import Path
import json
from html import escape
from collections import Counter

root = Path(__file__).parent
cases = json.loads((root/'cases.json').read_text())
raw = json.loads((root/'raw.json').read_text())
assert len(cases) == len(raw) and {r[0] for r in cases} == set(raw)
body, summary, credits = [], [], []
replays = Counter()
full = [0,0,1,1]


def inside(outer, inner):
    x,y,r,b = outer
    l,t,u,v = inner
    return x <= l and y <= t and r >= u and b >= v


def area(box):
    x,y,r,b = box
    return (r-x)*(b-y)


def metrics(p, labels, base):
    rect = p['rect']
    hits, cuts = [], []
    for name, region in labels.items():
        if inside(rect, region):
            if area(rect) <= 0.60:
                hits.append(name)
        else:
            x,y,r,b = rect
            l,t,u,v = region
            ratio = max(0,min(r,u)-max(x,l))*max(0,min(b,v)-max(y,t))/area(region)
            if 0.1 < ratio < 1:
                cuts.append(name)
    return dict(hits=hits, cuts=cuts, gain=p['score']-base, fraction=area(rect))


def card(rect, title, text, boxes=None):
    x,y,r,b = rect
    w,h = r-x,b-y
    marks = ''
    for name,(l,t,u,v) in (boxes or {}).items():
        marks += f'<i title="{escape(name)}" style="left:{l*100}%;top:{t*100}%;width:{(u-l)*100}%;height:{(v-t)*100}%"></i>'
    return f'''<article><div class="pic" style="aspect-ratio:{aspect*w/h}">
    <img loading="lazy" alt="{escape(title)}" src="{src}" style="width:{100/w}%;left:{-100*x/w}%;top:{-100*y/h}%">{marks}</div>
    <b>{title}</b><small>{text}</small></article>'''


for key,title,labels in cases:
    meta = next(Path('TestAssets').glob('*/'+key+'.json'))
    m = json.loads(meta.read_text())
    is_video = m['file'].endswith('.webm')
    src = 'frames/'+key+'.jpg' if is_video else '../../'+str(meta.with_suffix('.jpg'))
    aspect = m['pixels'][0]/m['pixels'][1]
    d = raw[key]
    credit = f'<a href="{escape(m["source"])}">{escape(m["title"])}</a> · {escape(m["artist"])} · {escape(m["license"])}'
    credits.append(f'[{m["file"]}](<{m["source"]}>) | {m["artist"]} | '+(f'[{m["license"]}](<{m["terms"]}>)' if m.get('terms') else m['license']))
    row = dict(id=key, title=title, reference=labels)
    subtitle = '、'.join(labels) or '保留原景或不推荐'
    body.append(f'<section><h2>{title}</h2><p>{subtitle}　·　{credit}</p>')
    original = card(full, '输入画面'+(' · 第 2 秒' if is_video else ''), f'原图 {d["base"]:+.3f} · 绿色标注供复核', labels)
    for k, heading in [('choices','本地构图'),('search','实验 · 全图搜索')]:
        cards = []
        details = []
        for i,p in enumerate(d[k]):
            check = metrics(p, labels, d['base'])
            details.append(check)
            desc = f'面积 {check["fraction"]:.0%} · 分差 {check["gain"]:+.3f}'
            if check['hits']:
                desc += '<br>完整保留 ' + '、'.join(check['hits'])
            if check['cuts']:
                desc += '<br>截断风险 ' + '、'.join(check['cuts'])
            if 'replay' in p:
                state = p['replay']['state']
                replays[state] += 1
                desc += '<br>引导 · ' + state
            label = p.get('title','区域 '+str(i+1))
            cards.append(card(p['rect'],f'{label}　{p["score"]:+.3f}',desc))
        row[k] = details
        body.append('<h3>'+heading+'</h3><div class="grid">'+original+(''.join(cards) or '<p>未推荐</p>')+'</div>')
    row['passed'] = any(c['hits'] for c in row['choices']) if labels else all(c['fraction']>=0.99 for c in row['choices'])
    summary.append(row)
    body.append('</section>')

positive = [s for s in summary if s['reference']]
stats = []
for k,name in [('choices','本地'),('search','实验')]:
    hits = sum(any(c['hits'] for c in s[k]) for s in positive)
    gains = sum(bool(s[k]) and s[k][0]['gain']>0.02 for s in positive)
    useful = sum(any(c['hits'] and not c['cuts'] and c['gain']>0.02 for c in s[k]) for s in positive)
    stats.append(f'{name}合格局部 {useful}/{len(positive)} · 取景覆盖 {hits}/{len(positive)} · 首选分差超过 +0.02 的场景 {gains}/{len(positive)}')
states = '　'.join(f'{k} {v}' for k,v in replays.items())
failed = [s['title'] for s in summary if not s['passed']]
stats.extend(['本地引导　'+states, '未覆盖或未保留原景　'+'、'.join(failed)])
print(*stats, sep='\n')
page = '''<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Aim 摄影发现报告</title><style>
body{background:#101317;color:#edf1f4;font:16px/1.6 system-ui;max-width:1440px;padding:3vw;margin:auto}
h1{font-size:36px}h2{margin-bottom:0}h3{color:#eec471}p,small,a{color:#b4c1ca}small,b{display:block;margin-top:6px}
section{border-top:1px solid #444;margin-top:38px}.grid{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:16px}
.pic{overflow:hidden;position:relative;background:#222}img,i{position:absolute}i{box-sizing:border-box;border:2px solid #52ffba;box-shadow:0 0 3px #111}
article{background:#1b2026;padding:10px;border-radius:10px}input:not(:checked)~main i{display:none}
@media(max-width:780px){.grid{grid-template-columns:repeat(2,minmax(0,1fr))}}</style>
<h1>Aim　摄影发现对照</h1>''' + '<br>'.join(stats) + '''
<p>每组左侧为原图。局部覆盖要求候选面积不超过原图 60%，并完整容纳任一绿色参考框。合格局部还要求同一候选分差超过 +0.02 且无其他标注截断风险。覆盖不代表算法主动识别了该主体。分数为 Vision 原始美学分，两组共用同一评分器。抽象画单独检查是否保留原景。</p>
<input type="checkbox" checked id="show"><label for="show">显示人工参考框</label><main>''' + ''.join(body) + '</main></html>'
(root/'REPORT.html').write_text(page)
(root/'results.json').write_text(json.dumps(dict(summary=stats,cases=summary),ensure_ascii=False,indent=2)+'\n')
Path('TestAssets/Discovery/README.md').write_text('# 摄影发现素材及原作许可\n\n原图保留原件，视频从原文件提取第 2 秒。报告采用局部取景展示，遵循各自原作许可。\n\n文件 | 作者 | 许可\n---|---|---\n'+'\n'.join(credits)+'\n')
raise SystemExit(int(bool(failed)))
