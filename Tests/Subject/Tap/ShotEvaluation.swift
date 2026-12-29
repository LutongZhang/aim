import CoreImage
import Foundation
import ImageIO
import simd
import Vision

// Local cards render the stationary scene under rotation. AI/legacy controls
// retain their planar translation fixture. Both re-detect from actual pixels.
// The mover gets one suggestion at a time. Ground truth is used only by the judge.
private func xy(_ b:CGRect) -> [CGFloat] {[b.minX,b.minY,b.maxX,b.maxY]}
private func area(_ r:CGRect) -> CGFloat {r.isNull ? 0:r.width*r.height}
private func iou(_ a:CGRect,_ b:CGRect) -> CGFloat {
    let overlap = area(a.intersection(b))
    return overlap/(area(a)+area(b)-overlap)
}
private func crop(_ source:CGImage,_ window:CGRect) -> CGImage? {
    source.cropping(to:window.applying(CGAffineTransform(scaleX:CGFloat(source.width),y:CGFloat(source.height))).integral)
}
func jpeg(_ image:CGImage,_ url:URL) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL,"public.jpeg" as CFString,1,nil) else {throw CocoaError(.fileWriteUnknown)}
    CGImageDestinationAddImage(dest,image,[kCGImageDestinationLossyCompressionQuality:0.90] as CFDictionary)
    guard CGImageDestinationFinalize(dest) else {throw CocoaError(.fileWriteUnknown)}
}
func trial(_ c:TapCase,_ index:Int,_ dir:URL,allModes:Bool = false,ai:AIPhase? = nil) throws -> [String:Any] {
    let photo = try load(c.file), source = try TapFrame(photo)
    let prefix = String(format:"%02d",index+1)
    try jpeg(photo,dir.appendingPathComponent(prefix+"-source.jpg"))
    var row:[String:Any] = ["name":c.name,"file":c.file,"prefix":prefix,"expected":xy(c.expected),
        "tap":[c.point.x,c.point.y],"iou":0,"recognized":false,"complete":false,"matched":false,"status":"未识别"]
    guard let hit = source.pick(c.point) else {return row}
    let initialIoU = iou(hit.box,c.expected)
    row["iou"] = initialIoU; row["box"] = xy(hit.box);row["detectedKind"] = hit.species ?? hit.kind.rawValue
    row["recognized"] = (hit.species ?? hit.kind.rawValue) == c.kind && hit.box.contains(c.point) && initialIoU >= c.minimum
    let scale = 480/source.image.extent.height
    let small = source.image.transformed(by:CGAffineTransform(scaleX:scale,y:scale))
    guard let snapshot = ci.createCGImage(small,from:small.extent) else {throw CocoaError(.fileReadCorruptFile)}
    let rankFrame = try TapFrame(snapshot,bodyThreshold:0.55)
    row["personBoxes"] = source.bodies.map(xy)
    row["stablePersonBoxes"] = rankFrame.bodies.map(xy)
    let seed = SubjectSeed(feature:hit,scout:source.scout,userSelected:true)
    let locked = SubjectSeed.detect(source.image,frame:source.scout,faces:source.faces,bodies:rankFrame.bodies,
        pets:source.pets,tap:nil,prior:seed)
    let salient = VNGenerateObjectnessBasedSaliencyImageRequest()
    try rankFrame.handler.perform([salient])
    let marks = (salient.results?.first?.salientObjects ?? []).map{let b = $0.boundingBox; return CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)}
    row["status"] = "稳定帧未找回主体"
    guard let locked,let scene = LocalScene.select(reference:source.scout,faces:source.faces,bodies:rankFrame.bodies,
        pets:source.pets,salient:marks,tap:nil,locked:locked) else {return row}
    let isPortrait = [.face,.person].contains(locked.kind)
    let portrait = isPortrait ? PortraitReading.measure(source.handler,box:locked.box,isFace:locked.kind == .face):nil
    let body = rankFrame.bodies.reduce(CGRect.null){$0.union($1)}
    let lens = Scout.LensRange(span:source.scout.mainSpan,maximum:2)
    let intent=CompositionFrame(scout:source.scout,main:lens,wide:lens,locked:locked,faces:source.faces,bodies:rankFrame.bodies,pets:source.pets,marks:marks)
    row["locked"] = xy(locked.box)
    row["lockedIoU"] = iou(locked.box,c.expected)
    if ai == .prepare {
        try AIStudy.prepare(dir:dir,prefix:prefix,frame:intent,portrait:portrait)
        row["status"] = "请求已准备"
        return row
    }
    var proposals = [Framing](), eligible = [LocalScene.Choice]()
    let inspect:(([Framing],[LocalScene.Choice])->Void)? = allModes ? { proposals = $0; eligible = $1 }:nil
    let options:[LocalScene.Choice] = ai != nil ? [] : scene.ranked(snapshot:snapshot,ci:ci,grid:SceneGrid(snapshot:snapshot),body:body.isNull ? nil:body,
        marks:marks,portrait:portrait,scout:source.levelScout,tapped:true,
        inspectCandidates:inspect,
        canFrame:{!source.scout.cropLenses($0,main:lens,wide:nil).isEmpty}).best
    row["candidates"] = options.map{["title":$0.framing.title,"goal":xy($0.framing.rect),"aesthetic":$0.score] as [String:Any]}
    row["status"] = "无可执行的候选"
    let start = row
    func execute(_ best:LocalScene.Choice, _ prefix:String, sideOverride:CGFloat? = nil) throws -> [String:Any] {
        var row = start
        let goal = best.framing.rect
        let view=best.plan.localView
        let retained:CGFloat
        if let view,let bounds=view.project(c.expected) {retained=area(bounds.intersection(Framing.full.rect))/area(bounds)}
        else {retained=area(goal.intersection(c.expected))/area(c.expected)}
        row["complete"] = retained >= 0.98 && (locked.species ?? locked.kind.rawValue) == c.kind && iou(locked.box,c.expected)>=c.minimum
        row["retained"] = retained; row["title"] = best.framing.title; row["goal"] = xy(goal)
        row["vision"] = best.score; row["count"] = options.count
        let recommended:CGImage?
        if let view {recommended=view.render(source.image,using:ci)}
        else {recommended=crop(photo,goal)}
        guard let recommended else {return row}
        try jpeg(recommended,dir.appendingPathComponent(prefix+"-pick.jpg"))
        guard let side = sideOverride ?? source.scout.cropLenses(best.framing,main:lens,wide:nil).first.map({$0.liveSpan/source.scout.span})
        else {row["status"]="测试镜头不能复现视野";return row}
        let primaryID = best.plan.visual.anchors[0].id
        var guideScout=view == nil ? source.scout:source.levelScout
        guideScout.snapshot=snapshot
        let shot = ShotPlan(scout:guideScout,frame:best.framing,subject:locked.box,face:locked.kind == .face,
                            liveSpan:source.scout.span*side,view:view)
        var guide = MultiGuide(best.plan,portrait:portrait)
        let tracker = AnchorTracker(plan:best.plan,shot:shot)
        var window = CGRect(x:shot.aim.x-side/2,y:shot.aim.y-side/2,width:side,height:side), actions = [String]()
        // A framing on the border can round to e.g. -5e-17 when reconstructed.
        if abs(window.minY)<1e-9 {window.origin.y = 0}
        if abs(window.minX)<1e-9 {window.origin.x = 0}
        // Full view has no room to pan in a single still. Record as a static check.
        let moving = goal.width < 0.999
        if moving {
            let shift = goal.width*0.08
            window.origin.x += 1-goal.maxX >= goal.minX ? shift : -shift
            window.origin.x = max(0,min(1-goal.width,window.minX))
        }
        var livePose=view?.pose
        if let view,moving {
            // Try both directions so a feasible border crop starts inside the source.
            // If neither orientation has source pixels, this still cannot test a moving approach.
            livePose=nil
            for sign:Double in [1,-1] {
                let yaw=atan(2*Double(shot.longAxis*shot.aspect)*0.08)*sign
                let p=view.pose*simd_quatd(angle:yaw,axis:SIMD3(0,1,0))
                if view.render(source.image,using:ci,at:p) != nil {livePose=p;break}
            }
            if livePose==nil {row["status"]="该取景边界没有可模拟的转向余量";return row}
        }
        row["moving"] = moving
        var trace = [[String:Any]]()
        for step in 0...10 {
            let image:CGImage?
            if let view {image=view.render(source.image,using:ci,at:livePose)}
            else {image=crop(photo,window)}
            guard let current=image else {row["status"]="超出原片可模拟范围";break}
            let frame = try TapFrame(current)
            let boxes = tracker.update(light:frame.scout.luma,pose:livePose,faces:frame.faces,bodies:frame.bodies,pets:frame.pets,image:frame.image)
            let live = isPortrait ? boxes[primaryID].map{PortraitReading.measure(frame.handler,box:$0,isFace:locked.kind == .face)}:nil
            var result:Guidance!
            for tick in 0..<9 {
                result = guide.update(shot:shot,boxes:boxes,light:frame.scout.luma,pose:livePose,angles:CameraAngles(x:0,y:-1,z:0),
                    turning:tick==0,time:Double(step*9+tick)/8,cameraReady:true,live:live)
            }
            let angular=view?.error(at:livePose)
            let err = angular.map{max(abs($0.x),abs($0.y))} ?? max(abs(window.midX-goal.midX),abs(window.midY-goal.midY))/goal.width
            if let lp=livePose,let center=view?.sourceCenter(at:lp) {
                window=GuideFrames.centered(center,CGSize(width:side,height:side))
            }
            trace.append(["state":result.state.rawValue,"box":boxes[primaryID].map(xy) ?? [],
                          "goal":result.matches.first.map{xy($0.targetBox.rect)} ?? [],"window":xy(window)])
            if ai != nil {
                trace[trace.count-1]["activeID"] = result.matches.first?.anchorId
                trace[trace.count-1]["missingRequired"] = best.plan.visual.anchors.filter{$0.required && boxes[$0.id] == nil}.map(\.label)
            }
            row["trace"] = trace
            row["error"] = err; row["end"] = xy(window); row["steps"] = actions
            row["status"] = result.detail ?? result.state.rawValue
            if result.ready {
                let measured = view?.project(c.expected,at:livePose) ?? CGRect(x:(c.expected.minX-window.minX)/side,y:(c.expected.minY-window.minY)/side,
                                      width:c.expected.width/side,height:c.expected.height/side)
                let kept = area(measured.intersection(Framing.full.rect))/area(measured)
                let liveIoU = boxes[primaryID].map{iou($0,measured)} ?? 0
                row["liveIoU"] = liveIoU
                row["matched"] = err <= 0.05 && abs(side/goal.width-1)<=0.04 && kept >= 0.98 && liveIoU>=0.50 && (!moving || !actions.isEmpty)
                row["status"] = (row["matched"] as? Bool == true) ? "就绪且匹配":"就绪但不匹配"
                try jpeg(current,dir.appendingPathComponent(prefix+"-end.jpg"))
                break
            }
            guard step<10,let hint = result.suggestion else {break}
            if let pose=livePose {
                let dx=atan(2*shot.longAxis*shot.aspect*0.035),dy=atan(2*shot.longAxis*0.035)
                switch (hint.action,hint.direction) {
                case ("pan","right"):livePose=pose*simd_quatd(angle:-dx,axis:SIMD3(0,1,0))
                case ("pan","left"):livePose=pose*simd_quatd(angle:dx,axis:SIMD3(0,1,0))
                case ("tilt","up"):livePose=pose*simd_quatd(angle:dy,axis:SIMD3(1,0,0))
                case ("tilt","down"):livePose=pose*simd_quatd(angle:-dy,axis:SIMD3(1,0,0))
                case ("roll",_):livePose=pose*simd_quatd(angle:(angular?.rollDegrees ?? 0)*Double.pi/180,axis:SIMD3(0,0,1))
                default:row["status"]=hint.text;return row
                }
                actions.append(hint.direction);continue
            }
            let delta = window.width*0.035
            switch (hint.action,hint.direction) {
            case ("pan","left"):window.origin.x -= delta
            case ("pan","right"):window.origin.x += delta
            case ("tilt","up"):window.origin.y -= delta
            case ("tilt","down"):window.origin.y += delta
            default: row["status"] = hint.text; return row
            }
            actions.append(hint.direction)
            // Roundoff at an image border is not an impossible camera command.
            if window.minX < 0 && window.minX > -1e-9 {window.origin.x = 0}
            if window.minY < 0 && window.minY > -1e-9 {window.origin.y = 0}
            if window.maxX > 1 && window.maxX < 1+1e-9 {window.origin.x = 1-window.width}
            if window.maxY > 1 && window.maxY < 1+1e-9 {window.origin.y = 1-window.height}
            guard Framing.full.rect.contains(window) else {row["status"] = "超出原片可模拟范围";row["steps"] = actions;break}
        }
        return row
    }
    if ai == .evaluate {
        return try AIStudy.evaluate(dir:dir,prefix:prefix,row:row,photo:photo,locked:locked,portrait:portrait,frame:intent,replay:execute)
    }
    if allModes {
        row["generated"] = Array(Set(proposals.map(\.title))).sorted()
        row["eligible"] = Array(Set(eligible.map{$0.framing.title})).sorted()
        let selections = modeSelections(c,scene:scene,shown:options,eligible:eligible,proposals:proposals,
                                        photo:photo,scout:source.scout,lens:lens)
        var runs = [[String:Any]]()
        for (i,s) in selections.enumerated() {
            let key = prefix+"-"+String(i+1)
            var r:[String:Any] = ["title":s.title,"source":s.source,"note":s.note,"prefix":key,"rank":s.rank]
            if let choice = s.choice {
                let measured = try autoreleasepool {try execute(choice,key)}
                for k in ["goal","vision","complete","matched","moving","error","end","liveIoU","retained","steps","status","trace"] {r[k] = measured[k]}
                r["pass"] = start["recognized"] as? Bool == true && measured["complete"] as? Bool == true && measured["matched"] as? Bool == true
            } else {r["status"] = "指定参考框不满足主体或镜头约束";r["pass"] = false}
            runs.append(r)
        }
        row["trials"] = runs
        row["status"] = runs.isEmpty ? "无可执行候选":"已测"
        return row
    }
    guard let best = options.first else {return row}
    return try execute(best,prefix)
}

