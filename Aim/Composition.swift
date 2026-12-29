import Foundation
import Vision
import CoreImage

enum RecommendationMode {
    case local, currentSubject, discover
    var usesAI:Bool { self != .local }
    func seed(_ current:SubjectSeed?) -> SubjectSeed? { self == .discover ? nil : current }
    func intent(scout:Scout, main:Scout.LensRange?, wide:Scout.LensRange?,
                subject:LocalScene.Feature?, faces:[CGRect], bodies:[CGRect], pets:[PetDetection], marks:[CGRect]) -> CompositionFrame? {
        guard usesAI, self != .currentSubject || subject != nil else {return nil}
        return CompositionFrame(scout:scout,main:main,wide:wide,locked:self == .currentSubject ? subject:nil,
                                faces:faces,bodies:bodies,pets:pets,marks:marks)
    }
}

// All IDs, measurements and optics belong to one stable input frame. Only a
// manual tap supplies a lock. Automatic preview boxes are discovery hints.
struct CompositionFrame {
    typealias Feature = LocalScene.Feature
    struct Subject:Decodable {let id,label:String;let kind:PhotoPlan.Kind;let sourceBox:PhotoPlan.Region}
    struct Card {
        let plan:PhotoPlan, image:CGImage, aesthetic:Float?, portrait:PortraitReading?
        var name:String {"拍"+plan.visual.anchors.map(\.label).joined(separator:"和")}

