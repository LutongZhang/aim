import Foundation
import CoreImage
import simd
let options = ReplayCamera.proposals()
precondition(options.count == 3)
var stable = Stillness()
let base = ReplayCamera().scout
for i in 0...8 {
    let ready = stable.ready(base.luma,time:Double(i)*0.125,rotating:i<2)
    precondition(ready == (i>=7))
}
for (i,option) in options.enumerated() {
    var camera = ReplayCamera()
    let target = camera.select(option,from:base)!
    var turns = [String]()
    var success = false
    for _ in 0..<32 {
        let pair = target.frames(pose:camera.pose,box:nil,isFace:false,placement:nil)
        var result = target.evaluate(pair:pair,placement:nil,pose:camera.pose,live:camera.pixels,
                                     stable:true,level:true,cameraReady:true)
        result.suggestion = nil
        if result.ready {success = true;break}
        guard let cue = result.matches.first?.replayTurn else {break}
        camera.follow(cue)
        turns.append(cue)
    }
    let forward = camera.pose.act(SIMD3(0,0,-1))
    let x = 0.5-forward.x/(2*forward.z*base.span*base.aspect)
    let y = 0.5+forward.y/(2*forward.z*base.span)
    let error = max(abs(x-option.rect.midX),abs(y-option.rect.midY))
    print(option.title,turns.joined(),turns.count,"steps; center error",error,"ready",success)
    precondition(success && error < 0.045 && (i != 0 || turns.first == "→"))
    camera.changed = true
    let pair = target.frames(pose:camera.pose,box:nil,isFace:false,placement:nil)
    precondition(target.evaluate(pair:pair,placement:nil,pose:camera.pose,live:camera.pixels,
                                 stable:true,level:true,cameraReady:true).state == .replan)
}
print("Replay OK: 3 targets, 3 changed-background rejections")

