import Foundation
import Vision
import ImageIO
import CoreImage

// Run the shipped detectors, candidate generator and tracker. Independent
// fixture expectations are checked by run.py, not by these measurements.
struct Input:Decodable {
    let path:String, kind:String
    let points:[[CGFloat]]
    let video:Bool
}
func rect(_ b:CGRect) -> [CGFloat] {[b.minX,b.minY,b.maxX,b.maxY]}
func flip(_ b:CGRect) -> CGRect {CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)}
func process(_ input:Input) throws -> [String:Any] {
    let files = input.video ? try FileManager.default.contentsOfDirectory(atPath:input.path)
        .filter{$0.hasSuffix(".jpg")}.sorted().map{input.path+"/"+$0} : [input.path]
    var still = Stillness(), tracker:AnchorTracker?, reference:ShotPlan?
    var previous:PetDetection?
    var frames = [[String:Any]]()
    for (index,path) in files.enumerated() {
        func measure() throws {
            guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath:path) as CFURL,nil),
                  let photo = CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,
                    kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:1000] as CFDictionary)
            else {throw CocoaError(.fileReadCorruptFile)}
            let handler = VNImageRequestHandler(cgImage:photo)
            var grid = [UInt8](repeating:0,count:72*96)
            grid.withUnsafeMutableBytes {
                let c = CGContext(data:$0.baseAddress,width:72,height:96,bitsPerComponent:8,bytesPerRow:72,
                    space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!
                c.draw(photo,in:CGRect(x:0,y:0,width:72,height:96))
            }
            var luma = [UInt8]()
            for y in (0..<96).reversed() {luma.append(contentsOf:grid[y*72..<(y+1)*72])}
            let scout = Scout(ultra:false,span:0.75,mainSpan:0.75,aspect:CGFloat(photo.width)/CGFloat(photo.height),pose:nil,luma:luma)
            let shot = ShotPlan(scout:scout,frame:.full,subject:nil,face:false,liveSpan:scout.span)
            if reference == nil {reference = shot}
            var info:[String:Any] = ["stable":still.ready(luma,time:Double(index)/4,rotating:false),
                "similar":reference!.verifyScene(luma,pose:nil,excluding:nil) == .similar]
            let human = VNDetectHumanRectanglesRequest(), faces = VNDetectFaceRectanglesRequest()
            human.upperBodyOnly = false
            if !input.video || input.kind == "person" {try handler.perform([human,faces])}
            let bodies = !input.video || input.kind == "person" ? HumanDetection.boxes(human,handler:handler) : []
            let heads = (faces.results ?? []).map{flip($0.boundingBox)}
            let pets = !input.video || ["cat","dog"].contains(input.kind) ? PetDetection.detect(handler,mirrored:{ VNImageRequestHandler(cgImage:photo,orientation:.upMirrored) },previous:previous):[]
            previous = pets.count == 1 ? pets.first:nil
            info["face"] = heads.map(rect)
            info["person"] = bodies.map(rect)
            for species in ["cat","dog"] {info[species] = pets.filter{$0.species==species}.map{rect($0.box)}}
            if input.video {
                if tracker == nil,let first = pets.first(where:{$0.species==input.kind}) {
                    let feature = LocalScene.Feature(kind:.animal,box:first.box,label:"宠物",species:first.species)
                    if let plan = LocalScene(primary:feature,background:[]).plan(.full,score:0.5) {
                        tracker = AnchorTracker(plan:plan,shot:shot)
                    }
                }
                if let box = tracker?.update(light:luma,pose:nil,faces:heads,bodies:bodies,pets:pets)["main"] {
                    info["track"] = rect(box)
                }
            } else {
                let g = SceneGrid(pixels:grid)
                let seeds = input.points.map{CGPoint(x:$0[0],y:$0[1])}
                var locked:LocalScene.Feature?
                if let tap = seeds.first,input.kind == "object" {
                    if let f = SubjectSeed.detect(CIImage(cgImage:photo),frame:scout,faces:heads,bodies:bodies,pets:pets,tap:tap,prior:nil) {
                        locked = f
                        info["object"] = [rect(f.box)]
                        info["selected"] = f.kind.rawValue
                    }
                }
                if input.kind == "line" {
                    info["lines"] = seeds.compactMap { p -> [CGFloat]? in
                        guard let line = g.leadingSegment(in:Framing.full.rect,target:p) else {return nil}
                        return [line.start.x,line.start.y,line.end.x,line.end.y]
                    }
                }
                let scene = LocalScene.select(reference:scout,faces:heads,bodies:bodies,pets:pets,salient:[],tap:nil,locked:locked)
                if let scene {
                    let f = scene.primary
                    var portrait:PortraitReading?
                    if f.kind == .person || f.kind == .face {
                        portrait = PortraitReading.measure(handler,box:f.box,isFace:f.kind == .face)
                        info["style"] = portrait?.style(1).rawValue
                        if let eyes = portrait?.eyes {info["eyes"] = [eyes.x,eyes.y]}
                    }
                    info["primary"] = f.kind.rawValue
                    info["box"] = rect(f.box)
                    let body = bodies.reduce(CGRect.null){$0.union($1)}
                    let candidates = Framing.candidates(subject:f.box,face:f.kind == .face,grid:g,
                        person:body.isNull ? nil:body,
                        mainSide:0.5,portrait:portrait)
                    info["plans"] = candidates.compactMap { item -> [String:Any]? in
                        guard let plan = scene.plan(item,score:0.5) else {return nil}
                        return ["name":item.title,"rect":rect(item.rect),"required":plan.visual.anchors.filter(\.required).count]
                    }
                }
            }
            frames.append(info)
        }
        try autoreleasepool(invoking:measure)
    }
    return ["frames":frames]
}
let inputs = try JSONDecoder().decode([String:Input].self,from:Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1])))
var results = [String:[String:Any]]()
for id in inputs.keys.sorted() {
    results[id] = try process(inputs[id]!)
    print("measured",id)
}
// Reacquisition test with real detections and measured scene luminance.
// Keep the same tracking session when the subject disappears or changes species.
func recovery(_ key:String,other:String) -> [Bool] {
    func sample(_ name:String) -> ([UInt8],[PetDetection]) {
        let raw = CGImageSourceCreateWithURL(URL(fileURLWithPath:inputs[name]!.path) as CFURL,nil)!
        let image = CGImageSourceCreateThumbnailAtIndex(raw,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:1000] as CFDictionary)!
        var bytes = [UInt8](repeating:0,count:72*96)
        bytes.withUnsafeMutableBytes {
            let ctx = CGContext(data:$0.baseAddress,width:72,height:96,bitsPerComponent:8,bytesPerRow:72,
                space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!
            ctx.translateBy(x:0,y:96);ctx.scaleBy(x:1,y:-1)
            ctx.draw(image,in:CGRect(x:0,y:0,width:72,height:96))
        }
        return (bytes,PetDetection.detect(VNImageRequestHandler(cgImage:image)))
    }
    let first = sample(key)
    guard let animal = first.1.first(where:{$0.species == key}) else {return []}
    let scene = LocalScene(primary:.init(kind:.animal,box:animal.box,label:key,species:key),background:[])
    guard let plan = scene.plan(.full,score:0.5) else {return []}
    let scout = Scout(ultra:false,span:0.75,mainSpan:0.75,aspect:0.75,pose:nil,luma:first.0)
    let shot = ShotPlan(scout:scout,frame:.full,subject:animal.box,face:false,liveSpan:0.75)
    let tracker = AnchorTracker(plan:plan,shot:shot)
    return [first,sample("7-8"),sample(other),first].map { s in
        tracker.update(light:s.0,pose:nil,faces:[],bodies:[],pets:s.1)["main"] != nil
    }
}
for (key,other) in [("cat","dog"),("dog","cat")] {results[key]?["recovery"] = recovery(key,other:other)}
try JSONSerialization.data(withJSONObject:results,options:[.sortedKeys]).write(to:URL(fileURLWithPath:CommandLine.arguments[2]))
