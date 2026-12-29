import Vision
import CoreImage
import ImageIO

var failures = 0
func check(_ title:String,_ ok:Bool) {
    if !ok {failures += 1}
    print(ok ? "PASS":"FAIL", title)
}
func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->CGRect {
    CGRect(x:x,y:y,width:w,height:h)
}
func flip(_ b:CGRect)->CGRect {rect(b.minX,1-b.maxY,b.width,b.height)}
func sample(_ path:String,_ expected:CGRect,_ species:String,preview:Bool=false) throws {
    let src = CGImageSourceCreateWithURL(URL(fileURLWithPath:path) as CFURL,nil)!
    let raw = CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,
              kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:preview ? 2400:1000] as CFDictionary)!
    let image = preview ? raw.cropping(to:rect(0,325,1080,1440))! : raw
    let handler = VNImageRequestHandler(cgImage:image)
    let people = VNDetectHumanRectanglesRequest(),face = VNDetectFaceRectanglesRequest()
    people.upperBodyOnly = false
    try handler.perform([people,face])
    let bodies = HumanDetection.boxes(people,handler:handler)
    let faces = (face.results ?? []).map{flip($0.boundingBox)}
    let pets = PetDetection.detect(handler,mirrored:{ VNImageRequestHandler(cgImage:image,orientation:.upMirrored) })
    let scout = Scout(ultra:false,span:0.75,mainSpan:0.75,aspect:CGFloat(image.width)/CGFloat(image.height),pose:nil,luma:[])
    for tap in [nil,CGPoint(x:expected.midX,y:expected.midY)] {
        let hit = SubjectSeed.detect(CIImage(cgImage:image),frame:scout,faces:faces,bodies:bodies,pets:pets,tap:tap,prior:nil)
        let b = hit?.box ?? .zero
        let i = b.intersection(expected)
        let area = i.width*i.height
        let iou = area/(b.width*b.height+expected.width*expected.height-area)
        let label = (preview ? "卧室猫":species)+(tap == nil ? " 自动":" 点选")
        check(label+" IoU "+String(format:"%.3f",iou),hit?.species == species && iou >= 0.8)
    }
}
try sample("TestAssets/Special/dog.jpg",rect(0.23,0.065,0.69,0.885),"dog")
try sample("TestAssets/Special/cat.jpg",rect(0.20,0.09,0.76,0.84),"cat")
if let file = ProcessInfo.processInfo.environment["AIM_BEDROOM_PREVIEW"] {
    try sample(file,rect(0.47,0.49,0.245,0.105),"cat",preview:true)
}
let scout = Scout(ultra:true,span:1.5,mainSpan:0.75,aspect:0.75,pose:nil,luma:[])
let cat = PetDetection(species:"cat",box:rect(0.44,0.45,0.12,0.10))
let body = rect(0.25,0.22,0.5,0.56)
let tap = CGPoint(x:0.5,y:0.5)
func pick(_ boxes:[CGRect],_ pets:[PetDetection],_ point:CGPoint?) -> LocalScene.Feature? {
    SubjectSeed.detect(CIImage.empty(),frame:scout,faces:[],bodies:boxes,pets:pets,tap:point,prior:nil)
}
check("抱猫时点猫",pick([body],[cat],tap)?.species == "cat")
check("路人靠边时选中央猫",pick([rect(0.01,0.44,0.05,0.12)],[cat],nil)?.species == "cat")
check("人物主体优先于角落小猫",pick([body],[PetDetection(species:"cat",box:rect(0,0,0.08,0.06))],nil)?.kind == .person)
let other = PetDetection(species:"cat",box:rect(0.33,0.39,0.12,0.20))
check("精确点选优先于相邻框热区",pick([],[other,cat],CGPoint(x:0.46,y:0.5))?.box == cat.box)
let selected = LocalScene.select(reference:scout,faces:[],bodies:[body],pets:[cat],salient:[],tap:tap)!
check("预览与方案均选中猫",selected.primary.species == "cat")
let solo = LocalScene.select(reference:scout,faces:[],bodies:[],pets:[cat],salient:[],tap:nil)!
let crop = Framing(title:"中心构图",rect:rect(0.25,0.25,0.5,0.5))
let shot = ShotPlan(scout:scout,frame:crop,subject:cat.box,face:false,liveSpan:0.75)
let tracker = AnchorTracker(plan:solo.plan(crop,score:0.5)!,shot:shot)
let live = shot.projected(cat.box,pose:nil)!
func track(_ boxes:[CGRect])->CGRect? {
    tracker.update(light:[],pose:nil,faces:[],bodies:[],pets:boxes.map{PetDetection(species:"cat",box:$0)})["main"]
}
check("换镜锁定",track([live]) == live)
check("遮挡清空",track([]) == nil)
check("两只猫同样接近时不猜",track([live.offsetBy(dx:-0.07,dy:0),live.offsetBy(dx:0.07,dy:0)]) == nil)
check("恢复唯一目标",track([live]) == live)
let face = rect(0.42,0.26,0.15,0.12)
check("点脸保留人物全身",LocalScene.select(reference:scout,faces:[face],bodies:[body],pets:[],
    salient:[],tap:CGPoint(x:face.midX,y:face.midY))?.primary.box == body)