        func duplicates(_ other:Self) -> Bool {
            guard plan.preview.type==other.plan.preview.type,plan.framing.similar(to:other.plan.framing) else {return false}
            let a=plan.visual.anchors,b=other.plan.visual.anchors
            return a.count==b.count && a.allSatisfy{u in b.contains{v in
                u.kind==v.kind && CompositionFrame.overlap(u.sourceBox.rect,v.sourceBox.rect)>0.55
            }}
        }
    }
    let scout:Scout, main:Scout.LensRange?, wide:Scout.LensRange?
    let locked:Feature?, faces,bodies:[CGRect], pets:[PetDetection], marks:[CGRect]
    var hints:[Feature] {
        bodies.map{Feature(kind:.person,box:$0,label:"人物")} +
        faces.filter{f in !bodies.contains(where:{$0.contains(CGPoint(x:f.midX,y:f.midY))})}.map{Feature(kind:.face,box:$0,label:"人脸")} +
        pets.map{Feature(kind:.animal,box:$0.box,label:$0.species == "cat" ? "猫":"狗",species:$0.species)}
    }
    func cropLens(_ f:Framing)->Scout.CropLens? {scout.cropLenses(f,main:main,wide:wide).first}
    private func feasible(_ width:CGFloat) -> Bool {
        (0.4...1).contains(width) && cropLens(.init(title:"",rect:CGRect(x:0,y:0,width:width,height:width))) != nil
    }
    private var cropExamples:[CGFloat] {[1,0.86,0.73,0.64,0.5,scout.mainSide]}
    func preferredWidth(for focus:PhotoProtocol.Focus) -> CGFloat? {
        guard focus != .best else {return nil}
        func fit(_ target:CGFloat) -> CGFloat? {
            ([target]+cropExamples).filter{$0>=target && feasible($0)}.min()
        }
        let tight:CGFloat
        if let locked {
            let b=locked.box, long=max(b.width,b.height)
            let margin=(locked.kind == .animal ? 0.12:0.07)*long
            let withRoom=b.insetBy(dx:-margin,dy:-margin).intersection(Framing.full.rect)
            let span=max(withRoom.width,withRoom.height,long/0.92)
            tight=min(1,max(0.50,ceil(span*20)/20))
        } else {tight=0.50}
        let near=fit(tight)
        if focus == .tight {return near}
        return fit(min(1,max(0.75,ceil((near ?? tight)*25-1e-8)/20)))
    }
    func context(angles:CameraAngles?,portrait:PortraitReading?) -> String {
        func box(_ b:CGRect)->String {"(\(b.minX),\(b.minY),\(b.width),\(b.height))"}
        let vfov = 2*atan(scout.span)*180/CGFloat.pi, hfov = 2*atan(scout.span*scout.aspect)*180/CGFloat.pi
        var s = "Frame aspect width/height \(scout.aspect). FOV horizontal/vertical \(hfov)/\(vfov) degrees. Source zoom \(scout.ultra ? 0.5:1.0). "
        let sizes=Set(cropExamples.filter(feasible)).sorted(by:>)
        s += "Reproducible crop sizes include "+sizes.map{String(format:"%.4f",Double($0))}.joined(separator:", ")+". "
        if let angles {s += "Current pitch \(angles.pitch), roll \(angles.roll.map{String($0)} ?? "unknown") degrees. "}
        if let locked {
            s += "selection=locked. id=selected, kind=\(locked.kind.rawValue), sourceBox x,y,width,height=\(box(locked.box)). Use only this subject. "
            if let p = portrait {
                s += "For thirds put axis x=\(p.axis(p.style(1))) on a vertical third. "
                if p.upper,let eyes = p.eyes {s += "Eyes (\(eyes.x),\(eyes.y)) near upper third. "}
                else if !p.upper {s += "Preserve head and feet with room. "}
            }
        } else {
            s += "selection=auto. Find different worthwhile subjects from the whole frame. "
            for (i,h) in hints.prefix(12).enumerated() {s += "Local h\(i) \(h.kind.rawValue) \(box(h.box)). "}
            for b in marks.prefix(4) {s += "Possible area, not a confirmed subject: \(box(b)). "}
        }
        return s
    }
    static func overlap(_ a:CGRect,_ b:CGRect)->CGFloat {
        let i=a.intersection(b)
        return i.isNull ? 0:i.width*i.height/max(a.width*a.height,b.width*b.height,0.000001)
    }
    private func location(_ s:Subject,image:CGImage)->Feature? {
        let b=s.sourceBox.rect
        func compatible(_ f:Feature)->Bool {
            f.kind==s.kind || ([.region,.landmark].contains(s.kind) && f.kind == .object)
        }
        if let locked {return s.id=="selected" && compatible(locked) && Self.overlap(b,locked.box)>=0.35 ? locked:nil}
        let known=hints
        if let i=known.indices.first(where:{"h"+String($0)==s.id}) {
            return compatible(known[i]) && Self.overlap(b,known[i].box)>=0.35 ? known[i]:nil
        }
        let matches=known.filter{compatible($0) && Self.overlap(b,$0.box)>=0.35}
        if matches.count==1 {return matches[0]}
        guard matches.isEmpty,s.kind != .group else {return nil}
        let source=CIImage(cgImage:image)
        for y:CGFloat in [0.5,0.75] {
            let point=CGPoint(x:b.midX,y:b.minY+y*b.height)
            if let f=SubjectSeed.detect(source,frame:scout,faces:faces,bodies:bodies,pets:pets,tap:point,prior:nil),
               compatible(f),Self.overlap(b,f.box)>=0.35 {return f}
        }
        return nil
    }
    // Build executable plans from verified subjects, never from a model's
    // untrusted required flags. Local landmarks/eyes are verified by the guide.
    func cards(_ payload:Data,image:CGImage,portrait knownPortrait:PortraitReading? = nil,
               limit:Int = 3,
               rejected:((String,String)->Void)? = nil)->[Card] {
        guard let root=try? JSONSerialization.jsonObject(with:payload) as? [String:Any],
              let rows=root["subjects"] as? [[String:Any]],rows.count<=6,
              let raw=root["plans"] as? [[String:Any]] else {return []}
        var subjects=[String:Subject](),measured=[String:Feature](),attempted=Set<String>()
        for row in rows {
            guard let d=try? JSONSerialization.data(withJSONObject:row),let s=try? JSONDecoder().decode(Subject.self,from:d),
                  !s.id.isEmpty,!s.label.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,s.label.count<=80,
                  min(s.sourceBox.width,s.sourceBox.height)>=0.01,Framing.full.rect.contains(s.sourceBox.rect),subjects[s.id]==nil else {return []}
            subjects[s.id]=s
        }
        let handler=VNImageRequestHandler(cgImage:image)
        var readings=[String:PortraitReading](),seen=Set<String>(), result=[Card]()
        func build(_ p:PhotoPlan)->Card? {
            let f=p.framing,r=f.rect
            func no(_ why:String)->Card? {rejected?(p.id,why);return nil}
            guard let ids=p.subjectIds,(1...2).contains(ids.count),Set(ids).count==ids.count,
                  locked==nil || ids==["selected"],p.valid(face:nil,body:nil) else {return no("身份或方案协议无效")}
            if p.preview.type=="crop",cropLens(f)==nil {return no("镜头不可达")}
            var anchors=[PhotoPlan.Anchor](),projected=[String:CGRect](),owners=[Feature]()
            for id in ids {
                guard let s=subjects[id] else {return no("未知主体")}
                let matching=p.visual.anchors.filter{$0.subjectId==id && $0.kind==s.kind && Self.overlap($0.sourceBox.rect,s.sourceBox.rect)>=0.35}
                guard let a=matching.first, matching.count==1 else {return no("主体锚点不唯一")}
                if attempted.insert(id).inserted {measured[id]=location(s,image:image)}
                guard let h=measured[id] else {return no("本地未确认主体")}
                let b=h.box
                guard !owners.contains(where:{Self.overlap($0.box,b)>0.55 || (($0.kind == .face || h.kind == .face) && ($0.box.contains(b) || b.contains($0.box)))}) else {return no("两个身份实际重合")}
                owners.append(h)
                let room = max(0.04*r.width,(h.kind == .animal ? 0.12:0.07)*max(b.width,b.height))
                guard r.contains(b),r==Framing.full.rect || r.contains(b.insetBy(dx:-room,dy:-room).intersection(Framing.full.rect)) else {return no("主体或余量被裁切")}
                let t=CGRect(x:(b.minX-r.minX)/r.width,y:(b.minY-r.minY)/r.height,width:b.width/r.width,height:b.height/r.height)
                let target:PhotoPlan.Target = p.preview.type=="crop" ? .init(cx:t.midX,cy:t.midY,height:t.height):a.target
                projected[a.id]=t
                anchors.append(.init(id:a.id,label:s.label,kind:h.kind,sourceBox:.init(x:b.minX,y:b.minY,width:b.width,height:b.height),
                                     target:target,required:true,subjectId:id,species:h.species,trackingRegion:h.trackingRegion))
            }
            let relations=p.visual.relations.filter{projected[$0.a] != nil && projected[$0.b] != nil}
            if ids.count==2 && (relations.isEmpty || (p.preview.type=="crop" && !relations.allSatisfy{$0.holds(projected[$0.a]!,projected[$0.b]!)})) {
                return no("双主体关系不可验证")
            }
            let geom = p.preview.type=="crop" ? PhotoPlan.Geometry(pitch:nil,roll:p.geometry.roll,preferredZoom:nil):p.geometry
            var plan=PhotoPlan(id:p.id,title:p.title,composition:p.composition,reason:p.reason,score:p.score,preview:p.preview,
                               visual:.init(anchors:anchors,relations:relations),geometry:geom,movement:p.movement)
            plan.subjectIds=ids
            guard plan.valid(face:nil,body:nil) else {return no("绑定后目标越界")}
            let first=anchors[0]
            if first.human && readings[ids[0]]==nil {
                readings[ids[0]]=locked != nil && knownPortrait != nil ? knownPortrait:PortraitReading.measure(handler,box:first.sourceBox.rect,isFace:first.kind == .face)
            }
            let portrait=readings[ids[0]]
            if p.composition=="thirds",let portrait,!portrait.accepts(r) {return no("人像三分线校验拒绝")}
            let pixel=r.applying(.init(scaleX:CGFloat(image.width),y:CGFloat(image.height))).integral
            guard let crop=image.cropping(to:pixel) else {return no("无法生成缩略图")}
            if p.preview.type=="crop" {
                let shot=ShotPlan(scout:scout,frame:f,subject:first.sourceBox.rect,face:first.kind == .face,liveSpan:scout.span*r.width)
                let check=VNImageRequestHandler(cgImage:crop),human=VNDetectHumanRectanglesRequest(),face=VNDetectFaceRectanglesRequest()
                human.upperBodyOnly=false
                if plan.needsBodies {try? check.perform([human])}
                if anchors.contains(where:{$0.kind == .face}) {try? check.perform([face])}
                let bs=plan.needsBodies ? HumanDetection.boxes(human,handler:check):[]
                let fs=(face.results ?? []).map{let b=$0.boundingBox;return CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)}
                let ps=anchors.contains(where:{$0.kind == .animal}) ? PetDetection.detect(check,mirrored:{VNImageRequestHandler(cgImage:crop,orientation:.upMirrored)}):[]
                let boxes=AnchorTracker(plan:plan,shot:shot).update(light:LumaGrid.flipRows(SceneGrid(snapshot:crop).pixels),pose:nil,faces:fs,bodies:bs,pets:ps,image:CIImage(cgImage:crop))
                guard anchors.allSatisfy({a in boxes[a.id].map{Self.overlap($0,projected[a.id]!)>=0.5} == true}) else {return no("目标取景不能找回主体")}
            }
            let beauty=VNCalculateImageAestheticsScoresRequest()
            try? VNImageRequestHandler(cgImage:crop).perform([beauty])
            let score = beauty.results?.first?.overallScore
            return Card(plan:plan,image:crop,aesthetic:score.flatMap { $0.isFinite ? $0:nil },portrait:portrait)
        }
        for item in raw.prefix(limit) {
            guard let d=try? JSONSerialization.data(withJSONObject:item),let p=try? JSONDecoder().decode(PhotoPlan.self,from:d),seen.insert(p.id).inserted else {continue}
            if let c=autoreleasepool(invoking:{build(p)}) {result.append(c)}
        }
        // Prefer reproducible shots. Within a class use the actual crop score;
        // keep model order when scores fall in the same small aesthetic band.
        let ordered=result.enumerated().sorted {a,b in
            if a.element.plan.preview.type != b.element.plan.preview.type {return a.element.plan.preview.type=="crop"}
            func band(_ c:Card)->Int {Int(((c.aesthetic ?? -1)/0.02).rounded())}
            let x=band(a.element),y=band(b.element)
            return x==y ? a.offset<b.offset:x>y
        }.map(\.element)
        var cards=[Card]()
        for c in ordered {
            if cards.contains(where:{c.duplicates($0)}) {rejected?(c.plan.id,"重复取景");continue}
            cards.append(c)
        }
        return cards
    }
}

// One slot per in-flight request. Keep published indices stable as replies arrive.
struct CompositionBatch {
    typealias Focus = PhotoProtocol.Focus
    private(set) var pending=Set(Focus.allCases)
    private(set) var cards=[CompositionFrame.Card]()
    private var failures=[Focus:String]()
    var failure:String {
        if failures.count == Focus.allCases.count,let first=failures[.best] {return first}
        return "没有可拍的 AI 方案 · 可选本地或重新取景"
    }
    mutating func receive(_ focus:Focus,card:CompositionFrame.Card?,issue:String?) -> Bool? {
        guard pending.remove(focus) != nil else {return nil}
        if let issue {failures[focus]=issue}
        guard let card,!cards.contains(where:{card.duplicates($0)}) else {return false}
        cards.append(card)
        return true
    }
}
