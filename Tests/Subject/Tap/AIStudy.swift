import Foundation
import CoreGraphics
import ImageIO

enum AIPhase:String {case prepare = "--tap-ai-prepare", evaluate = "--tap-ai-evaluate"}

// Offline preparation and replay are separate from the opt-in, paid transport.
// Only the full JPEG, the measured lock and camera context are sent to OpenAI.
enum AIStudy {
    static func prepare(dir:URL,prefix:String,frame:CompositionFrame,portrait:PortraitReading?) throws {
        let context=frame.context(angles:.init(x:0,y:-1,z:0),portrait:portrait)
        let jpeg=try Data(contentsOf:dir.appendingPathComponent(prefix+"-source.jpg"))
        let req = try PhoneAI.request(key:"unused-offline",mode:"compose",images:[jpeg.base64EncodedString()],context:context)
        guard let body = req.httpBody else {throw CocoaError(.fileWriteUnknown)}
        try body.write(to:dir.appendingPathComponent(prefix+"-request.json"),options:.atomic)
    }

    static func evaluate(dir:URL,prefix:String,row original:[String:Any],photo:CGImage,locked:LocalScene.Feature,
                         portrait:PortraitReading?,frame:CompositionFrame,
                         replay:(LocalScene.Choice,String,CGFloat?) throws -> [String:Any]) throws -> [String:Any] {
        var row = original
        row.removeValue(forKey:"candidates")
        let metaURL = dir.appendingPathComponent(prefix+"-transport.json")
        guard FileManager.default.fileExists(atPath:metaURL.path) else {row["status"]="未请求";return row}
        let meta = try JSONSerialization.jsonObject(with:Data(contentsOf:metaURL)) as? [String:Any] ?? [:]
        let http = meta["http"] as? Int ?? 0
        row["transport"] = meta
        guard http != 0 else {row["status"]="网络请求未完成";return row}
        let wire = try Data(contentsOf:dir.appendingPathComponent(prefix+"-response.json"))
        let (data,error) = PhoneAI.decode(wire,status:http)
        guard let data,let obj = try JSONSerialization.jsonObject(with:data) as? [String:Any],
              let raw = obj["plans"] as? [[String:Any]] else {row["status"]=error ?? "无 plans";return row}
        // The frozen v2 archive predates subject IDs. Annotate ONLY its intent;
        // geometry, source boxes, ordering and the original model text stay untouched.
        var envelope=obj
        if obj["subjects"]==nil,let a=raw.compactMap({($0["visual"] as? [String:Any])?["anchors"] as? [[String:Any]]}).first?.first {
            envelope["subjects"]=[["id":"selected","kind":locked.kind.rawValue,"label":a["label"] ?? locked.label,
                                   "sourceBox":["x":locked.box.minX,"y":locked.box.minY,"width":locked.box.width,"height":locked.box.height]]]
            envelope["plans"]=raw.map{item -> [String:Any] in
                var p=item, visual=p["visual"] as? [String:Any] ?? [:], anchors=visual["anchors"] as? [[String:Any]] ?? []
                for i in anchors.indices {anchors[i]["subjectId"]=i==0 ? "selected" as Any:NSNull()}
                visual["anchors"]=anchors;p["visual"]=visual;p["subjectIds"]=["selected"];return p
            }
        }
        var rejection=[String:String]()
        let cards=frame.cards(try JSONSerialization.data(withJSONObject:envelope),image:photo,portrait:portrait){rejection[$0]=$1}
        let gt = row["expected"] as! [CGFloat]
        let truth = CGRect(x:gt[0],y:gt[1],width:gt[2]-gt[0],height:gt[3]-gt[1])
        func coords(_ b:CGRect)->[CGFloat] {[b.minX,b.minY,b.maxX,b.maxY]}
        func area(_ b:CGRect)->CGFloat {b.isNull ? 0:b.width*b.height}
        var observations = [[String:Any]](),seen = Set<String>(),shown = 0
        for (i,item) in raw.prefix(3).enumerated() {
            let id = item["id"] as? String ?? ""
            var r:[String:Any] = ["rank":i+1,"title":item["title"] as? String ?? "","shown":false,"id":id]
            defer {observations.append(r)}
            guard let p = try? JSONDecoder().decode(PhotoPlan.self,from:JSONSerialization.data(withJSONObject:item)),
                  let a = p.visual.anchors.first else {r["status"]="协议解析失败";continue}
            let f = p.framing, b = a.sourceBox.rect, o = area(b.intersection(truth))
            r["preview"] = p.preview.type;r["window"] = coords(f.rect);r["reason"] = p.reason;r["composition"] = p.composition
            r["primaryLabel"]=a.label;r["rawKind"]=a.kind.rawValue;r["rawPrimary"]=coords(b)
            r["rawPrimaryIoU"]=o/(area(b)+area(truth)-o);r["retained"]=area(f.rect.intersection(truth))/area(truth)
            r["requiredLabels"]=p.visual.anchors.filter(\.required).map(\.label)
            r["otherRequiredOutsideLock"]=p.visual.anchors.dropFirst().filter{$0.required && !$0.sourceBox.rect.intersects(locked.box)}.map(\.label)
            guard seen.insert(id).inserted,let n=cards.firstIndex(where:{$0.plan.id==id}) else {r["status"]=rejection[id] ?? "协议或重复方案";continue}
            let card=cards[n],plan=card.plan,crop=card.image
            r["rawRequiredLabels"]=r["requiredLabels"]
            r["requiredLabels"]=plan.visual.anchors.filter(\.required).map(\.label)
            r["otherRequiredOutsideLock"]=[String]()
            shown += 1;r["shown"]=true;r["shownRank"]=n+1
            let prefix = prefix+"-ai-"+String(i+1)
            r["prefix"] = prefix
            if let dest = CGImageDestinationCreateWithURL(dir.appendingPathComponent(prefix+"-pick.jpg") as CFURL,"public.jpeg" as CFString,1,nil) {
                CGImageDestinationAddImage(dest,crop,nil);if !CGImageDestinationFinalize(dest) {throw CocoaError(.fileWriteUnknown)}
            }
            guard plan.preview.type == "crop" else {r["status"]="参考机位，单图未验证";continue}
            guard let lens=frame.cropLens(f) else {r["status"]="测试镜头不能复现视野";continue}
            let side=lens.liveSpan/frame.scout.span
            r["actualSide"]=side;r["preferredZoom"]=plan.geometry.preferredZoom as Any? ?? NSNull()
            let result = try replay(.init(framing:f,score:Float(plan.score ?? 0),image:crop,plan:plan),prefix,side)
            for k in ["end","error","liveIoU","steps","matched","complete","moving","status","trace"] {r[k]=result[k]}
            r["chainPass"] = row["recognized"] as? Bool == true && result["complete"] as? Bool == true && result["matched"] as? Bool == true
        }
        row["rawCount"]=raw.count;row["shownCount"]=shown;row["plans"]=observations
        row["status"] = shown>0 ? "收到可展示 AI 方案":(raw.isEmpty ? "模型未给方案":"所有 AI 方案被过滤")
        return row
    }
    static func run(_ phase:AIPhase) throws {
        guard CommandLine.arguments.count==3 else {throw CocoaError(.fileNoSuchFile)}
        let dir = URL(fileURLWithPath:CommandLine.arguments[2],isDirectory:true)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        var rows = [[String:Any]]()
        for (i,c) in (cases+validationCases+deskCases+outdoorCases).enumerated() {
            var r = try autoreleasepool {try trial(c,i,dir,ai:phase)}
            r["expectedKind"]=c.kind;r["minimumIoU"]=c.minimum;rows.append(r)
            print(r["prefix"]!,c.name,r["status"]!,r["rawCount"] ?? "",r["shownCount"] ?? "");fflush(stdout)
        }
        let name = phase == .prepare ? "prepared.json":"results.json"
        try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys]).write(to:dir.appendingPathComponent(name),options:.atomic)
    }
}
