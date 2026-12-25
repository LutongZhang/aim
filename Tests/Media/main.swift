import Foundation
import Vision
import ImageIO
let w=SceneGrid.w, h=SceneGrid.h
for filename in CommandLine.arguments.dropFirst() {
    let url=URL(fileURLWithPath:filename)
    guard let src=CGImageSourceCreateWithURL(url as CFURL,nil),
          let image=CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:960] as CFDictionary) else {fatalError("decode failure")}
    let faces=VNDetectFaceRectanglesRequest(), bodies=VNDetectHumanRectanglesRequest()
    bodies.upperBodyOnly=false
    let saliency=VNGenerateAttentionBasedSaliencyImageRequest()
    try VNImageRequestHandler(cgImage:image).perform([faces,bodies,saliency])
    func top(_ b:CGRect)->CGRect {CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)}
    let people=(bodies.results ?? []).filter{$0.confidence>=0.55}.map{top($0.boundingBox)}
    let faceBoxes=(faces.results ?? []).map{top($0.boundingBox)}
    let face=faceBoxes.reduce(CGRect.null){$0.union($1)}
    let body=people.reduce(CGRect.null){$0.union($1)}
    let subject=face.isNull ? saliency.results?.first?.salientObjects?.first.map{top($0.boundingBox)} : face
    var gray=[UInt8](repeating:0,count:w*h)
    gray.withUnsafeMutableBytes { ptr in
        let ctx=CGContext(data:ptr.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!
        ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
    }
    let options=Framing.candidates(subject:subject,face:!face.isNull,grid:SceneGrid(pixels:gray),person:body.isNull ? nil:body)
    var scored=[(Framing,Float)](), seen=Set<String>()
    for f in options {
        precondition(body.isNull || f.rect.contains(body))
        precondition(face.isNull || f.rect.contains(face))
        let r=f.rect.applying(CGAffineTransform(scaleX:CGFloat(image.width),y:CGFloat(image.height))).integral
        if !seen.insert(String(describing:r)).inserted {continue}
        let request=VNCalculateImageAestheticsScoresRequest()
        try VNImageRequestHandler(cgImage:image.cropping(to:r)!).perform([request])
        if let score=request.results?.first?.overallScore,score.isFinite {scored.append((f,score))}
    }
    precondition(!scored.isEmpty)
    var best=[Framing]()
    for (f,_) in scored.sorted(by:{$0.1>$1.1}) {
        if !best.contains(where:{$0.title==f.title || $0.similar(to:f)}) {best.append(f)}
        if best.count==3 {break}
    }
    print(url.lastPathComponent,faceBoxes.count,people.count,scored.count,best.map{$0.title}.joined(separator:"、"))
}

// Controlled two-patch displacement on real photographs. No model calls.
// Weak/ambiguous texture can legitimately be rejected, so report coverage.
var found = 0, accurate = 0, total = 0
for filename in CommandLine.arguments.dropFirst() {
    let url = URL(fileURLWithPath:filename)
    guard let src = CGImageSourceCreateWithURL(url as CFURL,nil),
          let image = CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:480] as CFDictionary) else {fatalError()}
    var pixels = [UInt8](repeating:0,count:w*h)
    pixels.withUnsafeMutableBytes { ptr in
        let ctx = CGContext(data:ptr.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!
        ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
    }
    var moved = pixels
    for row in 0..<h {for col in 2..<w {moved[row*w+col] = pixels[row*w+col-2]}}
    let original = Scout(ultra:false,span:0.75,mainSpan:0.75,aspect:0.75,pose:nil,luma:pixels)
    let shot = ShotPlan(scout:original,frame:.full,subject:nil,face:false,liveSpan:0.75)
    let json = try String(contentsOfFile:"Docs/Photography/v2/examples/local.json",encoding:.utf8)
        .replacingOccurrences(of:"\"person\"",with:"\"region\"")
    let plan = PhotoPlan.decode(Data(json.utf8),face:nil,body:nil).first!
    let tracker = AnchorTracker(plan:plan,shot:shot)
    _ = tracker.update(light:pixels,pose:nil,faces:[],bodies:[])
    let boxes = tracker.update(light:moved,pose:nil,faces:[],bodies:[])
    for a in plan.visual.anchors {
        total += 1
        guard let box = boxes[a.id] else {continue}
        found += 1
        let expected = a.sourceBox.rect.offsetBy(dx:2/CGFloat(w),dy:0)
        if hypot(expected.midX-box.midX,expected.midY-box.midY) <= 0.02 {accurate += 1}
    }
}
print("Two-pixel displacement: total",total,"tracked",found,"within 2% of frame",accurate)
