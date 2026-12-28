import Foundation
import Vision
import CoreImage

let tapModes = ["中心构图","三分法","黄金分割","留白构图","极简构图","引导线","层次构图","人小景大","对角呼应","主体取景","原景"]
// Fixed before scoring. Bounding boxes describe the target, not the suggested crop.
let outdoorCases = [
    TapCase("天际飞鸥","TapModes/gull.jpg","object",0.375,0.641,0.292,0.384,0.474,0.959,0.5),
    TapCase("雪坡孤杉","TapModes/tree.jpg","object",0.632,0.397,0.537,0.155,0.697,0.626,0.5),
    TapCase("田野孤树","TapModes/winter.jpg","object",0.461,0.443,0.397,0.354,0.541,0.522,0.5),
    TapCase("静水泊船","TapModes/sail.jpg","object",0.721,0.732,0.595,0.505,0.809,0.763,0.5),
    TapCase("日落下的帆船","TapModes/sunset.jpg","object",0.666,0.611,0.581,0.413,0.754,0.720,0.5),
    TapCase("栈桥尽头的灯塔","TapModes/pier.jpg","object",0.775,0.717,0.704,0.633,0.816,0.765,0.5),
    TapCase("蓝天热气球","TapModes/balloon.jpg","object",0.487,0.578,0.411,0.474,0.576,0.762,0.5),
    TapCase("火山口小人","TapModes/hiker.jpg","person",0.552,0.792,0.539,0.752,0.569,0.841,0.8),
    TapCase("沙丘徒步者","TapModes/dune.jpg","person",0.576,0.405,0.420,0.247,0.676,0.628,0.8),
    TapCase("雾中山脊小人","TapModes/ridge.jpg","person",0.765,0.561,0.751,0.536,0.781,0.580,0.8),
    TapCase("慢门海滩行人","TapModes/walker.jpg","person",0.207,0.343,0.111,0.164,0.306,0.635,0.8),
    TapCase("天空岛远处徒步者","Commons/0-10.jpg","person",0.169,0.530,0.154,0.452,0.185,0.634,0.8),
    TapCase("湖畔背影","Commons/0-0.jpg","person",0.545,0.701,0.354,0.331,0.714,0.978,0.8),
    TapCase("稻田栈道尽头草亭","Commons/7-1.jpg","object",0.762,0.575,0.721,0.504,0.802,0.653,0.5),
    TapCase("喜马拉雅远山主峰","Commons/7-8.jpg","object",0.613,0.470,0.530,0.380,0.751,0.726,0.5),
    TapCase("森林环境半身像","Special/outdoor.jpg","person",0.469,0.482,0.145,0.212,0.733,1.0,0.8),
    TapCase("古典黑白人像","Special/portrait.jpg","person",0.57,0.41,0.325,0.153,0.724,0.786,0.8),
    TapCase("海滩志愿者中点中间一人","Discovery/beach.jpg","person",0.430,0.273,0.302,0.119,0.538,0.655,0.8)
]

struct ModeReference {
    let title:String, frame:CGRect, note:String
    init(_ title:String,_ x:CGFloat,_ y:CGFloat,_ side:CGFloat,_ note:String) {
        self.title = title;self.frame = CGRect(x:x,y:y,width:side,height:side);self.note = note
        precondition(tapModes.contains(title) && Framing.full.rect.contains(frame))
    }
}
// Photographer-specified reference windows, independent of detector results.
// These do NOT create a subject, replace an invalid detected box, or enter the ranking.
let referenceWindows:[String:[ModeReference]] = [
    "湖边行人":[.init("三分法",0.005,0.172,0.73,"肩部中轴靠左三分线，保住头脚及右侧湖面。"),
                .init("层次构图",0.07,0.07,0.86,"坡地和树枝在近处，人物在中间，保留远湖与山脊。")],
    "蓝天热气球":[.init("极简构图",0.05,0.08,0.86,"单一气球及吊篮，四周均为蓝天。"),
                .init("留白构图",0,0.14,0.86,"保留气球侧面的大片天空。"),
                .init("中心构图",0.17,0.30,0.64,"保留完整气球，中心接近画心。"),
                .init("黄金分割",0.249,0.222,0.64,"将气球中心放在约 (0.382,0.618)。")],
    "雪坡孤杉":[.init("留白构图",0.02,0.01,0.86,"孤树外侧保留天空与雪坡。")],
    "田野孤树":[.init("层次构图",0.10,0.09,0.86,"近处栅栏、中间孤树和远方田野保留在同一幅画面。")],
    "栈桥尽头的灯塔":[.init("引导线",0.11,0.1,0.86,"栈桥从左侧通往右侧塔基；核对端点与方向。"),
                     .init("极简构图",0.11,0.11,0.86,"单塔剪影、水面与远天。")],
    "稻田栈道尽头草亭":[.init("引导线",0.10,0.10,0.86,"保留前方木栈道、折返点和尽头的草亭。")],
    "天空岛远处徒步者":[.init("人小景大",0,0.05,0.86,"左侧徒步者只占局部，保留右侧岩柱与山谷。"),
                     .init("对角呼应",0,0.04,0.86,"行人在左下方，岩柱位于右上方。")],
    "火山口小人":[.init("人小景大",0.1,0.12,0.86,"下方人物与上方火山口、远山同框。")],
    "沙丘徒步者":[.init("引导线",0.10,0.07,0.86,"从近处足迹向人物收束。")],
    "停车场红车":[.init("对角呼应",0.02,0.11,0.86,"下方红车与上方偏右的楼体形成呼应。")],
    "手持相机":[.init("主体取景",0.08,0.12,0.80,"围绕相机保留持握姿势。")],
    "窗台中间花盆":[.init("中心构图",0.06,0.005,0.86,"主体在窗台中央，尽量减少两侧邻盆。")],
    "金毛犬":[.init("原景",0,0,1,"原片保住头、尾和脚。")]
]