// A tilted source, rightward aim, and two different fields of view. The comparison
// image is ray-traced from the scene itself, independently of Core Image's transform.
do {
    var original=ReplayCamera()
    original.pose=simd_quatd(angle:0.21,axis:SIMD3(0,1,0))*simd_quatd(angle:-0.13,axis:SIMD3(0,0,1))
    let ref=original.scout, f=Framing(title:"层次构图",rect:CGRect(x:0.33,y:0.22,width:0.54,height:0.54))
    let view=LocalView(f,scout:ref)!
    precondition(view.framing.rect==f.rect)
    let expected=[CGPoint.zero,CGPoint(x:1,y:0),CGPoint(x:1,y:1),CGPoint(x:0,y:1)]
    for (c,p) in zip(view.sourceCorners,expected) {
        let q=view.project(c)!
        precondition((0...1).contains(c.x) && (0...1).contains(c.y) && hypot(p.x-q.x,p.y-q.y)<1e-8)
    }
    let targetUp=view.pose.inverse.act(SIMD3(0,1,0))
    precondition(abs(targetUp.x)<1e-9 && targetUp.y>0)
    let originalAim=view.project(CGPoint(x:f.rect.midX,y:f.rect.midY))!
    precondition(hypot(originalAim.x-0.5,originalAim.y-0.5)<1e-9)
    let smaller=LocalView(.full,scout:ref)!
    precondition(smaller.framing.rect.width<1 && smaller.framing.title=="调平取景")
    precondition(!smaller.contains(CGRect(x:0,y:0,width:0.04,height:0.04)))
    var missingGravity=ref;missingGravity.gravity=nil
    precondition(LocalView(f,scout:missingGravity)==nil)
    var down=ref;down.gravity=SIMD3(0,0,-1)
    precondition(LocalView(.full,scout:down)==nil)

    let w=SceneGrid.w,h=SceneGrid.h
    let bytes=LumaGrid.flipRows(original.pixels)
    let provider=CGDataProvider(data:Data(bytes) as CFData)!
    let cg=CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:w,
        space:CGColorSpaceCreateDeviceGray(),bitmapInfo:[],provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
    let ci=CIContext(),input=CIImage(cgImage:cg)
    let projected=view.render(input,using:ci)!,old=ci.createCGImage(input,from:f.photoRect(input.extent))!
    var camera=original;camera.span=ref.span*f.rect.width;camera.pose=view.pose
    let target=LumaGrid.flipRows(camera.pixels)
    func mae(_ image:CGImage)->Double {
        let result=SceneGrid(snapshot:image).pixels
        return zip(result,target).reduce(0.0){$0+abs(Double($1.0)-Double($1.1))}/Double(target.count)
    }
    let warped=mae(projected),flat=mae(old)
    precondition(warped<flat)
    let b=CGRect(x:0.43,y:0.40,width:0.12,height:0.16)
    let scene=LocalScene(primary:.init(kind:.object,box:b,label:"主体"),background:[])
    let plan=scene.plan(view.framing,score:0.5,view:view)!,box=view.project(b)!
    let a=plan.visual.anchors[0]
    precondition(abs(a.target.cx-box.midX)<1e-9 && abs(a.target.cy-box.midY)<1e-9 && abs(a.target.height!-box.height)<1e-9)
    let shot=ShotPlan(scout:ref,frame:f,subject:b,face:false,liveSpan:camera.span,view:view)
    func settled(_ pose:simd_quatd?,_ live:CGRect)->Guidance {
        var guide=MultiGuide(plan),g:Guidance!
        for tick in 0...8 {g=guide.update(shot:shot,boxes:["main":live],light:camera.pixels,pose:pose,angles:nil,
                                         turning:false,time:Double(tick)/8,cameraReady:true)}
        return g
    }
    let wrong=settled(ref.pose,box)
    precondition(wrong.matches[0].aligned && wrong.state == .aligning && wrong.suggestion?.direction=="right")
    let rolled=settled(view.pose*simd_quatd(angle:0.12,axis:SIMD3(0,0,1)),box)
    precondition(rolled.matches[0].aligned && rolled.suggestion?.action=="roll" && !rolled.ready)
    precondition(settled(nil,box).state == .evaluating)
    let ready=settled(view.pose,box)
    precondition(ready.ready && ready.localViewError?.suggestion==nil && ready.matches[0].targetBox.rect==box)
    precondition(!settled(view.pose,box.offsetBy(dx:0.041,dy:0)).ready)
    precondition(settled(view.pose,box.offsetBy(dx:0.039,dy:0)).ready)
    print("Local level view OK: ray-traced frame MAE",warped,"vs old crop",flat,"; four corners, projected anchors, wrong aim/roll veto and 4% subject tolerance")
}

// Independently render a fixed landmark through the selected pinhole lens. A
// 73%-wide crop must actually magnify the pixels, not only change the UI label.
do {
    var camera=ReplayCamera()
    let source=camera.scout, f=Framing(title:"取景",rect:CGRect(x:0.135,y:0.135,width:0.73,height:0.73))
    func landmarkWidth(_ pixels:[UInt8]) -> Int {
        let start=SceneGrid.h/2*SceneGrid.w
        return pixels[start..<(start+SceneGrid.w)].filter{$0==33}.count
    }
    let before=landmarkWidth(camera.pixels)
    let plan=camera.select(f,from:source)!
    let after=landmarkWidth(camera.pixels)
    precondition(camera.usingUltra && abs(plan.longAxis/source.span-0.73)<1e-10)
    precondition(before>0 && after>before && abs(Double(after)-Double(before)/0.73)<=1)
    print("Rendered 73% crop: landmark",before,"→",after,"pixels at ultra",camera.lensZoom)
}

// Optional FFmpeg fixture, portrait, 8 fps, grayscale, bottom-up.
if CommandLine.arguments.count == 2 {
    let bytes = try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))
    let n = SceneGrid.w*SceneGrid.h
    precondition(bytes.count >= n && bytes.count % n == 0)
    var frames = Stillness()
    var settled = 0, similar = 0
    var reference = base
    reference.luma = Array(bytes.prefix(n))
    let plan = ShotPlan(scout:reference,frame:.full,subject:nil,face:false,liveSpan:reference.span)
    for i in 0..<(bytes.count/n) {
        let grid = Array(bytes[(i*n)..<((i+1)*n)])
        if frames.ready(grid,time:Double(i)/8,rotating:false) {settled += 1}
        if plan.verifyScene(grid,pose:reference.pose,excluding:nil) == .similar {similar += 1}
    }
    print("Fixture frames",bytes.count/n,"stable",settled,"similar to first",similar)
    if ProcessInfo.processInfo.environment["AIM_EXPECT_STILL"] == "1" {
        precondition(settled > 0 && similar == bytes.count/n)
    }
}

