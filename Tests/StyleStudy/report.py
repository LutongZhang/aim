"""Build a portable offline report: python3 Tests/StyleStudy/report.py (requires Pillow)."""
import base64, csv, io, json, html, sys, zipfile
from collections import Counter
from pathlib import Path
from PIL import Image, ImageOps, ImageDraw

out = Path(__file__).resolve().parent
assets = out.parents[1] / "TestAssets"
rows = json.loads((out / "results.json").read_text())
styles = list(dict.fromkeys(r["style"] for r in rows))
esc = lambda s: html.escape(str(s), quote=True)

def crop(im, win):
    x, y, s = win
    w, h = im.size
    return im.crop((round(x*w), round(y*h), round((x+s)*w), round((y+s)*h)))

def preview(im, card):
    # Output square -> source quadrilateral, in normalized coordinates. QUAD
    # uses bilinear interpolation of corner coordinates; the camera is projective.
    (x0,y0),(x1,y1),(x2,y2),(x3,y3)=card["sourceCorners"]
    i,j,k=x1-x2,x3-x2,x0-x1+x2-x3
    l,m,n=y1-y2,y3-y2,y0-y1+y2-y3
    den=i*m-j*l; g,h=(k*m-j*n)/den,(i*n-k*l)/den
    w0,h0=im.size; side=card["window"][2]
    w,hout=max(1,round(w0*side)),max(1,round(h0*side))
    coeff=((x1*(1+g)-x0)*w0/w,(x3*(1+h)-x0)*w0/hout,x0*w0,
           (y1*(1+g)-y0)*h0/w,(y3*(1+h)-y0)*h0/hout,y0*h0,g/w,h/hout)
    return im.transform((w,hout),Image.Transform.PERSPECTIVE,coeff,Image.Resampling.BICUBIC)

def img(im):
    im = im.copy()
    im.thumbnail((360,240))
    f=io.BytesIO()
    im.convert("RGB").save(f,"JPEG",quality=78)
    return '<img loading="lazy" src="data:image/jpeg;base64,'+base64.b64encode(f.getvalue()).decode()+'">'

def rank(r):
    return next((i for i,c in enumerate(r["cards"],1) if c["title"] == r["style"]),0)

def tally(group):
    return [len(group),sum(r["style"] in r["generated"] for r in group),
            sum(r["style"] in r["eligible"] for r in group),sum(0 < rank(r) <= 3 for r in group),
            sum(bool(rank(r)) for r in group),sum(rank(r)==1 for r in group)]

def outcome(r):
    if rank(r): return "命中第 %d 名" % rank(r)
    if r["status"]=="无主体": return "未锁定主体"
    if r["style"] not in r["generated"]: return "未生成目标标签"
    if r["style"] not in r["eligible"]: return "生成后未通过筛选／评分"
    return "有合格候选，未进入推荐卡"

def counts(rs):
    return " / ".join(map(str,tally(rs)))

def annotated(im,r):
    im=im.copy().convert("RGB")
    im.thumbnail((540,380))
    w,h=im.size
    draw=ImageDraw.Draw(im)
    if "primary" in r:
        x,y,a,b=r["primary"]
        draw.rectangle((x*w,y*h,(x+a)*w,(y+b)*h),outline="#00f8bc",width=3)
    if r["mode"]=="点选":
        l,t,side=r["window"]
        x,y=(r["tap"][0]-l)/side*w,(r["tap"][1]-t)/side*h
        draw.ellipse((x-6,y-6,x+6,y+6),outline="#ffbf27",width=3)
    return im

page=['''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Aim 本地构图命中实测</title><style>
body{background:#f5f5f1;color:#182c28;font:16px/1.55 system-ui;margin:auto;padding:2rem;max-width:1180px}h1,h2,h3{line-height:1.3}a{color:#17634f}small{color:#48625b}.item,table{background:white;border-radius:10px;padding:1em;margin:1em 0}table{width:100%;border-collapse:collapse}td,th{text-align:left;padding:.45em;border-bottom:1px solid #ddd}.strip{display:flex;gap:8px;flex-wrap:wrap}.strip figure{margin:0;width:min(23%,240px)}img{object-fit:contain;width:100%;height:150px;background:#eee}figcaption{font-size:.85rem}.hit{color:#067953;font-weight:700}.miss{color:#91482a}details{margin:.4em 0}nav a{margin-right:1em}@media(max-width:650px){body{padding:1rem}.strip figure{width:47%}img{height:120px}table{font-size:.8rem}}</style>
<h1>Aim · 本地推荐能否选中典型构图？</h1>
<p>9 种具名构图，各 2 个预标意图；另列「主体取景」「原景」。每例同图跑自动选主体和指定点选。黄金分割两例是实拍原片的受控裁图，其余直接使用实拍素材。标签在运行前定好，同图可有多种合理拍法；结果衡量目标标签召回，不是精确率或审美评价。</p>
<p>测试主摄支持 1×～2× 连续倍率，假设初始相机水平，按每张卡的目标朝向投影。调用产品主体识别、稳定帧复核和 LocalScene.ranked；不强选、不联网、不用测试标签给模型指定构图。保留原片宽高比；没有实测姿态、视频或真机快门。</p>''']
page.append('<h2>先看结论</h2>')
for m in ["自动","点选"]:
    rs=[r for r in rows if r["style"] not in ["主体取景","原景"] and r["mode"]==m]
    n,_,_,top3,top5,top1=tally(rs)
    eq5=sum(bool(r.get("equalFrameRanks")) for r in rs)
    page.append(f'<p><b>{m}选主体：</b>{n} 次里，首选标题命中 {top1} 次，首屏前三命中 {top3} 次，含横滑全部方案命中 {top5} 次。若也计入标题不同而取景框完全相同的情况，全部为 {eq5}/{n}。相同取景不证明主体选对。</p>')
