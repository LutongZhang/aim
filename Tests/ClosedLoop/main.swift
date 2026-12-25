import Foundation
import Vision
import ImageIO

let directory = URL(fileURLWithPath:CommandLine.arguments[1])
let url = URL(fileURLWithPath:"TestAssets/Commons/0-1.jpg")
let raw = CGImageSourceCreateWithURL(url as CFURL,nil)!
let photo = CGImageSourceCreateThumbnailAtIndex(raw,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:1000] as CFDictionary)!
let extent = CGRect(x:0,y:0,width:photo.width,height:photo.height)
struct Sample {
    let grid:SceneGrid
    let people:[CGRect]
    let portrait:PortraitReading?
    init(_ image:CGImage) throws {
        var bytes = [UInt8](repeating:0,count:72*96)
        bytes.withUnsafeMutableBytes {
            let c = CGContext(data:$0.baseAddress,width:72,height:96,bitsPerComponent:8,bytesPerRow:72,
                              space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!
            c.draw(image,in:CGRect(x:0,y:0,width:72,height:96))
        }
        grid = SceneGrid(pixels:bytes)
        let handler = VNImageRequestHandler(cgImage:image)
        let human = VNDetectHumanRectanglesRequest()
        human.upperBodyOnly = false
        try handler.perform([human])
        people = (human.results ?? []).filter{$0.confidence >= 0.55}.map {
            let b = $0.boundingBox
            return CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)
        }
        portrait = people.first.map{PortraitReading.measure(handler,box:$0,isFace:false)}
    }
    var luma:[UInt8] {(0..<96).reversed().flatMap{grid.pixels[($0*72)..<(($0+1)*72)]}}
}
let source = try Sample(photo)
let ref = Scout(ultra:true,span:1.5,mainSpan:0.75,aspect:0.75,pose:nil,luma:source.luma)
guard let person = source.portrait,source.people.count == 1 else {fatalError("Hiker detection failed")}
let subject = person.box
let scene = LocalScene.select(reference:ref,faces:[],bodies:source.people,pets:[],salient:[],tap:nil)!
let candidates = Framing.candidates(subject:subject,face:false,grid:source.grid,person:subject,mainSide:0.5,portrait:person)

// Manual landmarks on the 1200 x 1600 fixture, not taken from the detector.
// Shoulder axis x=300, hair y=522, bottom of boot y=1370. The camera
// controller below may only use Guidance.suggestion, never these measurements.
struct Measurement:Codable {
    let axisError,headroom,footroom,verticalError:CGFloat
    init(_ rect:CGRect,goal:CGRect) {
        axisError = abs((extent.width*300/1200-rect.minX)/rect.width-1.0/3)
        headroom = (extent.height*522/1600-rect.minY)/rect.height
        footroom = (rect.maxY-extent.height*1370/1600)/rect.height
        verticalError = abs(rect.minY-goal.minY*extent.height)/rect.height
    }
    var valid:Bool {axisError <= 0.05 && verticalError <= 0.05 && min(headroom,footroom) >= 0.025}
}
struct Step:Codable {
    let rect:CGRect
    let state,direction:String
    let measured:Measurement
}
struct Scenario:Codable {
    let id,name:String
    let dx,dy,side:CGFloat
    let expected:[String]
    let reverse:Bool
}
struct Trial:Codable {
    let scenario:Scenario
    var steps:[Step] = []
    var outcome = "timeout"
    var passed = false
    var cues:[String] {steps.compactMap{$0.direction.isEmpty ? nil:$0.direction}}
}
func simulate(_ scenario:Scenario) throws -> Trial {
    var trial = Trial(scenario:scenario)
    let (dx,dy,side,reverse) = (scenario.dx,scenario.dy,scenario.side,scenario.reverse)
    guard let framing = candidates.first(where:{$0.title=="三分法" && abs($0.rect.width-side)<0.001}),
          let plan = scene.plan(framing,score:0) else {trial.outcome="no plan";return trial}
    let shot = ShotPlan(scout:ref,frame:framing,subject:subject,face:false,liveSpan:ref.span*framing.rect.width)
    var window = framing.rect.offsetBy(dx:dx,dy:dy)
    let tracker = AnchorTracker(plan:plan,shot:shot)
    var guide = MultiGuide(plan,portrait:person)
    for step in 0...10 {
        let rect = window.applying(CGAffineTransform(scaleX:extent.width,y:extent.height)).integral
        guard extent.contains(rect),let frame = photo.cropping(to:rect) else {trial.outcome="out of bounds";break}
        let sample = try Sample(frame)
        let boxes = tracker.update(light:sample.luma,pose:nil,faces:[],bodies:sample.people)
        var result:Guidance!
        // One turn followed by eight stationary frames. Stability is determined by MultiGuide.
        for tick in 0..<9 {
            result = guide.update(shot:shot,boxes:boxes,light:sample.luma,pose:nil,angles:CameraAngles(x:0,y:-1,z:0),
                turning:tick==0,time:Double(step*9+tick)/8,cameraReady:true,live:sample.portrait)
            if result.ready && tick < 5 {trial.outcome="premature ready";return trial}
        }
        let measured = Measurement(rect,goal:framing.rect)
        trial.steps.append(Step(rect:rect,state:result.state.rawValue,
            direction:result.suggestion?.direction ?? "",measured:measured))
        if result.ready {
            trial.outcome = step > 0 && measured.valid ? "aligned":"false ready"
            break
        }
        if step >= 2 && measured.axisError > trial.steps[0].measured.axisError+0.06 {
            trial.outcome = "diverging"
            break
        }
        guard let hint = result.suggestion else {trial.outcome="stalled";break}
        if step == 10 {break}
        let delta = window.width*(reverse ? -0.035:0.035)
        switch (hint.action,hint.direction) {
        case ("pan","left"):window.origin.x -= delta
        case ("pan","right"):window.origin.x += delta
        case ("tilt","up"):window.origin.y -= delta
        case ("tilt","down"):window.origin.y += delta
        default:trial.outcome="unsupported command";return trial
        }
    }
    return trial
}
let file = URL(fileURLWithPath:"Tests/ClosedLoop/cases.json")
let scenarios = try JSONDecoder().decode([Scenario].self,from:Data(contentsOf:file))
precondition(!scenarios.isEmpty && Set(scenarios.map(\.id)).count == scenarios.count)
let trials = try scenarios.map { scenario -> Trial in
    var trial = try simulate(scenario)
    let expectedOutcome = scenario.reverse ? "diverging":"aligned"
    trial.passed = trial.outcome == expectedOutcome && !scenario.expected.isEmpty &&
        Set(trial.cues) == Set(scenario.expected)
    return trial
}
let report = directory.appendingPathComponent("closed-loop.json")
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
try encoder.encode(trials).write(to:report,options:.atomic)
for t in trials {
    print(t.passed ? "PASS":"FAIL",t.scenario.id,t.scenario.name,t.cues.joined(separator:" → "),t.outcome)
}
print("Closed-loop report:",report.path)
if !trials.allSatisfy(\.passed) {exit(1)}