// Check displayed geometry separately from the text instructions.
do {
    let camera = ReplayCamera()
    let base = camera.scout
    let plan = ShotPlan(scout:base,frame:options[0],subject:nil,face:false,liveSpan:base.mainSpan)
    let start = plan.frames(pose:base.pose,box:nil,isFace:false,placement:nil)!
    precondition(start.sightLine && start.target.midX < start.current!.midX)
    var moved = camera
    moved.follow("→")
    let step = plan.frames(pose:moved.pose,box:nil,isFace:false,placement:nil)!
    precondition(step.target == start.target && step.current!.midX < start.current!.midX)
    let face = CGRect(x:0.42,y:0.36,width:0.09,height:0.12)
    let portrait = ShotPlan(scout:base,frame:options[2],subject:face,face:true,liveSpan:base.span)
    let live = face.offsetBy(dx:0.09,dy:0)
    let pair = portrait.frames(pose:base.pose,box:live,isFace:true,placement:nil)!
    precondition(!pair.sightLine && pair.current == live && abs(pair.target.midX-face.midX)<0.001)
    precondition(portrait.frames(pose:base.pose,box:nil,isFace:false,placement:nil)?.current == nil)
    precondition(portrait.frames(pose:base.pose,box:live,isFace:false,placement:nil)?.current == nil)
    let place = Placement(title:"左三分",box:face)
    let waiting = portrait.frames(pose:base.pose,box:nil,isFace:false,placement:place)!
    precondition(waiting.current == nil && waiting.target == face)
    var gate = GuideStability()
    func test(_ t:Double,_ b:CGRect?,_ turning:Bool = false) -> Bool {
        gate.ready(base.luma,box:b,turning:turning,time:t)
    }
    precondition(!test(0,face) && !test(0.55,face) && test(0.61,face))
    precondition(!test(0.7,live) && !test(1.2,live) && test(1.31,live))
    precondition(!test(1.4,live,true) && !test(1.9,live) && test(2.01,live))
    precondition(!test(2.1,nil))
    print("Guide frames, lost subject, placement, motion and 600 ms stability OK")
}

// The suggested pan is ignored. Move the synthetic face, keeping the camera
// orientation fixed and deliberately outside the old sight-line tolerance.
do {
    let source = CGRect(x:0.45,y:0.45,width:0.1,height:0.1)
    let plan = ShotPlan(scout:base,frame:options[0],subject:source,face:true,liveSpan:base.span)
    precondition(abs(plan.offset(ReplayCamera.origin)!.x) > 0.04)
    let goal = GuideFrames.centered(plan.goal!,source.size)
    func measure(_ box:CGRect?,stable:Bool = true,level:Bool = true,cameraReady:Bool = true) -> Guidance {
        let pair = plan.frames(pose:base.pose,box:box,isFace:true,placement:nil)
        return plan.evaluate(pair:pair,placement:nil,pose:base.pose,live:base.luma,
                             stable:stable,level:level,cameraReady:cameraReady)
    }
    let before = measure(source)
    precondition(before.suggestion?.action == "pan" && before.suggestion?.required == false)
    let half = measure(goal.offsetBy(dx:0.10,dy:0))
    let done = measure(goal)
    precondition(half.matches[0].matchScore > before.matches[0].matchScore)
    precondition(done.ready && done.suggestion == nil && done.matches[0].aligned)
    precondition(done.matches[0].matchScore > half.matches[0].matchScore)
    precondition(!measure(goal,stable:false).ready && !measure(goal,level:false).ready)
    precondition(!measure(goal,cameraReady:false).ready && !measure(nil).ready)
    precondition(!measure(goal.insetBy(dx:0,dy:0.02)).ready)
    precondition(!measure(goal.offsetBy(dx:0.07,dy:0)).ready)
    let encoder = JSONEncoder()
    for (name,value) in [("aligning",before),("ready",done),("lost",measure(nil))] {
        let data = try! encoder.encode(value)
        if let dir = ProcessInfo.processInfo.environment["AIM_GUIDANCE_OUTPUT"] {
            try! data.write(to:URL(fileURLWithPath:dir).appendingPathComponent(name+".json"))
        }
    }
    print("Stationary camera, independent subject motion, match progress and readiness guards OK")
}

