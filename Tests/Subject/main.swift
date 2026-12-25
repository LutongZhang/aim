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
exit(failures == 0 ? 0:1)