struct ModeSelection {
    let title:String,source:String,rank:Int,note:String
    let choice:LocalScene.Choice?
}
func modeSelections(_ c:TapCase,scene:LocalScene,shown:[LocalScene.Choice],eligible:[LocalScene.Choice],
                    proposals:[Framing],photo:CGImage,scout:Scout,lens:Scout.LensRange) -> [ModeSelection] {
    var rows = shown.enumerated().map {i,v in ModeSelection(title:v.framing.title,source:"推荐",rank:i+1,note:"界面可选",choice:v)}
    for name in tapModes {
        if !rows.contains(where:{$0.title == name}),let v = eligible.first(where:{$0.framing.title == name}) {
            rows.append(.init(title:name,source:"强选候选",rank:0,note:"已通过产品筛选，未进入推荐卡；选择该模式排序最高的有效方案。",choice:v))
        }
        guard let ref = referenceWindows[c.name]?.first(where:{$0.title == name}) else {continue}
        let selected = rows.filter{$0.title == name}
        let staticOnly = !selected.isEmpty && ref.frame.width < 0.999 && selected.allSatisfy{$0.choice?.framing.rect.width == 1}
        guard selected.isEmpty || staticOnly else {continue}
        if staticOnly,let v = eligible.first(where:{$0.framing.title == name && $0.framing.rect.width<0.999}) {
            rows.append(.init(title:name,source:"强选候选",rank:0,note:"已有选择只验证静止原景；补测该模式得分最高的可移动候选。",choice:v));continue
        }
        let f = Framing(title:name,rect:ref.frame), b = scene.primary.box
        let w = f.rect.width, margin = max(0.04*w,(scene.primary.kind == .animal ? 0.12:0.07)*max(b.width,b.height))
        var choice:LocalScene.Choice?
        if f.matchesFieldOfView(scout.achievableSide(f,main:lens,wide:lens)),
           f.rect == Framing.full.rect || f.rect.contains(b.insetBy(dx:-margin,dy:-margin).intersection(Framing.full.rect)),
           let cg = photo.cropping(to:f.rect.applying(CGAffineTransform(scaleX:CGFloat(photo.width),y:CGFloat(photo.height))).integral) {
            let req = VNCalculateImageAestheticsScoresRequest()
            try? VNImageRequestHandler(cgImage:cg).perform([req])
            if let score = req.results?.first?.overallScore,score.isFinite,let plan = scene.plan(f,score:score) {
                choice = .init(framing:f,score:score,image:cg,plan:plan)
            }
        }
        let reason = staticOnly ? "已有选择只验证静止原景，另测指定移动方案。" :
            (proposals.contains(where:{$0.title == name}) ? "原始规则有框，但未留下有效候选。" : "该点击未生成此模式。")
        rows.append(.init(title:name,source:"指定参考框",rank:0,note:reason+ref.note,choice:choice))
    }
    return rows
}

func runModes() throws {
    let dir = CommandLine.arguments.count>2 ? URL(fileURLWithPath:CommandLine.arguments[2]):
        FileManager.default.temporaryDirectory.appendingPathComponent("AimModes-"+UUID().uuidString)
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    var observations = [[String:Any]]()
    let dataset = cases+validationCases+deskCases+outdoorCases
    for (i,c) in dataset.enumerated() {
        var row = try autoreleasepool {try trial(c,i,dir,allModes:true)}
        row["minimumIoU"] = c.minimum;row["expectedKind"] = c.kind
        row["specified"] = referenceWindows[c.name]?.map(\.title) ?? []
        observations.append(row)
        let runs = row["trials"] as? [[String:Any]] ?? []
        print(i+1,c.name,row["status"] ?? "",runs.filter{$0["pass"] as? Bool == true}.count,"/",runs.count)
        fflush(stdout)
    }
    let all = observations.flatMap{$0["trials"] as? [[String:Any]] ?? []}
    let coverage = tapModes.map { n -> [String:Any] in
        let rows = all.filter{$0["title"] as? String == n}
        return ["mode":n,"trials":rows.count,"passed":rows.filter{$0["pass"] as? Bool == true}.count]
    }
    let report:[String:Any] = ["cases":observations,"coverage":coverage]
    try JSONSerialization.data(withJSONObject:report,options:[.sortedKeys,.prettyPrinted]).write(to:dir.appendingPathComponent("modes.json"),options:.atomic)
    for r in coverage {print(r["mode"]!,r["passed"]!,"/",r["trials"]!)}
    print("原始结果:",dir.path)
    if observations.contains(where:{ $0["recognized"] as? Bool != true || ($0["trials"] as? [[String:Any]] ?? []).isEmpty }) ||
        all.contains(where:{$0["pass"] as? Bool != true}) || coverage.contains(where:{$0["trials"] as? Int == 0}) {exit(1)}
}