do {
    var scene = ReplayCamera()
    scene.simulatePair = true
    let original = scene.scout
    let plan = ReplayCamera.pairedPlan()!
    let shot = scene.select(plan.framing,from:original)!
    let tracker = AnchorTracker(plan:plan,shot:shot)
    var engine = MultiGuide(plan)
    var clock = 0.0
    func frame(_ boxes:[String:CGRect],_ pixels:[UInt8],ready:Bool = true,turn:Bool = false) -> Guidance {
        clock += 0.125
        return engine.update(shot:shot,boxes:boxes,light:pixels,pose:scene.pose,angles:nil,
                             turning:turn,time:clock,cameraReady:ready)
    }
    func settle(_ boxes:[String:CGRect],_ pixels:[UInt8]) -> Guidance {
        var result = frame(boxes,pixels)
        for _ in 0..<7 {result = frame(boxes,pixels)}
        return result
    }
    let start = tracker.update(light:original.luma,pose:scene.pose,faces:[],bodies:[scene.body])
    precondition(start.count == 2)
    let first = settle(start,original.luma)
    precondition(first.state == .aligning && first.matches.first?.anchorId == "p")
    precondition(first.matches.filter(\.aligned).count == 1)
    scene.movedSubject = true
    let live = scene.pixels
    let aligned = tracker.update(light:live,pose:scene.pose,faces:[],bodies:[scene.body])
    precondition(!frame(aligned,live).ready)
    precondition(settle(aligned,live).ready)
    precondition(!frame(aligned,live,ready:false).ready)
    precondition(!frame(aligned,live,turn:true).ready)
    var shifted = aligned
    shifted["m"] = aligned["m"]!.offsetBy(dx:0.08,dy:0)
    let secondary = settle(shifted,live)
    precondition(secondary.state == .aligning && secondary.matches.first?.anchorId == "m")
    let blank = Array(repeating:UInt8(90),count:live.count)
    let lost = tracker.update(light:blank,pose:scene.pose,faces:[],bodies:[scene.body])
    precondition(lost["m"] == nil && settle(lost,live).state == .lost)
    let restored = tracker.update(light:live,pose:scene.pose,faces:[],bodies:[scene.body])
    precondition(settle(restored,live).ready)
    precondition(!settle(restored,live.map{255-$0}).ready)
    let data = try! Data(contentsOf:URL(fileURLWithPath:"Docs/Photography/v2/examples/openai.json"))
    let ai = PhotoPlan.decode(data,face:nil,body:nil).first!
    var angles = MultiGuide(ai)
    var boxes = ["p":CGRect(x:0.25,y:0.26,width:0.16,height:0.6),
                 "m":CGRect(x:0.55,y:0.1,width:0.24,height:0.2)]
    func check(_ pitch:Double?) -> Guidance {
        let g = pitch.map {CameraAngles(x:0,y:-cos($0*Double.pi/180),z:sin($0*Double.pi/180))}
        var result:Guidance!
        for _ in 0..<8 {
            clock += 0.125
            result = angles.update(shot:shot,boxes:boxes,light:live,pose:scene.pose,angles:g,turning:false,time:clock,cameraReady:true)
        }
        return result
    }
    precondition(check(nil).state == .evaluating)
    precondition(check(-12).suggestion?.direction == "up")
    precondition(check(8).ready)
    boxes["m"] = CGRect(x:0.4,y:0.1,width:0.54,height:0.2)
    let broken = check(8)
    precondition(!broken.ready && broken.matches.allSatisfy(\.aligned))
    let bad = ReplayCamera.pairJSON.replacingOccurrences(of:"\"b\":\"m\"",with:"\"b\":\"missing\"")
    precondition(PhotoPlan.decode(Data(bad.utf8),face:nil,body:nil).isEmpty)
    let request = try! PhoneAI.request(key:"unused",mode:"compose",images:["AA=="],context:"pitch -12")
    let json = String(decoding:request.httpBody!,as:UTF8.self)
    precondition(json.contains("anchors") && json.contains("relations") && json.contains("pitch -12"))
    print("Multi-anchor: request, tracking, switch, lost/reacquired, scene, geometry, relation OK")
}