func runShots() throws {
    let out = CommandLine.arguments.count > 2 ? URL(fileURLWithPath:CommandLine.arguments[2]):
        FileManager.default.temporaryDirectory.appendingPathComponent("AimTapShots-"+UUID().uuidString)
    try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
    var rows = [[String:Any]]()
    for (index,c) in (cases+validationCases+deskCases).enumerated() {
        let r = try autoreleasepool {try trial(c,index,out)}
        rows.append(r)
        print(c.name,"IoU",String(format:"%.3f",r["iou"] as? CGFloat ?? 0),r["title"] ?? "—",
              "完整",r["complete"] ?? false,r["status"] ?? "",r["steps"] ?? [])
    }
    try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys])
        .write(to:out.appendingPathComponent("metrics.json"),options:.atomic)
    let plain = CIImage(color:CIColor(red:0.65,green:0.65,blue:0.65)).cropped(to:CGRect(x:0,y:0,width:400,height:500))
    guard let flat = ci.createCGImage(plain,from:plain.extent) else {throw CocoaError(.fileReadCorruptFile)}
    let blankRejected = try TapFrame(flat).pick(CGPoint(x:0.5,y:0.5)) == nil
    let skyRejected = try TapFrame(load("Commons/0-1.jpg")).pick(CGPoint(x:0.12,y:0.06)) == nil
    print("反例 · 纯色和空白天空不造框:",blankRejected,skyRejected)
    print("点选/构图完整/引导一致:",["recognized","complete","matched"].map { key in rows.filter{$0[key] as? Bool == true}.count },"/",rows.count)
    print("取景回放证据:",out.path)
    if !blankRejected || !skyRejected || !rows.allSatisfy({$0["recognized"] as? Bool == true && $0["complete"] as? Bool == true && $0["matched"] as? Bool == true}) {exit(1)}
}
