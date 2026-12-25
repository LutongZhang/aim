import Foundation
import Vision
import ImageIO

func top(_ b:CGRect) -> CGRect { CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height) }
func xy(_ b:CGRect) -> [CGFloat] { [b.minX,b.minY,b.maxX,b.maxY] }

struct Frame {
    let grid:SceneGrid, bodies:[CGRect], faces:[CGRect], pets:[PetDetection]
    let handler:VNImageRequestHandler
    var light:[UInt8] {(0..<96).reversed().flatMap{grid.pixels[$0*72..<($0+1)*72]}}
    init(_ image:CGImage) throws {
        var bytes = [UInt8](repeating:0,count:72*96)
        bytes.withUnsafeMutableBytes {
            let c = CGContext(data:$0.baseAddress,width:72,height:96,bitsPerComponent:8,bytesPerRow:72,
                              space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!
            c.draw(image,in:CGRect(x:0,y:0,width:72,height:96))
        }
        grid = SceneGrid(pixels:bytes)
        handler = VNImageRequestHandler(cgImage:image)
        let people = VNDetectHumanRectanglesRequest(), face = VNDetectFaceRectanglesRequest()
        people.upperBodyOnly = false
        try handler.perform([people,face])
        bodies = HumanDetection.boxes(people,handler:handler)
        faces = (face.results ?? []).map{top($0.boundingBox)}
        pets = PetDetection.detect(handler,mirrored:{ VNImageRequestHandler(cgImage:image,orientation:.upMirrored) })
    }
}

func score(_ image:CGImage) throws -> Float {
    let request = VNCalculateImageAestheticsScoresRequest()
    try VNImageRequestHandler(cgImage:image).perform([request])
    guard let s = request.results?.first?.overallScore,s.isFinite else {throw CocoaError(.fileReadUnknown)}
    return s
}
struct Choice {
    let frame:Framing, value:Float, plan:PhotoPlan
}
func test(_ path:String) throws -> [String:Any] {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath:path) as CFURL,nil),
          let photo = CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:1280] as CFDictionary)
    else {throw CocoaError(.fileReadCorruptFile)}
    let size = CGAffineTransform(scaleX:CGFloat(photo.width),y:CGFloat(photo.height))
    let source = try Frame(photo)
    let scout = Scout(ultra:true,span:1.5,mainSpan:0.75,aspect:CGFloat(photo.width)/CGFloat(photo.height),pose:nil,luma:source.light)
    let obj = VNGenerateObjectnessBasedSaliencyImageRequest()
    let att = VNGenerateAttentionBasedSaliencyImageRequest()
    try source.handler.perform([obj,att])
    let marks = (obj.results?.first?.salientObjects ?? []).map{top($0.boundingBox)}
    let extra = (att.results?.first?.salientObjects ?? []).prefix(1).map{top($0.boundingBox)}
    let base = try score(photo)
    var result:[String:Any] = ["base":base,"choices":[],"people":source.bodies.count]
    // Independent test-only search. No labels, Vision detections or app ranking hints.
    var probes = [(CGRect,Float)]()
    for side:CGFloat in [0.5,0.73] {
        for y in 0...4 {
            for x in 0...4 {
                let r = CGRect(x:CGFloat(x)*(1-side)/4,y:CGFloat(y)*(1-side)/4,width:side,height:side)
                guard let cg = photo.cropping(to:r.applying(size)) else {continue}
                let v = try autoreleasepool {try score(cg)}
                probes.append((r,v))
            }
        }
    }
    var picks = [CGRect]()
    var alt = [[String:Any]]()
    for (r,v) in probes.sorted(by:{$0.1 > $1.1}) {
        if picks.contains(where:{hypot($0.midX-r.midX,$0.midY-r.midY)<0.24}) {continue}
        picks.append(r)
        alt.append(["rect":xy(r),"score":v])
        if picks.count == 3 {break}
    }
    result["search"] = alt
    guard let scene = LocalScene.select(reference:scout,faces:source.faces,bodies:source.bodies,pets:source.pets,
                                         salient:marks+extra,tap:nil) else {return result}
    let f = scene.primary
    result["subject"] = xy(f.box)
    result["kind"] = f.label
    let portrait = f.kind == .person || f.kind == .face ? PortraitReading.measure(source.handler,box:f.box,isFace:f.kind == .face):nil
    let body = source.bodies.reduce(CGRect.null){$0.union($1)}
    let proposals = Framing.candidates(subject:f.box,face:f.kind == .face,grid:source.grid,
        person:body.isNull ? nil:body,secondary:marks,mainSide:scout.mainSide,portrait:portrait)
    var cache = [String:Float](), ranked = [Choice]()
    for item in proposals where item.rect.contains(f.box) {
        let key = String(describing:item.rect)
        guard let crop = photo.cropping(to:item.rect.applying(size)) else {continue}
        let value = try cache[key] ?? score(crop)
        cache[key] = value
        if let plan = scene.plan(item,score:value) {ranked.append(Choice(frame:item,value:value,plan:plan))}
    }
    ranked.sort{$0.value > $1.value}
    var best = [Choice]()
    for item in ranked {
        if best.contains(where:{$0.frame.title == item.frame.title || $0.frame.similar(to:item.frame)}) {continue}
        best.append(item)
        if best.count == 3 {break}
    }
    if best.allSatisfy({scout.needsUltra($0.frame)}),let main = ranked.first(where:{!scout.needsUltra($0.frame)}),
       let last = best.last,main.value >= last.value-0.12 {
        if best.count == 3 {best.removeLast()}
        best.append(main)
    }
    func replay(_ choice:Choice) throws -> [String:Any] {
        let goal = choice.frame.rect
        var window = goal
        let delta = goal.width*0.08
        window.origin.x += goal.midX < 0.5 ? delta : -delta
        guard Framing.full.rect.contains(window) else {return ["state":"无平移空间"]}
        let shot = ShotPlan(scout:scout,frame:choice.frame,subject:f.box,face:f.kind == .face,liveSpan:scout.span*goal.width)
        let tracker = AnchorTracker(plan:choice.plan,shot:shot)
        var guide = MultiGuide(choice.plan,portrait:portrait)
        var steps = [String]()
        for step in 0...8 {
            guard Framing.full.rect.contains(window),let image = photo.cropping(to:window.applying(size)) else {break}
            let live = try Frame(image)
            let boxes = tracker.update(light:live.light,pose:nil,faces:live.faces,bodies:live.bodies,pets:live.pets)
            let reading = portrait.flatMap { _ in boxes["main"].map { PortraitReading.measure(live.handler,box:$0,isFace:f.kind == .face) } }
            var g:Guidance!
            for tick in 0..<9 {
                g = guide.update(shot:shot,boxes:boxes,light:live.light,pose:nil,angles:CameraAngles(x:0,y:-1,z:0),
                    turning:tick==0,time:Double(step*9+tick)/8,cameraReady:true,live:reading)
            }
            let error = hypot(window.midX-goal.midX,window.midY-goal.midY)/goal.width
            if g.ready {return ["state":error <= 0.05 ? "对齐":"误报对齐","steps":steps,"error":error]}
            guard let hint = g.suggestion else {return ["state":"无提示","steps":steps,"error":error]}
            steps.append(hint.direction)
            let move = goal.width*0.035
            switch (hint.action,hint.direction) {
            case ("pan","left"):window.origin.x -= move
            case ("pan","right"):window.origin.x += move
            case ("tilt","up"):window.origin.y -= move
            case ("tilt","down"):window.origin.y += move
            default:return ["state":"需其他动作","steps":steps]
            }
        }
        return ["state":"越界或超时","steps":steps]
    }
    result["choices"] = try best.map { item -> [String:Any] in
        ["title":item.frame.title,"rect":xy(item.frame.rect),"score":item.value,"replay":try replay(item)]
    }
    return result
}

var data = [String:Any]()
for file in CommandLine.arguments.dropFirst(2) {
    let key = URL(fileURLWithPath:file).deletingPathExtension().lastPathComponent
    data[key] = try autoreleasepool {try test(file)}
    print(key)
}
try JSONSerialization.data(withJSONObject:data,options:[.prettyPrinted,.sortedKeys]).write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
