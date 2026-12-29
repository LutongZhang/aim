import simd
import Foundation
import CoreGraphics
import CoreImage
for (x,y,want) in [(0.1,0.5,"←"),(0.9,0.5,"→"),(0.5,0.1,"↑"),(0.5,0.9,"↓"),(0.5,0.5,"")] {
 var g = Guide()
 let b = CGRect(x:x-0.05,y:y-0.05,width:0.1,height:0.1)
 for i in 1...500 { precondition(g.update(b,face:false) == (i<3 ? "" : want)) }
 precondition(g.update(nil,face:false) == "")
 print(want,"OK")
}
var a = AngleGuide()
precondition(a.read(x:-0.1,y:-0.995,z:0).0.contains("右"))
precondition(a.read(x:0.1,y:-0.995,z:0).0.contains("左"))
precondition(a.read(x:0.035,y:-1,z:0).1)
precondition(!a.read(x:0,y:-1,z:0).1)
precondition(!a.read(x:0.035,y:-1,z:0).1)
precondition(a.read(x:0,y:-0.866,z:0.5).0.contains("仰拍 30"))
precondition(a.read(x:0,y:-0.866,z:-0.5).0.contains("俯拍 30"))
precondition(a.read(x:0,y:0,z:-1).0 == "俯拍 90°")
print("angles OK")
let flat = SceneGrid(pixels:Array(repeating:120,count:72*96))
let middle = CGRect(x:0.45,y:0.45,width:0.1,height:0.1)
let center = Framing.candidates(subject:middle,face:false,grid:flat)
print(center.map{$0.title})
precondition(center.contains{$0.title == "中心构图"})
precondition(center.contains{$0.title == "三分法"})
precondition(!center.contains{$0.title == "引导线"})
let left = CGRect(x:0.22,y:0.27,width:0.1,height:0.14)
let options = Framing.candidates(subject:left,face:true,grid:flat)
precondition(options.contains{$0.title == "留白构图"})
precondition(options.allSatisfy{$0.rect.contains(left)})
var image = flat.pixels
for y in 0..<96 { for x in 0..<72 {image[y*72+x] = x-36 > y-48 ? 255 : 0} }
let line = SceneGrid(pixels:image)
precondition(Framing.candidates(subject:middle,face:false,grid:line).contains{$0.title == "引导线"})
precondition(Framing.candidates(subject:nil,face:false,grid:flat).first?.title == "原景")
var st = Stillness()
for i in 0...8 {precondition(!st.ready(flat.pixels,time:Double(i)/8,rotating:true))}
precondition(!st.ready(image,time:1.15,rotating:false))
for i in 1...4 {precondition(!st.ready(image,time:1.15+Double(i)*0.15,rotating:false))}
precondition(st.ready(image,time:1.91,rotating:false))
precondition(!st.ready(flat.pixels,time:2.05,rotating:false))
print("stability, compositions OK")
let pans = Framing.pans(middle,face:false,existing:[.full])
precondition(pans.count == 2)
let identity = simd_quatd(ix:0,iy:0,iz:0,r:1)
let wideScout = Scout(ultra:true,span:1.5,mainSpan:0.75,aspect:0.75,pose:identity)
let normalScout = Scout(ultra:false,span:0.75,mainSpan:0.75,aspect:0.75,pose:nil)
let mainWindow = Framing(title:"主摄",rect:CGRect(x:0.4,y:0.25,width:0.5,height:0.5))
precondition(wideScout.needsUltra(.full) && !wideScout.needsUltra(mainWindow))
precondition(!normalScout.needsUltra(.full))
precondition(wideScout.needsUltra(Framing(title:"宽景",rect:CGRect(x:0,y:0,width:0.64,height:0.64))))
precondition(Framing.candidates(subject:middle,face:false,grid:flat,mainSide:0.5).contains{$0.rect.width == 0.5})
// iPhone pillow trial: the main lens spans 54.59% of the scout, while the
// recommended golden-section crop keeps 73%. The old capture stayed at ultra 1×.
do {
    let scene=Scout(ultra:true,span:1,mainSpan:0.5459383574387671,aspect:0.75,pose:identity)
    let main=Scout.LensRange(span:scene.mainSpan,maximum:4),wide=Scout.LensRange(span:1,maximum:2)
    let card=Framing(title:"黄金分割",rect:CGRect(x:0.2445775,y:0.1347975,width:0.73,height:0.73))
    let choices=scene.cropLenses(card,main:main,wide:wide)
    precondition(choices.count==1 && choices[0].ultra && abs(choices[0].zoom-1.3698630137)<1e-8)
    let applied=scene.readCrop(card,on:wide,actualZoom:choices[0].zoom,pixels:4032)!
    precondition(abs(applied.actualWidth-0.73)<1e-10)
    precondition(scene.readCrop(card,on:wide,actualZoom:1,pixels:4032)==nil) // unchanged or reset after selection
    precondition(scene.readCrop(card,on:wide,actualZoom:1.35,pixels:4032)==nil) // old quality cap
    precondition(scene.cropLenses(card,main:main,wide:.init(span:1,maximum:1.35)).isEmpty)
    let narrow=Framing(title:"特写",rect:CGRect(x:0.3,y:0.3,width:0.4,height:0.4))
    let wide3=Scout.LensRange(span:1,maximum:3)
    let both=scene.cropLenses(narrow,main:main,wide:wide3)
    precondition(both.map(\.ultra)==[false,true] && abs(both[0].zoom-scene.mainSpan/0.4)<1e-10)
    precondition(scene.cropLenses(narrow,main:.init(span:scene.mainSpan,maximum:1),wide:wide3).map(\.ultra)==[true])
    precondition(scene.cropLenses(.full,main:main,wide:.init(span:1,minimum:1.1,maximum:3)).isEmpty)
    precondition(normalScout.cropLenses(narrow,main:nil,wide:wide3).isEmpty)
    print("Crop optics OK: 0.73 -> ultra 1.369863×, verified 0.73 width; stale/clamped zoom rejected; main-first and fallback")
}
// Position references retain the conservative native/quality preference.
precondition(Scout.referenceZoom(requested:1.7,ultra:true,limit:5,threshold:1,native:[]) == 1)
precondition(Scout.referenceZoom(requested:2.5,ultra:false,limit:5,threshold:1,native:[2]) == 2)
precondition(Scout.referenceZoom(requested:1.9,ultra:false,limit:5,threshold:1,native:[2]) == 1)
precondition(Scout.referenceZoom(requested:1.2,ultra:false,limit:1.1,threshold:2,native:[]) == 1.1)
precondition(Scout.referenceZoom(requested:1,ultra:false,limit:4,threshold:2,native:[]) == 1)
do {
    // A real crop can score well but it must not reach either the visible or
    // reranking pool on a fixed 1× lens, regardless of who selected the subject.
    let raw=CIImage(contentsOf:URL(fileURLWithPath:"TestAssets/StyleStudy/line.jpg"))!
    let k=480/raw.extent.height, small=raw.transformed(by:.init(scaleX:k,y:k)),ci=CIContext()
    let cg=ci.createCGImage(small,from:small.extent)!,grid=SceneGrid(snapshot:cg)
    let scene=LocalScene(primary:.init(kind:.object,box:middle,label:"主体"),background:[])
    let levelScout=Scout(ultra:false,span:normalScout.span,mainSpan:normalScout.mainSpan,aspect:normalScout.aspect,
                         pose:identity,gravity:SIMD3(0,-1,0))
    let fixed=Scout.LensRange(span:levelScout.span,maximum:1)
    for tapped in [false,true] {
        var tighter=false
        let r=scene.ranked(snapshot:cg,ci:ci,grid:grid,body:nil,marks:[],portrait:nil,scout:levelScout,tapped:tapped,
                           inspectCandidates:{proposed,_ in tighter=proposed.contains{$0.rect.width<1}},
                           canFrame:{!normalScout.cropLenses($0,main:fixed,wide:nil).isEmpty})
        precondition(tighter && r.best.count==1 && (r.best+r.pool).allSatisfy{$0.framing.rect == Framing.full.rect})
    }
    print("Ranked camera cards: fixed 1× never publishes an unreachable crop in automatic or tapped mode")
}
do {
    let scene=LocalScene(primary:.init(kind:.object,box:middle,label:"主体"),background:[])
    let image=CGContext(data:nil,width:1,height:1,bitsPerComponent:8,bytesPerRow:1,
        space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!.makeImage()!
    func card(_ name:String,_ x:CGFloat,_ y:CGFloat,_ side:CGFloat,_ score:Float)->LocalScene.Choice {
        let f=Framing(title:name,rect:CGRect(x:x,y:y,width:side,height:side))
        return .init(framing:f,score:score,image:image,plan:scene.plan(f,score:score)!)
    }
    let tight=card("主体取景",0.25,0.25,0.5,0.90), medium=card("主体取景",0.125,0.125,0.75,0.89)
    let wide=card("主体取景",0,0,1,0.88), sameView=card("中心构图",0.25,0.25,0.5,0.87)
    let landscape=card("人小景大",0,0,1,0.86), left=card("留白构图",0,0.25,0.625,0.85)
    let right=card("对角呼应",0.375,0.125,0.625,0.84), main=card("三分法",0.125,0.125,0.5,0.83)
    let selected=LocalScene.selectCards([tight,medium,wide,sameView,landscape,left,right,main],scout:normalScout,tapped:true)
    precondition(selected.map(\.framing.title)==["主体取景","主体取景","人小景大","留白构图","对角呼应"])
    precondition(LocalScene.selectCards([tight,medium,wide],scout:normalScout,tapped:true).count==2)
    // An otherwise appealing main-lens card with the same style as the first
    // ultra-wide one must not bypass deduplication when filling the first screen.
    let auto=LocalScene.selectCards([medium,left,landscape,tight,main,right],scout:wideScout,tapped:false)
    precondition(auto.prefix(3).map(\.framing.title)==["主体取景","留白构图","三分法"])
    precondition(Set(auto.map(\.framing.title)).count==auto.count && auto.count==5)
    print("Local cards: five slots, per-style caps, overlapping windows and ultra-wide substitution OK")
}
extension ShotPlan {
    func sample(pose:simd_quatd?,box:CGRect?,isFace:Bool,live:[UInt8] = []) -> Guidance {
        evaluate(pair:frames(pose:pose,box:box,isFace:isFace,placement:nil),
                 placement:nil,pose:pose,live:live,stable:true,level:true,cameraReady:true)
    }
}
let shot = ShotPlan(scout:wideScout,frame:mainWindow,subject:middle,face:false,liveSpan:0.75)
precondition(!shot.wider)
precondition(shot.sample(pose:identity,box:middle,isFace:false).suggestion?.direction == "right")
let turned = simd_quatd(angle:-atan(0.3*1.5*0.75),axis:SIMD3(0,1,0))
precondition(shot.sample(pose:turned,box:CGRect(x:0.1,y:0.4,width:0.2,height:0.2),isFace:false).matches.first?.aligned == true)
let backToWide = ShotPlan(scout:wideScout,frame:.full,subject:middle,face:false,liveSpan:1.5)
precondition(backToWide.sample(pose:turned,box:nil,isFace:false).state == .lost)
for f in pans {
    let t = ShotPlan(scout:normalScout,frame:f,subject:middle,face:false,liveSpan:0.75)
    precondition(t.sample(pose:nil,box:middle,isFace:false).suggestion?.direction == (f.title == "左三分" ? "right" : "left"))
    precondition(t.sample(pose:nil,box:middle.offsetBy(dx:-f.rect.minX,dy:-f.rect.minY),isFace:false).matches.first?.aligned == true)
    precondition(t.sample(pose:nil,box:nil,isFace:false).state == .lost)
}
let portrait = ShotPlan(scout:wideScout,frame:mainWindow,subject:middle,face:true,liveSpan:0.75)
precondition(portrait.sample(pose:turned,box:nil,isFace:false).state == .lost)
precondition(portrait.sample(pose:turned,box:CGRect(x:0.1,y:0.4,width:0.2,height:0.2),isFace:true).matches.first?.aligned == true)
let fixed = ShotPlan(scout:normalScout,frame:.full,subject:middle,face:false,liveSpan:0.75)
precondition(fixed.sample(pose:nil,box:middle.offsetBy(dx:0,dy:0.15),isFace:false).suggestion?.direction == "down")
precondition(fixed.sample(pose:nil,box:middle.offsetBy(dx:0,dy:-0.15),isFace:false).suggestion?.direction == "up")
let scenePlan = ShotPlan(scout:wideScout,frame:Framing(title:"风景",rect:CGRect(x:0.25,y:0,width:0.5,height:0.5)),subject:nil,face:false,liveSpan:0.9)
precondition(scenePlan.wider && scenePlan.sample(pose:identity,box:nil,isFace:false).suggestion?.direction == "up")
precondition(LightReading([UInt8](repeating:250,count:100)).bias(portrait:false) < 0)
precondition(LightReading([UInt8](repeating:60,count:100)).bias(portrait:true) > 0)
precondition(LightReading([UInt8](repeating:130,count:100)).bias(portrait:false) == 0)
print("Lens planning, pose guidance, metering OK")
func scene(_ draw:(Int,Int)->Int)-> SceneGrid {
    var pixels = [UInt8]()
    for y in 0..<96 {for x in 0..<72 {pixels.append(UInt8(draw(x*32/72,y*40/96)))}}
    return SceneGrid(pixels:pixels)
}
var failed = [String]()
func check(_ name:String,_ g:SceneGrid,_ subject:CGRect? = nil,person:CGRect? = nil,secondary:[CGRect]=[]) {
    let items = Framing.candidates(subject:subject,face:person != nil,grid:g,person:person,secondary:secondary)
    let names = Set(items.map{$0.title})
    print(name,names.contains(name),names)
    if !names.contains(name) {failed.append(name)}
    for f in items {
        precondition(Framing.full.rect.contains(f.rect))
        if let person {precondition(f.rect.contains(person))}
    }
}
check("对称构图",scene { x,y in abs(x-16) < 6 ? 200:30 })
check("地平线",scene { x,y in y<13 ? 200:30 })
check("对角线",scene { x,y in x*40>y*32 ? 200:30 })
check("框架构图",scene { x,y in x<4 || x>27 || y<5 ? 30:200 })
check("透视构图",scene { x,y in abs(x-16)*25 < 14*(y-12) ? 200:30 })
check("三角构图",scene { x,y in abs(x-16)*25 < 14*(y-12) && y<37 ? 200:30 })
check("S形曲线",scene { x,y in Double(x)>16+8*sin(Double(y-4)*Double.pi/16) ? 200:30 })
check("层次构图",scene { x,y in y<13 ? 230 : y<26 ? 140+x%3*6 : 40+x%4*20 })
check("极简构图",scene { x,y in abs(x-16)<3 && abs(y-20)<3 ? 20:220 },middle)
check("黄金分割",flat,middle)
let body = CGRect(x:0.22,y:0.61,width:0.13,height:0.32)
let head = CGRect(x:0.25,y:0.61,width:0.05,height:0.05)
check("人小景大",flat,head,person:body)
check("对角呼应",flat,head,person:body,secondary:[CGRect(x:0.63,y:0.15,width:0.2,height:0.2)])
precondition(failed.isEmpty,"Missing composition styles: \(failed)")
precondition(failed.isEmpty)
let diagonal = scene { x,y in x*40>y*32 ? 200:30 }
precondition(!Framing.candidates(subject:nil,face:false,grid:diagonal).contains{$0.title == "层次构图"})
let mountain = CGRect(x:0.16,y:0.2,width:0.27,height:0.52)
let leftScene = Placement.propose(flat,landmarks:[mountain])
let rightScene = Placement.propose(flat,landmarks:[mountain.offsetBy(dx:0.41,dy:0)])
precondition(leftScene[0].box.midX > 0.5 && rightScene[0].box.midX < 0.5)
for results in [leftScene,rightScene,Placement.propose(flat,landmarks:[])] {
    precondition(results.count == 3 && Set(results.map{$0.title}).count == 3)
    precondition(results.contains{$0.title=="人小景大"})
    for plan in results {
        let box = plan.box
        precondition(Framing.full.rect.contains(box))
        precondition(plan.feedback(box).contains("对齐"))
        precondition(plan.feedback(nil).contains("等待"))
        precondition(plan.feedback(box.offsetBy(dx:-0.10,dy:0)).contains("右侧"))
        precondition(plan.feedback(box.offsetBy(dx:0.10,dy:0)).contains("左侧"))
        precondition(plan.feedback(box.insetBy(dx:0,dy:box.height*0.15)).contains("偏小"))
        precondition(plan.feedback(box.insetBy(dx:0,dy:-box.height*0.11)).contains("偏大"))
        precondition(plan.feedback(box.offsetBy(dx:0,dy:0.08)).contains("向下"))
        precondition(plan.feedback(box.offsetBy(dx:0,dy:-0.1)).contains("向上"))
        precondition(plan.feedback(box.offsetBy(dx:0,dy:0.11)).contains("全身"))
    }
}
print("Placement OK")
let replyJSON = #"{"crops":[{"title":"靠左","x":0,"y":0.05,"size":0.7},{"title":"重复","x":0.01,"y":0.05,"size":0.7},{"title":"靠右","x":0.48,"y":0,"size":0.5},{"title":"越界","x":0.7,"y":0.7,"size":0.8},{"title":"过小","x":0.2,"y":0.2,"size":0.1}],"model":"mock"}"#
let response = try! JSONDecoder().decode(SceneReply.self,from:Data(replyJSON.utf8))
precondition(response.valid(face:nil).map{$0.title} == ["靠左","靠右"])
let protected = response.valid(face:CGRect(x:0.2,y:0.2,width:0.1,height:0.1))
precondition(protected.count==1 && protected[0].title=="靠左")
let imageCrop = protected[0].photoRect(CGRect(x:0,y:0,width:3000,height:4000))
precondition(abs(imageCrop.minY-1000)<=1 && abs(imageCrop.maxY-3800)<=1)
print("SceneReply OK")
precondition(AimFailure.describe(status:401,data:nil).contains("令牌"))
precondition(AimFailure.describe(status:502,data:Data(#"{"upstream":401}"#.utf8)).contains("密钥"))
precondition(AimFailure.describe(status:502,data:Data(#"{"upstream":429,"error":"quota"}"#.utf8)).contains("余额"))
precondition(AimFailure.describe(status:502,data:Data(#"{"error":"crops"}"#.utf8)).contains("取景框"))
print("Diagnostics OK")

let testProbe = try! PhoneAI.request(key:"placeholder",mode:"probe",images:[])
precondition(testProbe.httpMethod=="GET" && testProbe.httpBody==nil && testProbe.url?.absoluteString=="https://api.openai.com/v1/models/"+PhoneAI.model)
let modelData = try! JSONSerialization.data(withJSONObject:["id":PhoneAI.model])
precondition(PhoneAI.decode(modelData,status:200,probe:true).1==nil)
let customID = "custom-vision-2026"
let customProbe = try! PhoneAI.request(key:"placeholder",mode:"probe",images:[],selection:.init(model:customID,effort:.maximum))
precondition(customProbe.url?.lastPathComponent == customID && customProbe.httpMethod=="GET" && customProbe.httpBody==nil)
let customData = try! JSONSerialization.data(withJSONObject:["id":customID])
precondition(PhoneAI.decode(customData,status:200,probe:true,model:customID).1 == nil)
precondition(PhoneAI.decode(modelData,status:200,probe:true,model:customID).1 != nil)
for mode in ["compose","composition","placement"] {
    let request = try! PhoneAI.request(key:"placeholder",mode:mode,images:["AA=="],selection:.init(model:customID,effort:.high))
    let body = try! JSONSerialization.jsonObject(with:request.httpBody!) as! [String:Any]
    precondition(body["model"] as? String == customID && body["reasoning"] as? [String:String] == ["effort":"high"])
}
for mode in ["compose","composition","placement"] {
    let images = mode=="compose" ? ["AA=="]:["AA==","AQ=="]
    let request = try! PhoneAI.request(key:"placeholder",mode:mode,images:images)
    precondition(request.url?.absoluteString=="https://api.openai.com/v1/responses" && request.httpMethod=="POST")
    precondition(request.value(forHTTPHeaderField:"Authorization")=="Bearer placeholder")
    let body = try! JSONSerialization.jsonObject(with:request.httpBody!) as! [String:Any]
    precondition(body["store"] as? Bool == false && body["reasoning"] == nil && !String(decoding:request.httpBody!,as:UTF8.self).contains("placeholder"))
    let input = (body["input"] as! [[String:Any]])[0]["content"] as! [[String:String]]
    precondition(input.dropFirst().compactMap{$0["image_url"]} == images.map{"data:image/jpeg;base64,"+$0})
    let text = mode=="compose" ? #"{"crops":[{"title":"中心","x":0,"y":0,"size":1}]}"# : #"{"order":[2,1]}"#
    let out:[String:Any] = ["status":"completed","output":[["type":"reasoning"],["type":"message","content":[["type":"output_text","text":text]]]]]
    let payload = PhoneAI.decode(try! JSONSerialization.data(withJSONObject:out),status:200).0!
    if mode=="compose" {
        let scene = try! JSONDecoder().decode(SceneReply.self,from:payload)
        precondition(scene.model==PhoneAI.model && scene.valid(face:nil).count==1)
    } else {
        let rank = try! JSONSerialization.jsonObject(with:payload) as! [String:Any]
        precondition(rank["order"] as? [Int] == [2,1])
    }
}
precondition(PhoneAI.decode(nil,status:401).1!.contains("密钥"))
precondition(PhoneAI.decode(Data(#"{"error":{"code":"insufficient_quota"}}"#.utf8),status:429).1!.contains("额度"))
precondition(PhoneAI.decode(Data(#"{"status":"completed","output":[{"content":[{"type":"refusal"}]}]}"#.utf8),status:200).1!.contains("拒绝"))
print("PhoneAI OK")

do {
    let suite="aim.reasoning-test."+UUID().uuidString, settings=UserDefaults(suiteName:suite)!
    defer {settings.removePersistentDomain(forName:suite)}
    precondition(PhoneAI.Selection.saved(in:settings) == .init())
    precondition(PhoneAI.Effort.choices(for:PhoneAI.model) == [.automatic,.low,.medium,.high,.xhigh,.maximum])
    func wire(_ selection:PhoneAI.Selection)->String? {
        let request=try! PhoneAI.request(key:"test-only",mode:"compose",images:["AA=="],selection:selection)
        let body=try! JSONSerialization.jsonObject(with:request.httpBody!) as! [String:Any]
        return (body["reasoning"] as? [String:String])?["effort"]
    }
    let astra=PhoneAI.Selection(effort:.maximum)
    astra.save(in:settings)
    precondition(wire(.saved(in:settings)) == "max")
    for model in ["gpt-4o","gpt-4.1","gpt-4.1-mini-2025-04-14"] {
        let other=PhoneAI.Selection(model:model,effort:.high)
        other.save(in:settings)
        precondition(other.effort == .automatic && wire(.saved(in:settings)) == nil)
    }
    precondition(PhoneAI.Selection.saved(for:astra.model,in:settings) == astra)
    PhoneAI.Selection(model:customID,effort:.off).save(in:settings)
    precondition(wire(.saved(in:settings)) == "none") // explicit off is distinct from model default
    PhoneAI.Selection(model:customID).save(in:settings)
    precondition(wire(.saved(in:settings)) == nil)
    let unsupported=Data(#"{"error":{"code":"unsupported_value","param":"reasoning.effort"}}"#.utf8)
    precondition(PhoneAI.decode(unsupported,status:400).1?.contains("模型默认") == true)
    print("Reasoning effort OK: per-model persistence, inference bodies, model defaults, non-reasoning models and API rejection")
}

// Check the actual Responses API input assembled from each camera menu choice.
// Neither tap state nor an incidental local detection may override that choice.
do {
    let scout=Scout(ultra:false,span:0.75,mainSpan:0.75,aspect:0.75,pose:nil)
    let lens=Scout.LensRange(span:scout.mainSpan,maximum:2)
    let car=LocalScene.Feature(kind:.object,box:CGRect(x:0.2,y:0.65,width:0.1,height:0.2),label:"车辆")
    for tapped in [false,true] {
        let original=SubjectSeed(feature:car,scout:scout,userSelected:tapped)
        for mode in [RecommendationMode.local,.currentSubject,.discover] {
            let seed=mode.seed(original)
            precondition((seed != nil) == (mode != .discover))
            let intent=mode.intent(scout:scout,main:lens,wide:lens,subject:car,faces:[],bodies:[],pets:[],marks:[])
            if mode == .local {precondition(intent==nil);continue}
            let ctx=intent!.context(angles:nil,portrait:nil)
            let req=try PhoneAI.request(key:"test-only",mode:"compose",images:["AA=="],context:ctx)
            let body=try JSONSerialization.jsonObject(with:req.httpBody!) as! [String:Any]
            let msg=(body["input"] as! [[String:Any]])[0]["content"] as! [[String:Any]]
            precondition((msg[0]["text"] as! String).contains(ctx))
            if mode == .currentSubject {precondition(ctx.contains("selection=locked") && intent!.locked?.box==car.box)}
            else {precondition(ctx.contains("selection=auto") && intent!.locked==nil)}
        }
    }
    precondition(RecommendationMode.currentSubject.intent(scout:scout,main:lens,wide:lens,subject:nil,faces:[],bodies:[],pets:[],marks:[])==nil)
    precondition(RecommendationMode.discover.intent(scout:scout,main:lens,wide:lens,subject:nil,faces:[],bodies:[],pets:[],marks:[]) != nil)
    print("Recommendation modes OK: manual, automatic and missing subject; local does not request AI")
}

do {
    let scout=Scout(ultra:false,span:0.75,mainSpan:0.75,aspect:0.75,pose:nil)
    let lens=Scout.LensRange(span:scout.mainSpan,maximum:2)
    let box=CGRect(x:0.25,y:0.3,width:0.18,height:0.20)
    let subject=LocalScene.Feature(kind:.object,box:box,label:"花盆")
    for mode in [RecommendationMode.currentSubject,.discover] {
        let intent=mode.intent(scout:scout,main:lens,wide:nil,subject:subject,faces:[],bodies:[],pets:[],marks:[])!
        let context=intent.context(angles:nil,portrait:nil)
        var prompts=Set<String>()
        for focus in PhotoProtocol.Focus.allCases {
            let req=try PhoneAI.request(key:"fixture",mode:"compose",images:["AA=="],mainSide:0.6,context:context,
                                        selection:.init(effort:.medium),focus:focus,preferredWidth:intent.preferredWidth(for:focus))
            let body=try JSONSerialization.jsonObject(with:req.httpBody!) as! [String:Any]
            let parts=(body["input"] as! [[String:Any]])[0]["content"] as! [[String:String]]
            let prompt=parts[0]["text"]!
            precondition(parts.count==2 && parts[1]["image_url"]=="data:image/jpeg;base64,AA==")
            precondition(body["model"] as? String==PhoneAI.model && (body["reasoning"] as? [String:String])?["effort"]=="medium")
            precondition(prompt.contains("at most ONE") && prompt.contains(context) && !prompt.contains("another wider option"))
            if focus == .tight {precondition(prompt.contains("size near 0.50"))}
            if focus == .environment {precondition(prompt.contains("size near 0.75"))}
            prompts.insert(prompt)
        }
        precondition(prompts.count==3)
    }
    let fixed=RecommendationMode.currentSubject.intent(scout:scout,main:.init(span:scout.span,maximum:1),wide:nil,
        subject:subject,faces:[],bodies:[],pets:[],marks:[])!
    precondition(fixed.preferredWidth(for:.tight)==1 && fixed.preferredWidth(for:.environment)==1)
    let nearFull=LocalScene.Feature(kind:.animal,box:CGRect(x:0.02,y:0.06,width:0.95,height:0.9),label:"猫",species:"cat")
    let pet=RecommendationMode.currentSubject.intent(scout:scout,main:lens,wide:nil,subject:nearFull,faces:[],bodies:[],pets:[],marks:[])!
    precondition(pet.preferredWidth(for:.tight)==1 && pet.preferredWidth(for:.environment)==1)

    let pixel=CIImage(color:.black).cropped(to:CGRect(x:0,y:0,width:4,height:4))
    let image=CIContext().createCGImage(pixel,from:pixel.extent)!
    func card(_ side:CGFloat,offset:CGFloat=0,score:Float)->CompositionFrame.Card {
        let framing=Framing(title:"花盆",rect:CGRect(x:0.1+offset,y:0.1,width:side,height:side))
        let plan=LocalScene(primary:subject,background:[]).plan(framing,score:score)!
        return .init(plan:plan,image:image,aesthetic:score,portrait:nil)
    }
    let first=card(0.5,score:0.26), similar=card(0.5,offset:0.01,score:0.8), wide=card(0.75,score:0.6)
    var partial=CompositionBatch()
    precondition(partial.receive(.environment,card:wide,issue:nil)==true && partial.pending.count==2)
    precondition(partial.receive(.tight,card:first,issue:nil)==true)
    precondition(partial.receive(.best,card:similar,issue:nil)==false)
    precondition(partial.pending.isEmpty && partial.cards.map(\.plan.framing.rect.width)==[0.75,0.50])
    precondition(partial.receive(.tight,card:wide,issue:nil)==nil)
    var timeouts=CompositionBatch()
    precondition(timeouts.receive(.best,card:nil,issue:"连接超时")==false && timeouts.pending.count==2)
    precondition(timeouts.receive(.tight,card:first,issue:nil)==true)
    precondition(timeouts.receive(.environment,card:nil,issue:"请求受限")==false)
    precondition(timeouts.pending.isEmpty && timeouts.cards.count==1)
    print("Parallel composition OK: one frame, three prompts, safe crop hints, stable early card, cross-reply deduplication and partial failure")
}

let primaryFace = CGRect(x:0.4,y:0.1,width:0.2,height:0.2)
var backlit = [UInt8](repeating:170,count:SceneGrid.w*SceneGrid.h)
for y in 67...87 { for x in 28...44 {backlit[y*SceneGrid.w+x] = 65} }
let reading = LightReading(backlit,face:primaryFace)
precondition(reading.faceMean == 65 && reading.bias(portrait:true) > 0)
precondition(reading.bias(portrait:false) == 0)
let reversePose = simd_quatd(angle:.pi,axis:SIMD3(0,1,0))
precondition(portrait.sample(pose:reversePose,box:middle,isFace:true).ready == false)
precondition(shot.sample(pose:reversePose,box:nil,isFace:false).ready == false)
let requestWithLens = try! PhoneAI.request(key:"placeholder",mode:"compose",images:["AA=="],mainSide:0.5215)
precondition(String(decoding:requestWithLens.httpBody!,as:UTF8.self).contains("size 0.521"))
print("Portrait lighting and optical prompt OK")

do {
    let intended = CGRect(x:0.25,y:0.32,width:0.2,height:0.57)
    let taller = CGRect(x:0.72,y:0.12,width:0.22,height:0.84)
    let sameX = CGRect(x:0.22,y:0.05,width:0.26,height:0.85)
    var lock = SubjectLock()
    precondition(lock.select([taller,sameX,intended],target:intended) == intended)
    let moved = intended.offsetBy(dx:0.035,dy:-0.01)
    precondition(lock.select([moved,taller],target:intended) == moved)
    precondition(lock.select([taller],target:intended) == nil)
    precondition(lock.select([],target:intended) == nil)
    precondition(lock.select([taller,moved],target:intended) == moved)
    for _ in 1...2 {precondition(lock.select([taller],target:intended) == nil)}
    precondition(lock.select([taller],target:intended) == taller)
    for _ in 1...2 {precondition(lock.select([taller,intended],target:intended) == nil)}
    precondition(lock.select([intended,taller],target:intended) == intended)
    precondition(lock.select([.null,.zero],target:intended) == nil)
    let face = SubjectLock.head(of:intended)
    let other = SubjectLock.head(of:taller)
    precondition(!face.isEmpty && intended.contains(face))
    precondition(SubjectLock.face(for:intended,in:[other,face]) == face)
    precondition(SubjectLock.face(for:intended,in:[other,face.offsetBy(dx:0,dy:0.25)]) == nil)
    print("Placement subject continuity and face association OK")
}
do {
    for initial in [-20.0,-10.0,10.0,20.0] {
        var tilt = initial
        var level = AngleGuide()
        for _ in 0..<4 {
            let radians = tilt * .pi/180
            let (cue,needed) = level.read(x:sin(radians),y:-cos(radians),z:0)
            if !needed {break}
            let corrected = tilt + (cue.contains("左") ? -5.0 : 5.0)
            precondition(abs(corrected) < abs(tilt))
            tilt = corrected
        }
        precondition(abs(tilt) < 1)
    }
    let observed = CGRect(x:0.45,y:0.31,width:0.1,height:0.1)
    let magnified = observed.insetBy(dx:-0.1,dy:-0.1)
    let view = ShotPlan(scout:wideScout,frame:.full,subject:observed,face:true,liveSpan:1.5)
    let changed = simd_quatd(angle:.pi/3,axis:SIMD3(0,1,0))
    precondition(view.sample(pose:changed,box:observed,isFace:true).ready == false)
    precondition(view.sample(pose:identity,box:magnified,isFace:true).ready == false)
    precondition(view.sample(pose:identity,box:observed,isFace:true).matches.first?.aligned == true)
    precondition(backToWide.sample(pose:identity,box:nil,isFace:false).ready == false)
    var ref = wideScout
    var pixels = [UInt8]()
    for row in 0..<SceneGrid.h {
        for col in 0..<SceneGrid.w {
            pixels.append(UInt8(30+row+col))
        }
    }
    ref.luma = pixels
    let view2 = ShotPlan(scout:ref,frame:.full,subject:nil,face:false,liveSpan:1.5)
    precondition(view2.sample(pose:identity,box:nil,isFace:false,live:pixels.map{$0+20}).ready)
    precondition(view2.sample(pose:identity,box:nil,isFace:false,live:pixels.map{255-$0}).ready == false)
    precondition(view2.sample(pose:identity,box:nil,isFace:false,live:flat.pixels).ready == false)
    var mainPixels = [UInt8]()
    for y in 0..<96 { for x in 0..<72 { let row = 24+y/2; let col = 18+x/2; mainPixels.append(pixels[row*72+col]) } }
    let central = Framing(title:"主摄",rect:CGRect(x:0.25,y:0.25,width:0.5,height:0.5))
    let mainPlan = ShotPlan(scout:ref,frame:central,subject:nil,face:false,liveSpan:0.75)
    precondition(mainPlan.sample(pose:identity,box:nil,isFace:false,live:mainPixels).ready)
    let example = SceneReply(crops:[.init(x:0.25,y:0.12,size:0.5,title:"人景"),.init(x:0,y:0,size:1,title:"全身")],model:"mock")
    let body = CGRect(x:0.35,y:0.22,width:0.3,height:0.7)
    precondition(example.valid(face:observed,body:body).map{$0.title} == ["全身"])
    precondition(example.valid(face:nil,body:body).map{$0.title} == ["全身"])
    let poses = Placement.views(flat,landmarks:[],scout:ref)
    precondition(poses.count == 3 && poses.contains{!ref.needsUltra($0.1)} && poses.contains{ref.needsUltra($0.1)})
    precondition(Placement.views(flat,landmarks:[left.union(middle)],scout:ref).allSatisfy{ref.needsUltra($0.1)})
    let meter = MeterTarget(observed,portrait:true)
    precondition(!meter.differs(from:meter))
    precondition(MeterTarget(observed.offsetBy(dx:0.2,dy:0),portrait:true).differs(from:meter))
    precondition(MeterTarget(magnified,portrait:true).differs(from:meter))
    precondition(MeterTarget(observed,portrait:false).differs(from:meter))
    precondition(ExposurePolicy(reading:reading,moving:false,iso:150,seconds:0.01).mode == .backlit)
    precondition(ExposurePolicy(reading:reading,moving:true,iso:150,seconds:0.01).limit == 0.004)
    let dim = ExposurePolicy(reading:reading,moving:true,iso:1000,seconds:0.05)
    precondition(dim.mode == .dim && dim.limit == nil && dim.bias(reading,portrait:true) <= 0)
    print("Level correction, false-ready guards, background, optical placement, motion and low light OK")
}

do {
    let w = 288,h = 384,pitch = 304
    var raw = [UInt8](repeating:99,count:h*pitch)
    for y in 0..<h { for x in 0..<w {raw[y*pitch+x] = y<h/2 ? 235 : 16} }
    let luma = raw.withUnsafeBufferPointer {LumaGrid.read($0,width:w,height:h,stride:pitch,videoRange:true)!}
    precondition(luma.first == 0 && luma.last == 255)
    precondition(LightReading(luma,face:primaryFace).faceMean == 255)
    let full = raw.withUnsafeBufferPointer {LumaGrid.read($0,width:w,height:h,stride:pitch,videoRange:false)!}
    precondition(full.first == 16 && full.last == 235)
    precondition(raw.withUnsafeBufferPointer {LumaGrid.read($0,width:w,height:h,stride:w-1,videoRange:false)} == nil)
    print("Video/full-range luma, padded rows and portrait orientation OK")
}

do {
    let scene = LocalScene(primary:.init(kind:.object,box:middle,label:"主体"),background:[])
    func guides(_ title:String,_ grid:SceneGrid = flat) -> [GuideSegment] {
        let plan = scene.plan(Framing(title:title,rect:Framing.full.rect),score:0)!
        return GuideSegment.lines(for:plan,grid:grid)
    }
    let thirds = guides("三分法")
    precondition(thirds.count == 4 && abs(thirds[0].start.x-1.0/3)<0.00001 &&
                 abs(thirds[3].end.y-2.0/3)<0.00001)
    let cross = guides("中心构图")
    precondition(cross.count == 2 && cross[0].start.y == 0.5 && cross[1].start.x == 0.5)
    precondition(guides("黄金分割")[0].start.x == 0.382)
    precondition(guides("引导线").isEmpty && guides("留白构图").isEmpty)
    let lead = guides("引导线",line)
    precondition(lead.count == 1 && abs(lead[0].start.x-0.5) > abs(lead[0].end.x-0.5))
    let r = CGRect(x:0.15,y:0.2,width:0.7,height:0.7)
    let segment = line.leadingSegment(in:r,target:CGPoint(x:0.5,y:0.5))!
    for p in [segment.start,segment.end] {
        precondition(Framing.full.rect.contains(p))
        let x = (p.x*r.width+r.minX-0.5)*72, y = (p.y*r.height+r.minY-0.5)*96
        precondition(abs(x-y)<0.01)
    }
    print("Thirds, center, golden grid, measured leading line and crop projection OK")
}
