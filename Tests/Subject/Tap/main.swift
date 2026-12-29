import CoreImage
import Foundation
import ImageIO
import simd
import Vision

// Each row is a fresh click. The expected box (left, top, right, bottom)
// and threshold are only used after detection, never to initialize it.
struct TapCase {
    let name, file, kind: String
    let point: CGPoint
    let expected: CGRect
    let minimum: CGFloat

    init(_ name: String, _ file: String, _ kind: String, _ x: CGFloat, _ y: CGFloat,
         _ left: CGFloat, _ top: CGFloat, _ right: CGFloat, _ bottom: CGFloat, _ minimum: CGFloat) {
        self.name = name; self.file = file; self.kind = kind
        point = CGPoint(x: x, y: y)
        expected = CGRect(x: left, y: top, width: right-left, height: bottom-top)
        self.minimum = minimum
        precondition(expected.contains(point) && Framing.full.rect.contains(expected), name)
    }
}

let cases = [
    TapCase("雪地猫", "Special/cat.jpg", "cat", 0.58, 0.51, 0.20, 0.09, 0.96, 0.93, 0.80),
    TapCase("金毛犬", "Special/dog.jpg", "dog", 0.57, 0.51, 0.23, 0.065, 0.92, 0.95, 0.80),
    TapCase("湖边行人", "Commons/0-1.jpg", "person", 0.25, 0.56, 0.13, 0.323, 0.42, 0.858, 0.80),
    TapCase("手持相机", "Special/close.jpg", "object", 0.52, 0.49, 0.32, 0.33, 0.76, 0.63, 0.50),
    TapCase("绿植", "Special/plant.jpg", "object", 0.54, 0.47, 0, 0.13, 1, 1, 0.50),
    TapCase("窗台中间花盆", "Special/window.jpg", "object", 0.44, 0.46, 0.20, 0.19, 0.70, 0.65, 0.50),
    TapCase("停车场红车", "Discovery/parking.jpg", "object", 0.24, 0.83, 0.217, 0.720, 0.263, 0.933, 0.50),
    TapCase("同图灰车", "Discovery/parking.jpg", "object", 0.50, 0.80, 0.466, 0.696, 0.541, 0.910, 0.50)
]
// Additional hard cases for whole subjects and competing objects in one scene.
let validationCases = [
    TapCase("台阶虎斑猫", "Special/tabby.jpg", "cat", 0.69, 0.42, 0.050, 0.211, 0.960, 0.878, 0.80),
    TapCase("野餐双人中点右侧人物", "Commons/0-6.jpg", "person", 0.666, 0.348, 0.520, 0.053, 0.823, 1.0, 0.80)
]
let deskCases = [
    TapCase("工位纸杯", "Discovery/desk.jpg", "object", 0.817, 0.640, 0.755, 0.526, 0.879, 0.788, 0.50),
    TapCase("同图耳机", "Discovery/desk.jpg", "object", 0.452, 0.622, 0.277, 0.514, 0.559, 0.727, 0.50)
]

let ci = CIContext()
func load(_ file:String) throws -> CGImage {
    let url = URL(fileURLWithPath:"TestAssets/"+file)
    guard let src = CGImageSourceCreateWithURL(url as CFURL,nil),
          let photo = CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,
              kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:1000] as CFDictionary)
    else {throw CocoaError(.fileReadCorruptFile)}
    return photo
}
struct TapFrame {
    let scout:Scout, image:CIImage, handler:VNImageRequestHandler
    // One photograph has no motion sequence. Only the local optical replay uses
    // this explicit, initially level virtual camera; cloud/flat controls keep their original inputs.
    var levelScout:Scout {
        Scout(ultra:scout.ultra,span:scout.span,mainSpan:scout.mainSpan,aspect:scout.aspect,
              pose:simd_quatd(ix:0,iy:0,iz:0,r:1),luma:scout.luma,gravity:SIMD3(0,-1,0))
    }
    let faces,bodies:[CGRect],pets:[PetDetection]
    init(_ photo:CGImage,bodyThreshold:Float = 0.5) throws {
        image = CIImage(cgImage:photo)
        let w = SceneGrid.w,h = SceneGrid.h
        let small = image.transformed(by:CGAffineTransform(scaleX:CGFloat(w)/image.extent.width,y:CGFloat(h)/image.extent.height))
        var light = [UInt8](repeating:0,count:w*h)
        light.withUnsafeMutableBytes {ci.render(small,toBitmap:$0.baseAddress!,rowBytes:w,
            bounds:CGRect(x:0,y:0,width:w,height:h),format:.L8,colorSpace:CGColorSpaceCreateDeviceGray())}
        scout = Scout(ultra:false,span:0.75,mainSpan:0.75,aspect:image.extent.width/image.extent.height,pose:nil,luma:LumaGrid.flipRows(light))
        handler = VNImageRequestHandler(cgImage:photo)
        let face = VNDetectFaceRectanglesRequest(), person = VNDetectHumanRectanglesRequest()
        person.upperBodyOnly = false
        try handler.perform([face,person])
        faces = (face.results ?? []).map{let b = $0.boundingBox; return CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)}
        bodies = HumanDetection.boxes(person,handler:handler,threshold:bodyThreshold)
        pets = PetDetection.detect(handler,mirrored:{VNImageRequestHandler(cgImage:photo,orientation:.upMirrored)})
    }
    func pick(_ point:CGPoint?,prior:SubjectSeed? = nil) -> LocalScene.Feature? {
        SubjectSeed.detect(image,frame:scout,faces:faces,bodies:bodies,pets:pets,tap:point,prior:prior)
    }
}
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--style-study" {
    try StyleStudy.run()
    exit(0)
}
if CommandLine.arguments.dropFirst().first == "--tap-shot" {
    try runShots()
    exit(0)
}
if CommandLine.arguments.dropFirst().first == "--tap-modes" {
    try runModes()
    exit(0)
}
if let flag = CommandLine.arguments.dropFirst().first,let ai = AIPhase(rawValue:flag) {
    try AIStudy.run(ai)
    exit(0)
}
if let flag=CommandLine.arguments.dropFirst().first,flag.hasPrefix("--discover-ai-") {
    try DiscoveryStudy.run(flag)
    exit(0)
}

var passed = 0
for c in cases {
    do {
        guard let hit = try autoreleasepool(invoking: { try TapFrame(load(c.file)).pick(c.point) }) else {
            print("FAIL \(c.name) tap=\(c.point) 未检出"); continue
        }
        let b = hit.box, overlap = b.intersection(c.expected)
        let area = overlap.isNull ? 0 : overlap.width * overlap.height
        let iou = area / (b.width*b.height + c.expected.width*c.expected.height - area)
        let kind = hit.species ?? hit.kind.rawValue
        let ok = kind == c.kind && b.contains(c.point) && iou >= c.minimum
        if ok { passed += 1 }
        print("\(ok ? "PASS" : "FAIL") \(c.name) tap=\(c.point) \(kind) box=" +
              String(format: "[%.3f,%.3f,%.3f,%.3f] IoU=%.3f (≥%.2f)", b.minX,b.minY,b.maxX,b.maxY,iou,c.minimum))
    } catch {
        print("FAIL \(c.name) \(c.file): \(error)")
    }
}
print("首次点选：\(passed)/\(cases.count) 通过")
exit(passed == cases.count ? 0 : 1)