let locked = LocalScene.Feature(kind:.object,box:rect(0.12,0.2,0.3,0.25),label:"相机")
check("锁定物体不被入镜人物替代",LocalScene.select(reference:scout,faces:[face],bodies:[body],
    pets:[cat],salient:[],tap:nil,locked:locked)?.primary.box == locked.box)
let blank = Scout(ultra:false,span:0.75,mainSpan:0.75,aspect:0.75,pose:nil,luma:Array(repeating:110,count:72*96))
check("纯色背景没有主角",LocalScene.select(reference:blank,faces:[],bodies:[],pets:[],salient:[],tap:nil) == nil)
let tall = live.union(live.offsetBy(dx:0,dy:live.height*1.2))
let moving = tracker.update(light:[],pose:nil,faces:[],bodies:[],
    pets:[PetDetection(species:"cat",box:tall,detectorBox:live)])
check("匹配躯干后仍展示完整框",moving["main"] == tall)

// Same measured object disappears, two indistinguishable copies return, then
// just one. Use real Vision masks and pixels; inject no detections into the tracker.
do {
    let ci=CIContext(), url=URL(fileURLWithPath:"TestAssets/TapModes/balloon.jpg")
    let source=CGImageSourceCreateWithURL(url as CFURL,nil)!
    let cg=CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,
        kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:960] as CFDictionary)!
    let input=CIImage(cgImage:cg),e=input.extent
    let sky=CIImage(color:CIColor(red:0.54,green:0.76,blue:0.92)).cropped(to:e)
    let reference=Scout(ultra:false,span:1,mainSpan:1,aspect:e.width/e.height,pose:nil,
                        luma:LumaGrid.flipRows(SceneGrid(snapshot:cg).pixels),snapshot:cg)
    guard let subject=SubjectSeed.detect(input,frame:reference,faces:[],bodies:[],pets:[],
                                         tap:CGPoint(x:0.487,y:0.52),prior:nil),subject.kind == .object else {
        fatalError("未检出题图热气球")
    }
    let plan=LocalScene(primary:subject,background:[]).plan(.full,score:0.6)!
    let shot=ShotPlan(scout:reference,frame:.full,subject:subject.box,face:false,liveSpan:1)
    let tracker=AnchorTracker(plan:plan,shot:shot)
    func frame(_ image:CIImage)->(CIImage,[UInt8]) {
        let cg=ci.createCGImage(image,from:e)!
        return (CIImage(cgImage:cg),LumaGrid.flipRows(SceneGrid(snapshot:cg).pixels))
    }
    func measure(_ pair:(CIImage,[UInt8]))->CGRect? {
        tracker.update(light:pair.1,pose:nil,faces:[],bodies:[],image:pair.0)["main"]
    }
    func shift(_ x:CGFloat)->CIImage {
        input.transformed(by:.init(translationX:e.width*x,y:0)).composited(over:sky).cropped(to:e)
    }
    let dx:CGFloat=0.125,left=shift(-dx),right=shift(dx)
    let half=CGRect(x:0,y:0,width:e.width/2,height:e.height)
    let twins=frame(left.cropped(to:half).composited(over:right))
    let mask=VNGenerateForegroundInstanceMaskRequest()
    try VNImageRequestHandler(ciImage:twins.0).perform([mask])
    check("干扰夹具确实有两个前景实例",(mask.results?.first?.allInstances.count ?? 0)>=2)
    let gap=frame(sky),one=frame(right)
    check("失跟前白框有实测位置",measure(frame(input)) != nil)
    let hidden=(0..<3).map{_ in measure(gap)}
    check("遮挡连续三帧不沿用旧框",hidden.allSatisfy{$0 == nil})
    let uncertain=(0..<6).map{_ in measure(twins)}
    check("两个同样可信的原物体不猜身份",uncertain.allSatisfy{$0 == nil})
    let restored=(0..<8).map{_ in measure(one)}
    // Independent manual annotation, translated with the image, never fed to Vision.
    let truth=rect(0.411+dx,0.474,0.165,0.288)
    func iou(_ b:CGRect)->CGFloat {
        let i=b.intersection(truth),a=i.isNull ? 0:i.width*i.height
        return a/(b.width*b.height+truth.width*truth.height-a)
    }
    check("仅剩原物体时重建白框，后续帧仍跟随",restored.suffix(3).allSatisfy{($0.map(iou) ?? 0) > 0.75})
    var guide=MultiGuide(plan),verdict:Guidance?
    let measured=restored.compactMap{$0}.last.map{["main":$0]} ?? [:]
    for t in 0...8 {
        verdict=guide.update(shot:shot,boxes:measured,light:one.1,pose:nil,angles:.init(x:0,y:-1,z:0),
                             turning:false,time:Double(t)/8,cameraReady:true)
    }
    check("找回的物体尚偏离黄框，不能就绪",verdict?.matches.first?.currentBox != nil &&
          verdict?.matches.first?.aligned == false && verdict?.ready == false)
}