// Two synthetic detections must stay one-to-one. The second remains
// observable without becoming a readiness requirement when optional.
do {
    var json = try! JSONSerialization.jsonObject(with:Data(ReplayCamera.pairJSON.utf8)) as! [String:Any]
    var plan = (json["plans"] as! [[String:Any]])[0]
    var visual = plan["visual"] as! [String:Any]
    var anchors = visual["anchors"] as! [[String:Any]]
    anchors[1]["kind"] = "person"
    anchors[1]["required"] = false
    visual["anchors"] = anchors
    visual["relations"] = []
    plan["visual"] = visual
    json["plans"] = [plan]
    let data = try! JSONSerialization.data(withJSONObject:json)
    let scenario = PhotoPlan.decode(data,face:nil,body:nil).first!
    let shot = ShotPlan(scout:base,frame:.full,subject:nil,face:false,liveSpan:base.span)
    let tracker = AnchorTracker(plan:scenario,shot:shot)
    let first = CGRect(x:0.24,y:0.38,width:0.12,height:0.32)
    let second = CGRect(x:0.58,y:0.4,width:0.15,height:0.20)
    let both = tracker.update(light:base.luma,pose:base.pose,faces:[],bodies:[second,first])
    precondition(both["p"] == first && both["m"] == second)
    let only = tracker.update(light:base.luma,pose:base.pose,faces:[],bodies:[first])
    precondition(only.count == 1 && only["p"] == first)
    var engine = MultiGuide(scenario)
    var result:Guidance!
    for i in 0..<8 {
        result = engine.update(shot:shot,boxes:only,light:base.luma,pose:base.pose,angles:nil,
                               turning:false,time:Double(i)*0.125,cameraReady:true)
    }
    precondition(result.ready)
    let zoomed = ShotPlan(scout:base,frame:options[0],subject:nil,face:false,liveSpan:base.span/2)
    let projected = zoomed.projected(second,pose:base.pose)!
    precondition(abs(projected.width-second.width*2) < 0.001 && abs(projected.midX-0.81) < 0.001)
    print("Multi-anchor: detection identity, optional target, lens projection OK")
}

// A broad saliency map must never replace a pet after optical zoom.
do {
    let cat = CGRect(x:0.48,y:0.48,width:0.11,height:0.04)
    let pet = PetDetection(species:"cat",box:cat)
    let broad = CGRect(x:0.06,y:0.08,width:0.69,height:0.63)
    let selected = LocalScene.select(reference:base,faces:[],bodies:[],pets:[pet],salient:[broad],tap:nil)!
    precondition(selected.primary.kind == .animal && selected.primary.box == cat)
    let tapped = LocalScene.select(reference:base,faces:[CGRect(x:0.1,y:0.1,width:0.1,height:0.1)],
        bodies:[],pets:[pet],salient:[broad],tap:CGPoint(x:cat.midX,y:cat.midY))!
    precondition(tapped.primary.species == "cat")
    let main = Framing(title:"中心构图",rect:CGRect(x:0.25,y:0.25,width:0.5,height:0.5))
    let plan = selected.plan(main,score:0.6)!
    let shot = ShotPlan(scout:base,frame:main,subject:nil,face:false,liveSpan:base.mainSpan)
    let tracker = AnchorTracker(plan:plan,shot:shot)
    let zoomed = shot.projected(cat,pose:base.pose)!
    let dog = PetDetection(species:"dog",box:zoomed)
    let liveCat = PetDetection(species:"cat",box:zoomed)
    func current(_ pets:[PetDetection]) -> CGRect? {
        tracker.update(light:base.luma,pose:base.pose,faces:[],bodies:[],pets:pets)["main"]
    }
    precondition(current([dog,liveCat]) == zoomed && current([dog]) == nil)
    precondition(current([]) == nil && current([liveCat]) == zoomed)
    var engine = MultiGuide(plan)
    let result = engine.update(shot:shot,boxes:["main":zoomed],light:base.luma,
        pose:base.pose,angles:nil,turning:false,time:0,cameraReady:true)
    let match = result.matches.first{$0.anchorId=="main"}!
    precondition(match.aligned && abs(match.targetBox.width-0.22)<0.001)
    let missing = engine.update(shot:shot,boxes:[:],light:base.luma,
        pose:base.pose,angles:nil,turning:true,time:0.1,cameraReady:true)
    precondition(missing.state == .lost && missing.matches.first?.currentBox == nil &&
        missing.detail?.contains("寻找") == true && missing.suggestion == nil)
    let clipped = Framing(title:"截断",rect:CGRect(x:0.53,y:0.28,width:0.45,height:0.45))
    precondition(selected.plan(clipped,score:1) == nil)
    let generic = LocalScene.select(reference:base,faces:[],bodies:[],pets:[],salient:[broad],tap:nil)
    precondition(generic?.primary.box != broad)
    print("Local pet identity, tap, 0.5x to 1x, missing animal and crop bounds OK")
}

