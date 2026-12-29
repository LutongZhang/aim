#if os(macOS) || (DEBUG && targetEnvironment(simulator))
import Foundation
import simd

// A deterministic pinhole camera looking at a synthetic landscape.
// The projection is independent of the application's alignment decisions.
extension VisualMatch {
    var replayTurn:String? {
        guard let current = currentBox?.rect else {return nil}
        let dx = current.midX-targetBox.rect.midX, dy = current.midY-targetBox.rect.midY
        guard !aligned else {return nil}
        return abs(dx) >= abs(dy) ? (dx > 0 ? "→":"←") : (dy > 0 ? "↓":"↑")
    }
}

struct ReplayCamera {
    static let origin = simd_quatd(ix:0,iy:0,iz:0,r:1)
    var pose = origin
    var span = 1.5
    private(set) var lensZoom:CGFloat = 1
    private(set) var usingUltra = true
    var changed = false
    var simulatePair = false
    var movedSubject = false
    var body:CGRect {CGRect(x:movedSubject ? 0.24:0.36,y:0.38,width:0.12,height:0.32)}
    static let pairJSON = #"""
    {"plans":[{"id":"travel","title":"人景呼应","composition":"thirds","score":90,
    "reason":"人物靠左，保留右侧地标","preview":{"type":"crop","x":0,"y":0,"size":1},
    "visual":{"anchors":[
    {"id":"p","kind":"person","label":"人物","required":true,
     "sourceBox":{"x":0.36,"y":0.38,"width":0.12,"height":0.32},
     "target":{"cx":0.30,"cy":0.54,"height":0.32}},
    {"id":"m","kind":"landmark","label":"右侧地标","required":true,
     "sourceBox":{"x":0.58,"y":0.40,"width":0.15,"height":0.20},
     "target":{"cx":0.655,"cy":0.50,"height":null}}],
     "relations":[{"a":"p","b":"m","rule":"leftOf","gap":0.04}]},
     "geometry":{"pitch":null,"roll":null,"preferredZoom":0.5},"movement":null}]}
    """#
    static func pairedPlan() -> PhotoPlan? {
        let envelope:[String:Any] = ["status":"completed","output":[["type":"message",
            "content":[["type":"output_text","text":pairJSON]]]]]
        guard let data = try? JSONSerialization.data(withJSONObject:envelope),
              let payload = PhoneAI.decode(data,status:200).0 else {return nil}
        return PhotoPlan.decode(payload,face:nil,body:nil).first
    }
    static func proposals() -> [Framing] {
        let text = #"{"crops":[{"title":"湖岸","x":0.40,"y":0.25,"size":0.5},{"title":"山峰","x":0.15,"y":0.1,"size":0.5},{"title":"全景","x":0,"y":0,"size":1}]}"#
        let response:[String:Any] = ["status":"completed","output":[["type":"message","content":[["type":"output_text","text":text]]]]]
        guard let data = try? JSONSerialization.data(withJSONObject:response),
              let payload = PhoneAI.decode(data,status:200).0,
              let reply = try? JSONDecoder().decode(SceneReply.self,from:payload) else {return []}
        return reply.valid(face:nil)
    }
    var pixels:[UInt8] {
        let w = SceneGrid.w,h = SceneGrid.h
        var result = [UInt8]()
        result.reserveCapacity(w*h)
        for y in 0..<h {
            for x in 0..<w {
                let u = (Double(x)+0.5)/Double(w)-0.5
                let v = (Double(y)+0.5)/Double(h)-0.5
                let ray = pose.act(SIMD3(u*span*1.5,v*span*2,-1))
                let a = ray.x/max(0.01,-ray.z), b = ray.y/max(0.01,-ray.z)
                let ridge = 0.42 - 0.32*abs(sin(4*a+1))
                var tone = b > ridge ? 216 : (b > -0.16 ? 75 : 137)
                if b < -0.16 {tone += Int(20*sin(13*b+a))}
                if abs(a-0.35)<0.08 && abs(b)<0.17 {tone=33}
                if abs(a+0.35)<0.14 && b>0.46 && b<0.8 {tone=250}
                if simulatePair {
                    let dx = abs(CGFloat(u)+0.5-body.midX)/body.width
                    let dy = (0.5-CGFloat(v)-body.minY)/body.height
                    if (dy > 0 && dy < 0.23 && dx < 0.26) ||
                       (dy >= 0.23 && dy < 0.60 && dx < 0.5) ||
                       (dy >= 0.60 && dy < 1 && dx > 0.08 && dx < 0.37) {tone = 245}
                }
                result.append(UInt8(changed ? 255-tone : tone))
            }
        }
        return result
    }
    var scout:Scout {Scout(ultra:usingUltra,span:span,mainSpan:0.75,aspect:0.75,pose:pose,luma:pixels,
                           gravity:pose.inverse.act(SIMD3(0,-1,0)))}
    mutating func select(_ option:Framing,from ref:Scout) -> ShotPlan? {
        let main=Scout.LensRange(span:0.75,maximum:2),wide=Scout.LensRange(span:1.5,maximum:2)
        guard let lens=ref.cropLenses(option,main:main,wide:wide).first else {return nil}
        usingUltra=lens.ultra; lensZoom=lens.zoom
        span = (usingUltra ? wide.span:main.span)/lensZoom
        return ShotPlan(scout:ref,frame:option,subject:nil,face:false,liveSpan:span)
    }
    mutating func follow(_ cue:String) {
        let step = 0.055
        switch cue {
        case "→":pose = pose * simd_quatd(angle:-step,axis:SIMD3(0,1,0))
        case "←":pose = pose * simd_quatd(angle:step,axis:SIMD3(0,1,0))
        case "↑":pose = pose * simd_quatd(angle:step,axis:SIMD3(1,0,0))
        case "↓":pose = pose * simd_quatd(angle:-step,axis:SIMD3(1,0,0))
        default:break
        }
    }
}
#endif

#if DEBUG && targetEnvironment(simulator)
import UIKit
extension Camera {
    func replayImage(_ pixels:[UInt8]) -> UIImage {
        let w = SceneGrid.w,h = SceneGrid.h
        let topDown = (0..<h).reversed().flatMap {pixels[($0*w)..<(($0+1)*w)]}
        let provider = CGDataProvider(data:Data(topDown) as CFData)!
        return UIImage(cgImage:CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:w,
            space:CGColorSpaceCreateDeviceGray(),bitmapInfo:[],provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!)
    }
    func setupReplay() {
        replayView.frame = frame.bounds
        replayView.autoresizingMask = [.flexibleWidth,.flexibleHeight]
        frame.insertSubview(replayView,at:0)
        composeButton.removeTarget(nil,action:nil,for:.allEvents)
        composeButton.addTarget(self,action:#selector(replayStep),for:.touchUpInside)
        composeButton.setTitle("模拟转动",for:.normal)
        placeButton.isHidden = true
        expand.isEnabled = false
        expand.isOn = true
        resetReplay()
    }
    func replaySubject(_ point:CGPoint? = nil) {
        let body = replay.body
        let box = point.map{GuideFrames.centered($0,body.size)} ?? body
        showSubject(SubjectSeed(feature:.init(kind:.person,box:box,label:"人物"),scout:replay.scout,userSelected:point != nil))
        subjectUnavailable = false
        status.text = "白框是主体 · 点画面可更换"
    }
    func resetReplay() {
        clearComparison()
        replay = ReplayCamera()
        replay.simulatePair = ProcessInfo.processInfo.arguments.contains("-pair")
        clearSteering()
        options = []
        for tile in tiles {tile.isHidden = true}
        reset.isHidden = true
        composeButton.isHidden = true
        suggest.setTitle("推荐构图",for:.normal)
        replayView.image = replayImage(replay.pixels)
        lensLabel.text = "模拟 0.5×"
        replaySubject()
        view.setNeedsLayout()
    }
    func replayRecommend(_ mode:RecommendationMode) {
        let lock=mode.seed(selectedSubject)
        resetReplay()
        let reference = replay.scout
        scout = reference
        if mode.usesAI {
            guard let sample=ReplayCamera.pairedPlan() else {
                publishDirect([],model:"模拟响应",issue:"模拟 AI 方案无效");return
            }
            // Deterministic screen/selection fixture. Real Vision and provider
            // nominations are tested separately on the photographed scenes.
            let all=sample.visual.anchors
            let subsets=mode == .discover ? [[all[0]],[all[1]],all]:[[all[0]]]
            if let lock {showSubject(lock)}
            let list=subsets.map{anchors -> Option in
                var plan=PhotoPlan(id:anchors.map(\.id).joined(),title:anchors.count==2 ? "左右呼应":"主体取景",composition:"other",
                                  reason:anchors.count==2 ? "让人物和右侧地标在街景中呼应":"保住所选主体，背景无需单独对齐",
                                  score:nil,preview:sample.preview,visual:.init(anchors:anchors,relations:anchors.count==2 ? sample.visual.relations:[]),
                                  geometry:sample.geometry,movement:nil)
                plan.subjectIds=anchors.map(\.id)
                return Option(framing:plan.framing,score:0,thumbnail:replayImage(replay.pixels),plan:plan)
            }
            publishDirect(list,model:"模拟响应");return
        }
        if replay.simulatePair, let plan = ReplayCamera.pairedPlan() {
            publishDirect([Option(framing:plan.framing,score:90,thumbnail:replayImage(replay.pixels),plan:plan)],model:"模拟响应")
            return
        }
        // Five fixed local crops exercise the real scroll/selection controls.
        // The AI fixtures above keep their independent three-plan limit.
        let localFrames = ReplayCamera.proposals() + [
            Framing(title:"左侧山脊",rect:CGRect(x:0.03,y:0.32,width:0.5,height:0.5)),
            Framing(title:"右侧湖岸",rect:CGRect(x:0.48,y:0.40,width:0.5,height:0.5))
        ]
        let list = localFrames.map { f -> Option in
            let cg = replayView.image!.cgImage!
            let r = f.rect.applying(CGAffineTransform(scaleX:CGFloat(cg.width),y:CGFloat(cg.height))).integral
            return Option(framing:f,score:0,thumbnail:UIImage(cgImage:cg.cropping(to:r)!))
        }
        localList=list
        pool=list
        renderOptions(list,forPlacement:false,reviewed:false)
        status.text="本地推荐 · 点选构图"
    }
    func replayPick(_ item:Option) {
        guard let scout else {return}
        guard let shot=replay.select(item.framing,from:scout) else {return}
        steering = shot
        multiGuide = item.plan.map {MultiGuide($0)}
        lensLabel.text = String(format:"模拟 %.2g×",Double(replay.lensZoom)*(replay.usingUltra ? 0.5:1))
        composeButton.isHidden = false
        replayTick()
    }
    @objc func replayStep() {
        // Move from observed error, independent of the optional suggestion.
        guard let match = guidance?.matches.first, let direction = match.replayTurn else {return}
        if replay.simulatePair {replay.movedSubject = true} else {replay.follow(direction)}
        replayTick()
    }
    func replayTick() {
        replay.changed = ProcessInfo.processInfo.arguments.contains("-changedScene")
        let pixels = replay.pixels
        replayView.image = replayImage(pixels)
        guideStability = GuideStability()
        var anchors:[String:CGRect] = [:]
        if let plan = multiGuide?.plan,let shot = steering {
            anchors = AnchorTracker(plan:plan,shot:shot).update(light:pixels,pose:replay.pose,faces:[],bodies:[replay.body])
        }
        for i in 0..<8 {
            steer(nil,face:false,pose:replay.pose,cameraWaits:[],light:pixels,time:Double(i)*0.125,anchors:anchors)
        }
    }
    func replayCapture() {
        guard let data = replayView.image?.pngData() else {return}
        do {
            try data.write(to:FileManager.default.temporaryDirectory.appendingPathComponent("aim-test.png"),options:.atomic)
            status.text = "模拟照片已保存"
        } catch {status.text = "模拟保存失败"}
    }
}
#endif