page.append('<table><tr><th>模式</th><th>自动：样例 / 生成 / 合格 / 前三 / 前五 / 首选</th><th>点选：样例 / 生成 / 合格 / 前三 / 前五 / 首选</th></tr>')
for i,s in enumerate(styles+["9 种具名合计","2 种通用合计"]):
    rs=[r for r in rows if (r["style"]==s if i<len(styles) else ((r["style"] in ["原景","主体取景"])==(i==len(styles)+1)))]
    page.append(f'<tr><td>{esc(s)}</td>'+''.join('<td>'+counts([r for r in rs if r["mode"]==m])+'</td>' for m in ["自动","点选"])+'</tr>')
page.append('</table><p>“生成”指进入生成器返回的候选池（内部取景窗口预算之前的临时候选不计）；“合格”指通过保主体、评分和计划校验。未选出主体仍计入分母。同名才算标签命中，实际能出的张数可能少于五。点选同名最多两张，自动同名最多一张。</p><nav>'+''.join(f'<a href="#s{i}">{esc(s)}</a>' for i,s in enumerate(styles))+'</nav>')
for i,s in enumerate(styles):
    page.append(f'<h2 id="s{i}">{esc(s)}</h2>')
    for idx,r in enumerate(rows):
        if r["style"]!=s or r["mode"]!="自动":continue
        path=assets/r["file"]
        meta=json.loads(path.with_suffix(".json").read_text())
        base=crop(ImageOps.exif_transpose(Image.open(path)),r["window"])
        page.append('<section class="item"><h3>'+esc(r["name"])+'</h3><p>'+esc(r["why"])+'</p>')
        for t in [r, rows[idx+1]]:
            eq=t.get("equalFrameRanks",[])
            extra=("；与目标候选同框：第 "+"/".join(map(str,eq))+" 名") if eq else ""
            page.append('<b>'+esc(t["mode"])+'</b> · <span class="'+('hit' if rank(t) else 'miss')+'">'+outcome(t)+'</span>'+extra)
            pics=[(base,"题图"+("（受控裁图）" if r["window"]!=[0,0,1] else ""))]
            pics.extend((preview(base,c),f'第 {j} 名 · {c["title"]}') for j,c in enumerate(t["cards"],1))
            page.append('<div class="strip">'+''.join('<figure>'+img(im)+'<figcaption>'+esc(label)+'</figcaption></figure>' for im,label in pics)+'</div>')
            if s=="黄金分割" and t["cards"] and "knownCenter" in t["cards"][0]:
                x,y=t["cards"][0]["knownCenter"]
                page.append(f'<p>独立几何复核：按既有人工主体框计算，首选图中主体中心为 <b>({x:.3f}, {y:.3f})</b>。比较目标：{esc(r["why"])} 坐标按各自画宽、画高归一化，与自动模块选中哪块纹理无关。</p>')
            page.append('<details><summary>点选位置、实测主体和完整候选</summary>'+img(annotated(base,t))+'<p>绿框＝模型选中区域；黄圈＝本次点击。识别类别：'+esc(t.get("kind","无"))+'；生成：'+esc("、".join(t["generated"]))+'；合格：'+esc("、".join(t["eligible"]))+'</p></details>')
        license_name=esc(meta["license"])
        if meta.get("terms"): license_name='<a href="'+esc(meta["terms"])+'">'+license_name+'</a>'
        page.append('<small><a href="'+esc(meta["source"])+'">'+esc(meta["title"])+'</a> · '+esc(meta["artist"])+' · '+license_name+' · 图片已缩放；推荐预览按产品返回的四角进行透视映射。</small></section>')
(out/"REPORT.html").write_text('\n'.join(page)+"</html>")

def pack():
    credits=io.StringIO(newline="")
    writer=csv.writer(credits)
    writer.writerow(["文件","预标构图","图片","为什么选它","原作标题","作者","许可","许可链接","来源页面","原图下载","题图处理"])
    with zipfile.ZipFile(out/"photos.zip","w") as z:
        z.writestr("读我.txt","22 张看图用的题图，按预标构图分类。天空岛同一照片用于两种意图，共 21 张不同实拍原片。两张黄金分割题先裁切，其他保持视野；全部纠正方向并缩至最长边 1200 像素以内。用于看图的压缩副本可能与测试解码像素略有差异。每张保留《来源.csv》对应许可（含适用的相同方式共享条款），可从来源链接取得原图。\n")
        for n,r in enumerate((r for r in rows if r["mode"]=="自动"),1):
            p=assets/r["file"]
            meta=json.loads(p.with_suffix(".json").read_text())
            name=f'{r["style"]}/{n:02d}-{r["name"]}.jpg'
            im=crop(ImageOps.exif_transpose(Image.open(p)),r["window"]).convert("RGB")
            im.thumbnail((1200,1200),Image.Resampling.LANCZOS)
            b=io.BytesIO(); im.save(b,"JPEG",quality=88,optimize=True)
            z.writestr(name,b.getvalue())
            writer.writerow([name,r["style"],r["name"],r["why"],meta["title"],meta["artist"],meta["license"],meta.get("terms",""),meta["source"],meta["original"],"缩放；输入窗口 x,y,size="+json.dumps(r["window"])])
        z.writestr("来源.csv",credits.getvalue().encode("utf-8-sig"))
if "--report-only" not in sys.argv:
    pack()
for s in styles:
    print(s, *(counts([r for r in rows if r["style"]==s and r["mode"]==m]) for m in ["自动","点选"]))
for m in ["自动","点选"]:
    named=[r for r in rows if r["style"] not in ["原景","主体取景"] and r["mode"]==m]
    print(m,counts(named),Counter(map(outcome,named)))