do {
    let body = CGRect(x:0.325,y:0.293,width:0.273,height:0.277)
    let pet = PetDetection(species:"cat",box:body)
    let joints = [CGPoint(x:0.488,y:0.545),CGPoint(x:0.481,y:0.693),CGPoint(x:0.453,y:0.810)]
    let full = pet.includingTail(joints).box
    precondition(full.minY == body.minY && full.maxY > 0.81 && full.height > 0.52)
    precondition(pet.includingTail(Array(joints.prefix(2))).box == body)
    precondition(pet.includingTail(joints.reversed()).box == body)
    precondition(pet.includingTail([joints[0],joints[1],CGPoint(x:0.99,y:0.99)]).box == body)
    print("Visible tail, incomplete joints, wrong pet and outlier rejection OK")
}

// The pre-shot box must survive the optical change and bind local and remote proposals.
do {
    let b = CGRect(x:0.44,y:0.4,width:0.24,height:0.19)
    let plant = LocalScene.Feature(kind:.object,box:b,label:"绿植")
    let selected = LocalScene.select(reference:base,faces:[CGRect(x:0.1,y:0.1,width:0.15,height:0.15)],
        bodies:[],pets:[],salient:[],tap:nil,locked:plant)!
    precondition(selected.primary.box == b)
    let plan = selected.plan(.full,score:0.4)!
    precondition(plan.visual.anchors[0].target.height == b.height)
    precondition(plan.locking(plant)?.visual.anchors.first?.sourceBox.rect == b)
    let other = LocalScene.Feature(kind:.object,box:CGRect(x:0.02,y:0.1,width:0.1,height:0.1),label:"电视")
    precondition(plan.locking(other) == nil)
    let seed = SubjectSeed(feature:plant,scout:base)
    let wide = Scout(ultra:true,span:base.span*2,mainSpan:base.span,aspect:base.aspect,pose:base.pose)
    let expected = seed.prediction(in:wide)!
    precondition(abs(expected.width-b.width/2)<0.00001 && abs(expected.midX-0.53)<0.00001)
    let measured = LocalScene.Feature(kind:.object,box:expected,label:"主体")
    precondition(seed.follow(in:wide,candidates:[other,measured])?.box == expected)
    precondition(seed.follow(in:wide,candidates:[other]) == nil)
    let grid = SceneGrid(pixels:(0..<6912).map{$0 < 2304 ? 200:30})
    let frames = Framing.candidates(subject:b,face:false,grid:grid)
    precondition(frames.allSatisfy{$0.rect.contains(b) && $0.title != "地平线"})
    print("Subject selection, lens transfer, lost target, crop protection and AI primary binding OK")
}