// Isolate two different cars from ONE photograph. Both occupy nearly the
// same place/size in their own view: geometry alone would accept the impostor.
do {
    let src=CGImageSourceCreateWithURL(URL(fileURLWithPath:"TestAssets/Discovery/parking.jpg") as CFURL,nil)!
    let original=CGImageSourceCreateImageAtIndex(src,0,nil)!
    func car(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat)throws->(CIImage,Scout,LocalScene.Feature) {
        let pw=CGFloat(original.width),ph=CGFloat(original.height),cw=pw*w*2.8,ch=cw/1.55
        let r=CGRect(x:pw*x-cw/2,y:min(ph-ch,max(0,ph*y-ch/2)),width:cw,height:ch).integral
        guard let cg=original.cropping(to:r) else {throw CocoaError(.fileReadCorruptFile)}
        let image=CIImage(cgImage:cg),frame=Scout(ultra:false,span:1,mainSpan:1,aspect:r.width/r.height,pose:nil,
            luma:LumaGrid.flipRows(SceneGrid(snapshot:cg).pixels),snapshot:cg)
        let p=CGPoint(x:(pw*x-r.minX)/r.width,y:(ph*y-r.minY)/r.height)
        guard let obj=SubjectSeed.detect(image,frame:frame,faces:[],bodies:[],pets:[],tap:p,prior:nil) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return (image,frame,obj)
    }
    let red=try car(0.241,0.831,0.045),gray=try car(0.504,0.805,0.069)
    let plan=LocalScene(primary:red.2,background:[]).plan(.full,score:0.5)!
    let tracker=AnchorTracker(plan:plan,shot:.init(scout:red.1,frame:.full,subject:red.2.box,face:false,liveSpan:1))
    func read(_ im:CIImage,_ light:[UInt8])->CGRect? {
        tracker.update(light:light,pose:nil,faces:[],bodies:[],image:im)["main"]
    }
    let a=red.2.box,b=gray.2.box
    let overlap=a.intersection(b),common=overlap.width*overlap.height
    check("两辆不同车分别可识别且框大致重合",red.2.kind == .object && gray.2.kind == .object &&
          common/(a.width*a.height+b.width*b.height-common)>0.50)
    let hidden=CIImage(color:.gray).cropped(to:red.0.extent),flat=Array(repeating:UInt8(128),count:red.1.luma.count)
    _=read(red.0,red.1.luma)
    let missing=(0..<3).map{_ in read(hidden,flat)}
    let swapped=(0..<7).map{_ in read(gray.0,gray.1.luma)}
    check("原位置换成另一辆车不会恢复白框",(missing+swapped).allSatisfy{$0 == nil})
    let back=(0..<8).map{_ in read(red.0,red.1.luma)}
    check("红车重新出现后恢复原主体",back.suffix(3).allSatisfy{$0?.intersects(a) == true})
}
exit(failures == 0 ? 0:1)