// Incidental ceiling texture must never take over guidance from the TV.
do {
    let tv = CGRect(x:0.39,y:0.29,width:0.44,height:0.21)
    let ceiling = CGRect(x:0.14,y:0.06,width:0.16,height:0.12)
    let scene = LocalScene(primary:.init(kind:.object,box:tv,label:"电视"),
                           background:[.init(kind:.region,box:ceiling,label:"景物")])
    let plan = scene.plan(.full,score:0.5)!
    precondition(plan.visual.anchors.count == 2 && plan.visual.anchors.filter(\.required).map(\.id) == ["main"])
    let shot = ShotPlan(scout:base,frame:.full,subject:tv,face:false,liveSpan:base.span)
    var guide = MultiGuide(plan)
    for tick in 0..<19 {
        var boxes = ["main":tick < 9 ? tv.offsetBy(dx:-0.1,dy:0) : tv]
        if tick % 2 == 0 {boxes["background"] = ceiling.offsetBy(dx:0.1,dy:0.25)}
        let result = guide.update(shot:shot,boxes:boxes,light:base.luma,pose:base.pose,
            angles:CameraAngles(x:0,y:-1,z:0),turning:false,time:Double(tick)/8,cameraReady:true)
        precondition(result.matches.first?.anchorId == "main")
        if tick == 8 {precondition(result.state == .aligning)}
        if tick == 18 {precondition(result.ready)}
    }
    print("Local TV remains primary despite moving or missing ceiling patch OK")
}

// The same face/body rectangle can be aligned while its eyes or shoulders are not.
do {
    let third:CGFloat = 1.0/3
    let face = CGRect(x:third-0.13,y:0.17,width:0.26,height:0.36)
    let close = PortraitReading(box:face,isFace:true,face:face,eyes:CGPoint(x:third,y:third))
    let half = PortraitReading(box:CGRect(x:0.15,y:0.16,width:0.41,height:0.84),isFace:false,
        face:CGRect(x:0.30,y:0.19,width:0.18,height:0.23),eyes:CGPoint(x:0.39,y:third),
        shoulders:CGPoint(x:third,y:0.46))
    let full = PortraitReading(box:CGRect(x:0.55,y:0.1,width:0.3,height:0.82),isFace:false,
        shoulders:CGPoint(x:2*third,y:0.24),feetY:0.89)
    let travel = PortraitReading(box:CGRect(x:0.25,y:0.4,width:0.16,height:0.42),isFace:false,
        shoulders:CGPoint(x:third,y:0.47),feetY:0.8)
    func evaluate(_ original:PortraitReading,_ live:PortraitReading) -> Guidance {
        let subject = LocalScene.Feature(kind:original.isFace ? .face:.person,box:original.box,label:"人物")
        let option = Framing(title:"三分法",rect:Framing.full.rect)
        let plan = LocalScene(primary:subject,background:[]).plan(option,score:0.5)!
        let shot = ShotPlan(scout:base,frame:option,subject:subject.box,face:original.isFace,liveSpan:base.span)
        var engine = MultiGuide(plan,portrait:original)
        var result:Guidance!
        for tick in 0..<9 {
            result = engine.update(shot:shot,boxes:["main":live.box],light:base.luma,pose:base.pose,
                angles:CameraAngles(x:0,y:-1,z:0),turning:false,time:Double(tick)/8,cameraReady:true,live:live)
        }
        return result
    }
    let cases:[(PortraitReading,PortraitReading.Style)] = [(close,.close),(half,.half),(full,.full),(travel,.travel)]
    for (p,style) in cases {
        precondition(p.style(1) == style && p.accepts(Framing.full.rect))
        let frames = Framing.candidates(subject:p.box,face:p.isFace,grid:SceneGrid(pixels:base.luma),
            person:p.isFace ? nil:p.box,portrait:p).filter{$0.title == "三分法"}
        precondition(!frames.isEmpty && frames.allSatisfy{p.accepts($0.rect)})
        precondition(evaluate(p,p).ready)
    }
    var blink = close
    blink.eyes = nil
    precondition(!evaluate(close,blink).ready && !blink.accepts(Framing.full.rect))
    var low = half
    low.eyes?.y += 0.09
    precondition(!evaluate(half,low).ready && !low.accepts(Framing.full.rect))
    var lean = full
    lean.shoulders?.x -= 0.08
    precondition(!evaluate(full,lean).ready && !lean.accepts(Framing.full.rect))
    var clipped = full
    clipped.feetY = 0.99
    precondition(!evaluate(full,clipped).ready && !clipped.accepts(Framing.full.rect))
    print("Portrait thirds: close, half, full and environment, eye loss, lean and feet OK")
}
