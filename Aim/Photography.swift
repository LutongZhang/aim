import Foundation
import CoreImage
import simd

// The wire schema and the checked-in API contract share a single source.
enum PhotoProtocol {
    enum Focus:String,CaseIterable {
        case best,tight,environment

        func prompt(width:CGFloat?) -> String {
            let preference=width.map{" Prefer a feasible crop size near "+String(format:"%.2f",Double($0))+"."} ?? ""
            let brief:String
            switch self {
            case .best:brief="Choose the strongest photograph with no preference for a tight or wide view."
            case .tight:brief="Make the subject the first thing the viewer notices."+preference+" Exclude distracting context and keep enough breathing room."
            case .environment:brief="Keep a clear main subject and show its relationship with the surroundings."+preference+" Retain visible context that tells the story and explain why it belongs in the frame."
            }
            return "From ONE camera frame discover photographic subjects and propose at most ONE photograph. " + brief +
                " Do not sacrifice the subject or lens feasibility for a size. Return no plan if there is no worthwhile photograph.\n" + PhotoProtocol.rules
        }
    }
    static let prompt = "From ONE camera frame discover photographic subjects and propose 0-3 distinct photographs, best first.\n"+rules
    private static let rules = """
    Return a frame-local subjects table and plans. Reuse a supplied local ID for the same subject.
    selection=locked: EVERY plan has subjectIds=["selected"], with its exact source box.
    selection=auto: consider different protagonists before repeating one. You may nominate a visible subject not listed.
    A compelling pair may have TWO subjectIds, only if both matter to the photograph: interaction, contrast or visual dialogue.
    Never add a subject just because it is visible. A pair of nearby people is not automatically a group. No worthwhile subject: return empty arrays.
    Each subjectId has exactly one whole-subject anchor of the same kind, in subjectIds order, with the matching subjectId.
    Background is context, never required; use subjectId=null or omit it. Relations only between the two chosen subjects.
    Use recognizable short Chinese subject labels (e.g. 红车、灰车). Explain the visible reason for each shot.
    Use Chinese titles (2-6 characters), short Chinese labels and reasons. Estimate a score or null.
    Coordinates are normalized, upright, origin top left and y down. preview x,y,size selects
    a same-aspect crop inside the original (0.4...1). Keep the entire chosen subject, limbs, tails and breathing room.
    For crop, derive ALL target coordinates from that SAME crop. Use feasible frame sizes from device context;
    set preferredZoom=null for crop. Keep an original view when it is good. Do not repeat visually identical cards.
    Prefer reproducible crops. Use reference only for a meaningful change of viewpoint or explicit pitch.
    sourceBox is the actual tight original x,y,width,height, never the desired location.
    For person use full visible body, face for a close portrait, group for multiple people together.
    Use animal for a visible cat or dog, including its visible tail in sourceBox and target. Use textured, visually distinct patches for landmarks, objects and regions. For horizon select
    a distinctive short shoreline segment. Avoid flat sky, water and repeated features.
    target cx,cy,height are in the FINAL view. Use null height for unconstrained size.
    Keep targets reachable together. Mark decorative anchors optional. Use distinct ASCII ids.
    Relations link two different required ids. leftOf and above compare edges, noOverlap needs
    separation on either axis. gap is normalized. Do not invent missing features.
    Angles are absolute degrees. Pitch positive up, roll positive clockwise. Use null for
    unconstrained angles. Choose available zoom or null. Movement is optional, never required.
    No metric depth: estimatedDistanceCm must be null. Return [] in plans if nothing reliable.
    """
    static func schema() throws -> [String:Any] {
        #if os(macOS)
        let url = URL(fileURLWithPath:"Docs/Photography/v3/response.schema.json")
        #else
        guard let url = Bundle.main.url(forResource:"response.schema",withExtension:"json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        #endif
        guard let doc = try JSONSerialization.jsonObject(with:Data(contentsOf:url)) as? [String:Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return doc
    }
}

struct PhotoPlan: Decodable {
    struct Preview: Decodable {let type:String; let x,y,size:CGFloat}
    struct Region: Decodable {
        let x,y,width,height:CGFloat
        var rect:CGRect {CGRect(x:x,y:y,width:width,height:height)}
    }
    struct Target: Decodable {let cx,cy:CGFloat;let height:CGFloat?}
    enum Kind:String,Decodable {case face,person,group,animal,object,landmark,horizon,region}
    struct Anchor:Decodable {
        let id,label:String
        let kind:Kind
        let sourceBox:Region
        let target:Target
        let required:Bool
        var subjectId:String? = nil
        var species:String? = nil
        // Local measurement relative to the silhouette; never supplied by a provider.
        var trackingRegion:CGRect? = nil
        private enum CodingKeys:String,CodingKey {case id,label,kind,sourceBox,target,required,species,subjectId}
        var human:Bool {kind == .face || kind == .person || kind == .group}
    }
    struct Relation:Decodable {
        enum Rule:String,Decodable {case leftOf,above,noOverlap}
        let a,b:String
        let rule:Rule
        let gap:CGFloat
        func holds(_ x:CGRect,_ y:CGRect) -> Bool {
            let d = gap-0.000001
            switch rule {
            case .leftOf:return y.minX-x.maxX >= d
            case .above:return y.minY-x.maxY >= d
            case .noOverlap:return max(x.minX-y.maxX,y.minX-x.maxX,x.minY-y.maxY,y.minY-x.maxY) >= d
            }
        }
    }
    struct Visual:Decodable {let anchors:[Anchor];let relations:[Relation]}
    struct Angle:Decodable {let targetDeg,toleranceDeg:Double}
    struct Geometry:Decodable {let pitch,roll:Angle?;let preferredZoom:CGFloat?}
    struct Movement:Decodable {let direction:String;let estimatedDistanceCm:Double?}
    let id,title,composition,reason:String
    let score:Double?
    let preview:Preview
    let visual:Visual
    let geometry:Geometry
    let movement:Movement?
    var subjectIds:[String]? = nil
    // Never decoded from provider JSON. Only the measured local planner creates this view.
    var localView:LocalView? = nil
    var localLeadingLine:GuideSegment? = nil
    private enum CodingKeys:String,CodingKey {case id,title,composition,reason,score,preview,visual,geometry,movement,subjectIds}
    var framing:Framing {Framing(title:title,rect:CGRect(x:preview.x,y:preview.y,width:preview.size,height:preview.size))}
    var needsBodies:Bool {visual.anchors.contains{$0.kind == .person || $0.kind == .group}}

    func valid(face:CGRect?,body:CGRect?) -> Bool {
        let r = framing.rect
        guard !id.isEmpty,!title.isEmpty,title.count <= 80,(0.4...1).contains(preview.size),
              Framing.full.rect.contains(r),["crop","reference"].contains(preview.type),
              (1...5).contains(visual.anchors.count),visual.anchors.first?.required == true,
              Set(visual.anchors.map(\.id)).count == visual.anchors.count,visual.relations.count <= 6,
              score.map({(0...100).contains($0)}) ?? true,
              movement?.estimatedDistanceCm == nil else {return false}
        if let face,!r.contains(face) {return false}
        if let body,!r.contains(body.insetBy(dx:-0.012,dy:-0.012).intersection(Framing.full.rect)) {return false}
        if preview.type == "crop" && (movement != nil || geometry.pitch != nil || (geometry.roll?.targetDeg ?? 0) != 0) {return false}
        if let p = geometry.pitch,abs(p.targetDeg)>90 || !(1...10).contains(p.toleranceDeg) {return false}
        if let p = geometry.roll,abs(p.targetDeg)>45 || !(1...10).contains(p.toleranceDeg) {return false}
        if let z = geometry.preferredZoom,![CGFloat(0.5),1,2].contains(z) {return false}
        var required = Set<String>()
        for a in visual.anchors {
            let t = a.target, b = a.sourceBox
            guard !a.id.isEmpty,!a.label.isEmpty,a.label.count <= 80,
                  min(b.width,b.height) >= 0.01,Framing.full.rect.contains(b.rect),
                  (0...1).contains(t.cx),(0...1).contains(t.cy) else {return false}
            if let h = t.height {
                let w = localView?.project(b.rect)?.width ?? h*b.width/b.height
                guard h >= 0.01,h/2 <= min(t.cy,1-t.cy)+0.000001,
                      w/2 <= min(t.cx,1-t.cx)+0.000001 else {return false}
            }
            if a.required {required.insert(a.id)}
        }
        return visual.relations.allSatisfy {rel in
            rel.a != rel.b && required.contains(rel.a) && required.contains(rel.b) && (0...1).contains(rel.gap)
        }
    }

    static func decode(_ data:Data,face:CGRect?,body:CGRect?) -> [PhotoPlan] {
        guard let root = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
              let items = root["plans"] as? [[String:Any]] else {return []}
        var ids = Set<String>()
        return items.prefix(3).compactMap {item in
            guard let json = try? JSONSerialization.data(withJSONObject:item),
                  let plan = try? JSONDecoder().decode(PhotoPlan.self,from:json),
                  plan.valid(face:face,body:body),ids.insert(plan.id).inserted else {return nil}
            return plan
        }
    }
}

struct CameraAngles {
    static let minimumHorizontal=0.2
    let pitch:Double
    let roll:Double?
    init(x:Double,y:Double,z:Double) {
        let v = hypot(x,y)
        pitch = atan2(z,v)*180/Double.pi
        roll = v < Self.minimumHorizontal ? nil : atan2(x,-y)*180/Double.pi
    }
}

// Source and detections use top-left coordinates. The luma buffer is bottom-up.
extension ShotPlan {
    func projected(_ source:CGRect, pose:simd_quatd?) -> CGRect? {
        let rotation = reference.pose.flatMap { ref in pose.map { $0.inverse * ref } }
        let span = Double(reference.span)
        if rotation == nil {
            // With no measured attitude the only available prediction is the
            // planned view, the same fallback used for background comparison.
            let side = CGFloat(longAxis/span)
            let r = CGRect(x:0.5+(source.minX-aim.x)/side,y:0.5+(source.minY-aim.y)/side,
                           width:source.width/side,height:source.height/side)
            return r.intersects(Framing.full.rect) ? r:nil
        }
        var result = CGRect.null
        for x in [source.minX,source.maxX] {
            for y in [source.minY,source.maxY] {
                let v = SIMD3((2*Double(x)-1)*span*aspect,(1-2*Double(y))*span,-1)
                let d = rotation?.act(v) ?? v
                guard d.z < -0.1 else {return nil}
                let p = CGPoint(x:0.5-d.x/(2*d.z*longAxis*aspect),y:0.5+d.y/(2*d.z*longAxis))
                result = result.union(CGRect(origin:p,size:.zero))
            }
        }
        return result.intersects(Framing.full.rect) ? result : nil
    }
}

// Match the original template every frame to limit drift after a lens switch.
// Pose gives a search prior only. Weak or ambiguous observations never count.
private struct Patch {
    let values:[Double]
    let region:CGRect
    let silhouetteValues:[Double]?
    private static func subrect(_ r:CGRect,in b:CGRect) -> CGRect {
        CGRect(x:b.minX+r.minX*b.width,y:b.minY+r.minY*b.height,width:r.width*b.width,height:r.height*b.height)
    }
    static func samples(_ image:[UInt8],_ r:CGRect) -> [Double]? {
        let w = SceneGrid.w,h = SceneGrid.h
        guard image.count == w*h,Framing.full.rect.contains(r),r.width >= 0.04,r.height >= 0.03 else {return nil}
        var a = [Double]()
        a.reserveCapacity(49)
        for j in 0..<7 {
            let fy = min(Double(h-1),max(0,(r.minY+r.height*(CGFloat(j)+0.5)/7)*CGFloat(h)-0.5))
            let y = Int(fy),t = fy-Double(y)
            for i in 0..<7 {
                let fx = min(Double(w-1),max(0,(r.minX+r.width*(CGFloat(i)+0.5)/7)*CGFloat(w)-0.5))
                let x = Int(fx),u = fx-Double(x),next = min(w-1,x+1)
                let row = (h-1-y)*w, below = max(0,h-2-y)*w
                let v0 = (1-u)*Double(image[row+x])+u*Double(image[row+next])
                let v1 = (1-u)*Double(image[below+x])+u*Double(image[below+next])
                a.append((1-t)*v0+t*v1)
            }
        }
        let mean = a.reduce(0,+)/49
        var norm = 0.0
        for i in a.indices {a[i] -= mean; norm += a[i]*a[i]}
        guard norm > 49*25 else {return nil}
        let factor = 1/sqrt(norm)
        for i in a.indices {a[i] *= factor}
        return a
    }
    init?(_ image:[UInt8],_ box:CGRect,region:CGRect? = nil) {
        self.region = region ?? Framing.full.rect
        guard let a = Self.samples(image,Self.subrect(self.region,in:box)) else {return nil}
        values = a
        silhouetteValues = region == nil ? nil : Self.samples(image,box)
        if region != nil && silhouetteValues == nil {return nil}
    }
    private func outline(for core:CGRect) -> CGRect {
        if region == Framing.full.rect {return core}
        let w = core.width/region.width,h = core.height/region.height
        return CGRect(x:core.minX-region.minX*w,y:core.minY-region.minY*h,width:w,height:h)
    }
    func identityScore(_ light:[UInt8],box:CGRect)->Double? {
        guard let sample=Self.samples(light,Self.subrect(region,in:box)) else {return nil}
        return zip(values,sample).reduce(0){$0+$1.0*$1.1}
    }
    func locate(_ image:[UInt8],near silhouette:CGRect,previous:CGRect?) -> CGRect? {
        var candidates:[(CGFloat,CGRect)] = []
        let prediction = Self.subrect(region,in:silhouette)
        let prior = previous.map{Self.subrect(region,in:$0)} ?? prediction
        func search(_ center:CGRect, radius:Int, step:CGFloat, scales:[CGFloat]) {
            for s in scales {
                let size = CGSize(width:prediction.width*s,height:prediction.height*s)
                for j in -radius...radius {
                    for i in -radius...radius {
                        let p = CGPoint(x:center.midX+CGFloat(i)*step/CGFloat(SceneGrid.w),
                                        y:center.midY+CGFloat(j)*step/CGFloat(SceneGrid.h))
                        let box = GuideFrames.centered(p,size)
                        guard let sample = Self.samples(image,box) else {continue}
                        var corr = 0.0
                        for k in values.indices {corr += values[k]*sample[k]}
                        if corr < 0.65 {continue}
                        // The distinctive part establishes identity. Check the
                        // full silhouette too before extrapolating its size.
                        if let silhouetteValues {
                            guard let outer = Self.samples(image,outline(for:box)) else {continue}
                            var full = 0.0
                            for k in outer.indices {full += outer[k]*silhouetteValues[k]}
                            corr = (corr+full)/2
                        }
                        let cost = hypot(p.x-prediction.midX,p.y-prediction.midY) +
                            hypot(p.x-prior.midX,p.y-prior.midY)
                        candidates.append((CGFloat(corr)-cost*0.6-abs(1-s)*0.12,box))
                    }
                }
            }
        }
        // Keep translations on the sample lattice so small shifts do not
        // select a neighbouring source pixel differently on each axis.
        if min(prediction.width*CGFloat(SceneGrid.w),prediction.height*CGFloat(SceneGrid.h)) < 10 {
            // Do not stride past a narrow subject whose texture occupies only a
            // few columns. Keep the same search radius and identity thresholds.
            search(prediction,radius:6,step:1,scales:[1])
        } else {search(prediction,radius:3,step:2,scales:[1])}
        if hypot(prior.midX-prediction.midX,prior.midY-prediction.midY) > 0.02 {search(prior,radius:2,step:2,scales:[1])}
        guard let coarse = candidates.max(by:{$0.0 < $1.0}) else {return nil}
        search(coarse.1,radius:1,step:1,scales:silhouetteValues == nil ? [0.85,1,1.15]:[0.85,0.925,1,1.075,1.15])
        if let local = candidates.max(by:{$0.0 < $1.0}),local.0 < 0.71 {
            // A narrow edge may fall between two luma samples after a pan.
            search(local.1,radius:2,step:0.5,scales:[0.95,1,1.05])
        }
        guard let best = candidates.max(by:{$0.0 < $1.0}),best.0 >= 0.71 else {return nil}
        for (score,box) in candidates where best.0-score < 0.035 {
            if hypot(box.midX-best.1.midX,box.midY-best.1.midY) > 0.055 {return nil}
        }
        return outline(for:best.1)
    }
}

// Only whole foreground objects can be redetected as instances. Keep the original
// color crop for identity; a recovered template changes how we track, not who we seek.
private struct ObjectTrack {
    private let anchor:PhotoPlan.Anchor, source:CGImage
    private var patch:Patch?
    private var originalPrint:VNFeaturePrintObservation?
    private var basis:SubjectSeed?, last:SubjectSeed?
    private var misses=0
    private static let lostAfter=3, retryEvery=6 // analyzed frames, not display refreshes
    private static let ci=CIContext()
    private static let maxDistance:Float=0.55 // Vision feature-print revision 2, not a probability

    init(_ a:PhotoPlan.Anchor,source:CGImage,patch:Patch?) {
        anchor=a;self.source=source;self.patch=patch
    }
    private static func appearance(_ image:CIImage,_ box:CGRect)->VNFeaturePrintObservation? {
        let r=Framing(title:"",rect:box).photoRect(image.extent)
        guard !r.isEmpty else {return nil}
        let crop=image.cropped(to:r).transformed(by:.init(translationX:-r.minX,y:-r.minY))
        // Compare on the same sampling grid: the planning thumbnail and live video
        // have different resolutions and alias fine patterns (e.g. fabric) differently.
        let uniform=crop.applyingFilter("CILanczosScaleTransform",parameters:[
            "inputScale":224/max(r.width,r.height),"inputAspectRatio":1])
        guard let pixels=ci.createCGImage(uniform,from:uniform.extent) else {return nil}
        let req=VNGenerateImageFeaturePrintRequest()
        req.revision=VNGenerateImageFeaturePrintRequestRevision2
        req.imageCropAndScaleOption = .scaleFit
        do {try VNImageRequestHandler(cgImage:pixels,orientation:.up).perform([req])} catch {return nil}
        return req.results?.first
    }
    private func observation(_ b:CGRect,in frame:Scout)->SubjectSeed {
        .init(feature:.init(kind:.object,box:b,label:anchor.label),scout:frame)
    }
    mutating func measure(in frame:Scout,image:CIImage?,expected:CGRect?,previous:CGRect?,
                          identified:(CGRect)->Bool)->CGRect? {
        let predicted=basis?.prediction(in:frame) ?? expected
        if misses<Self.lostAfter,let predicted,
           let b=patch?.locate(frame.luma,near:predicted,previous:previous),identified(b) {
            last=observation(b,in:frame);misses=0;return b
        }
        misses+=1
        guard misses>=Self.lostAfter,(misses-Self.lostAfter).isMultiple(of:Self.retryEvery),let image,
              let near=last?.prediction(in:frame) ?? predicted else {return nil}
        let roi=SubjectSeed.searchWindow(around:CGPoint(x:near.midX,y:near.midY),expected:near)
        let candidates=SubjectSeed.foregroundBoxes(image,in:roi).filter { b in
            SubjectSeed.nearby(b,near) && identified(b)
        }
        guard !candidates.isEmpty else {return nil}
        if originalPrint == nil {originalPrint=Self.appearance(CIImage(cgImage:source),anchor.sourceBox.rect)}
        guard let originalPrint else {return nil}
        var match:CGRect?
        for b in candidates {
            var distance:Float=0
            guard let candidate=Self.appearance(image,b) else {return nil}
            do {try originalPrint.computeDistance(&distance,to:candidate)} catch {return nil}
            guard distance.isFinite else {return nil}
            if distance>Self.maxDistance {continue}
            // Two plausible instances: position alone must not break the tie.
            guard match == nil else {return nil}
            match=b
        }
        guard let b=match,let fresh=Patch(frame.luma,b,region:anchor.trackingRegion) else {return nil}
        patch=fresh;basis=observation(b,in:frame);last=basis;misses=0
        return b
    }
    mutating func rejectConflict() {
        last=nil;basis=nil;misses=Self.lostAfter
    }
}

// One instance per selection. Updated exclusively on the serial analysis queue.
final class AnchorTracker {
    let plan:PhotoPlan
    let shot:ShotPlan
    private var patches:[String:Patch] = [:]
    private var objects:[String:ObjectTrack] = [:]
    private var previous:[String:CGRect] = [:]
    private var previousCore:[String:CGRect] = [:]
    private let peers:[PhotoPlan.Anchor]
    private var identities:[String:Patch]=[:]
    init(plan:PhotoPlan,shot:ShotPlan) {
        self.plan = plan; self.shot = shot
        let subjects=plan.visual.anchors.filter(\.required)
        peers=plan.subjectIds?.count==2 && subjects.count==2 &&
            (subjects[0].kind==subjects[1].kind || subjects.allSatisfy(\.human)) ? subjects:[]
        for a in peers {identities[a.id]=Patch(shot.reference.luma,a.sourceBox.rect,region:a.trackingRegion)}
        for a in plan.visual.anchors where !a.human && a.kind != .animal {
            let patch=Patch(shot.reference.luma,a.sourceBox.rect,region:a.trackingRegion)
            if a.required,a.kind == .object,let source=shot.reference.snapshot {
                objects[a.id]=ObjectTrack(a,source:source,patch:patch)
            } else {patches[a.id]=patch}
        }
    }
    func update(light:[UInt8],pose:simd_quatd?,faces:[CGRect],bodies:[CGRect],pets:[PetDetection] = [],image:CIImage? = nil) -> [String:CGRect] {
        var result:[String:CGRect] = [:]
        var edges:[(cost:CGFloat,id:String,key:String,box:CGRect,reference:CGRect)] = []
        func identified(_ a:PhotoPlan.Anchor,_ b:CGRect)->Bool {
            guard let peer=peers.first(where:{$0.id != a.id}) else {return true}
            guard let own=identities[a.id]?.identityScore(light,box:b),own>=0.65,
                  let other=identities[peer.id]?.identityScore(light,box:b) else {return false}
            return own-other>=0.035
        }
        var people = bodies
        if let a = plan.visual.anchors.first,a.kind == .person,let image,
           let expected = shot.projected(a.sourceBox.rect,pose:pose),expected.height < 0.16 {
            let ref = previous[a.id] ?? expected
            if !people.contains(where:{$0.intersects(ref) && $0.height < 2*ref.height}) {
                for b in HumanDetection.focused(image,near:CGPoint(x:ref.midX,y:ref.midY),following:true)
                    where !people.contains(where:{$0.contains(CGPoint(x:b.midX,y:b.midY)) && $0.height < 2*b.height}) {
                    people.append(b)
                }
            }
        }
        let frame=Scout(ultra:shot.reference.ultra,span:CGFloat(shot.longAxis),mainSpan:shot.reference.mainSpan,
                        aspect:CGFloat(shot.aspect),pose:pose,luma:light)
        for a in plan.visual.anchors {
            let projection=shot.projected(a.sourceBox.rect,pose:pose)
            if var object=objects[a.id] {
                result[a.id]=object.measure(in:frame,image:image,expected:projection,previous:previous[a.id],identified:{identified(a,$0)})
                objects[a.id]=object
                continue
            }
            guard let expected=projection else {continue}
            if !a.human && a.kind != .animal {
                if let box = patches[a.id]?.locate(light,near:expected,previous:previous[a.id]),identified(a,box) {
                    result[a.id] = box
                }
                continue
            }
            var boxes = a.kind == .face ? faces : people
            if a.kind == .animal {boxes = pets.map(\.box)}
            if a.kind == .group {
                boxes = boxes.filter { $0.intersects(expected.insetBy(dx:-0.08,dy:-0.08)) }
                guard boxes.count >= 2 else {continue}
                boxes = [boxes.reduce(CGRect.null){$0.union($1)}]
            }
            let firstEdge = edges.count
            for (index,b) in boxes.enumerated() {
                guard identified(a,b) else {continue}
                if a.kind == .animal, let species = a.species,pets[index].species != species {continue}
                let core = a.kind == .animal ? (pets[index].detectorBox ?? b) : b
                let maxDistance:CGFloat = a.kind == .animal ? 0.18:(previous[a.id] == nil ? 0.31:0.20)
                func costFor(_ ref:CGRect,_ current:CGRect) -> CGFloat? {
                    let scale = min(ref.height,current.height)/max(ref.height,current.height)
                    let distance = hypot(ref.midX-current.midX,ref.midY-current.midY)
                    guard scale > 0.48,distance < maxDistance else {return nil}
                    return distance+0.18*(1-scale)+(a.required ? 0:1)
                }
                // The first projected reference includes the full silhouette.
                // Between live frames prefer the stable detector rectangle. If the
                // detector loses a limb, allow a unique overlapping silhouette.
                let ref = previous[a.id] ?? expected
                var match = costFor(previousCore[a.id] ?? expected,core)
                if a.kind == .animal && (previous[a.id] == nil || match == nil) {
                    if let outline = costFor(ref,b),ref.intersects(b),outline < (match ?? .infinity) {
                        match = outline
                    }
                }
                guard let cost = match else {continue}
                edges.append((cost,a.id,a.kind.rawValue+String(index),b,core))
            }
            // A near tie between pets cannot establish identity after occlusion.
            if a.kind == .animal, edges.count-firstEdge > 1 {
                let costs = edges[firstEdge...].map { $0.cost }.sorted()
                if costs[1]-costs[0] < 0.025 {edges.removeSubrange(firstEdge...)}
            }
        }
        var used = Set<String>()
        previousCore.removeAll(keepingCapacity:true)
        for edge in edges.sorted(by:{$0.cost < $1.cost}) where result[edge.id] == nil {
            if used.insert(edge.key).inserted {
                result[edge.id] = edge.box
                previousCore[edge.id] = edge.reference
            }
        }
        if peers.count==2,let x=result[peers[0].id],let y=result[peers[1].id] {
            let i=x.intersection(y)
            if !i.isNull && i.width*i.height>0.55*min(x.width*x.height,y.width*y.height) {
                for a in peers {result.removeValue(forKey:a.id);previousCore.removeValue(forKey:a.id);objects[a.id]?.rejectConflict()}
            }
        }
        previous = result
        return result
    }
}

// All required anchors share a stability window. The active overlay is only
// changed at a stable checkpoint, even while real-time boxes keep moving.
struct MultiGuide {
    let plan:PhotoPlan
    private var still = Stillness()
    private var baseline:[String:CGRect] = [:]
    private var active:String?
    private var suggestedMove = false
    private var moveStart:Double?
    let portrait:PortraitReading?
    let style:PortraitReading.Style?
    init(_ plan:PhotoPlan,portrait:PortraitReading? = nil) {
        self.plan = plan
        if let view=plan.localView {self.portrait=portrait?.projected(in:view)} else {self.portrait=portrait}
        style = plan.composition == "thirds" ? self.portrait?.style(plan.localView == nil ? plan.preview.size:1):nil
    }
    mutating func update(shot:ShotPlan,boxes:[String:CGRect],light:[UInt8],pose:simd_quatd?,
                         angles:CameraAngles?,turning:Bool,time:Double,cameraReady:Bool,live:PortraitReading? = nil) -> Guidance {
        let required = plan.visual.anchors.filter(\.required)
        let moved = required.contains { a in
            guard let b = boxes[a.id],let old = baseline[a.id] else {return boxes[a.id] != baseline[a.id]}
            return max(abs(b.midX-old.midX),abs(b.midY-old.midY),abs(b.height-old.height)) > 0.025
        }
        if moved || turning {baseline = boxes}
        let stable = still.ready(light,time:time,rotating:turning || moved,delay:0.6)
        var portraitHint:String?, portraitCorrection:Suggestion?
        var matches = plan.visual.anchors.map { a -> VisualMatch in
            let current = boxes[a.id], src = a.sourceBox.rect
            let h = a.target.height ?? current?.height ?? src.height
            let ratio = src.width/src.height
            let w = a.target.height == nil ? (current?.width ?? src.width) : h*ratio
            // An unconstrained anchor near an edge must keep its target center.
            let size = CGSize(width:min(w,2*min(a.target.cx,1-a.target.cx)),
                              height:min(h,2*min(a.target.cy,1-a.target.cy)))
            var r = plan.localView?.project(src) ?? GuideFrames.centered(CGPoint(x:a.target.cx,y:a.target.cy),size)
            let main = a.id == required.first?.id
            if main,let style,let portrait,let current {
                if let live {
                    let crop = plan.localView == nil ? plan.framing.rect:Framing.full.rect
                    let specified = portrait.accepts(crop) && plan.preview.type == "crop"
                    let x:CGFloat = specified ? (portrait.axis(style)-crop.minX)/crop.width : (a.target.cx < 0.5 ? 1.0/3:2.0/3)
                    let y:CGFloat = specified ? portrait.eyes.map{($0.y-crop.minY)/crop.height} ?? 1.0/3 : 1.0/3
                    // Align the anatomical point, even when it is offset from the box center.
                    let dx = x-live.axis(style)
                    r.origin.x = current.midX+dx-r.width/2
                    if portrait.upper,let eyes = live.eyes {
                        r.origin.y = current.midY+y-eyes.y-r.height/2
                    }
                    if portrait.upper && live.eyes == nil {portraitHint = "暂未看清眼睛"}
                    else if !portrait.upper && live.upper {portraitHint = "请把全身拍进画面"}
                    else if current.minY < 0.025 {portraitHint = "头顶多留一点空间"}
                    else if !portrait.upper && max(current.maxY,live.feetY ?? 0) > 0.975 {portraitHint = "脚下多留一点空间"}
                    else if abs(dx) > 0.04 {portraitHint = style == .close ? "让眼睛靠近竖线":"让身体中轴靠近竖线"}
                    else if portrait.upper,let eyes = live.eyes,abs(eyes.y-y) > 0.04 {portraitHint = "让眼睛靠近上三分线"}
                    if !portrait.upper {
                        let head = current.minY < 0.025, feet = max(current.maxY,live.feetY ?? 0) > 0.975
                        if head && feet {portraitCorrection = Suggestion(action:"scale",direction:"farther")}
                        else if head || feet {portraitCorrection = Suggestion(action:"tilt",direction:feet ? "down":"up")}
                    }
                } else {portraitHint = "正在确认人像位置"}
            }
            let pair = GuideFrames(current:current,target:r,sightLine:false)
            return VisualMatch(pair,id:a.id,fullBody:a.kind == .person && !(main && portrait?.upper == true),
                               ignoreSize:a.target.height == nil,verified:!main || portraitHint == nil)
        }
        let missing = required.first{boxes[$0.id] == nil}
        let unsatisfied = matches.first { m in !m.aligned && required.contains{$0.id == m.anchorId} }
        let broken = plan.visual.relations.first { rel in
            guard let a = boxes[rel.a],let b = boxes[rel.b] else {return false}
            return !rel.holds(a,b)
        }
        let primary = required.first?.id
        if let primary,unsatisfied?.anchorId == primary {
            // Immediately return to the subject if it slips out of alignment.
            active = primary
        } else if stable || active == nil {
            active = missing?.id ?? unsatisfied?.anchorId ?? broken?.a ?? primary
        }
        if let i = matches.firstIndex(where:{$0.anchorId == active}) {
            matches.swapAt(0,i)
        }
        let viewError=plan.localView?.error(at:pose)
        func output(_ state:Guidance.State,_ suggestion:Suggestion? = nil,_ message:String? = nil) -> Guidance {
            Guidance(state:state,matches:matches,suggestion:suggestion,detail:message,localViewError:viewError)
        }
        if !stable {
            if let first = matches.first, first.currentBox == nil,
               let a = required.first(where:{$0.id == first.anchorId}) {
                return output(.lost,nil,"正在寻找" + String(a.label.prefix(10)))
            }
            return output(.moving)
        }
        if plan.localView != nil {
            guard let viewError else {return output(.evaluating,nil,"无法确认朝向 · 请对回推荐画面")}
            if let cue=viewError.suggestion {return output(.aligning,cue,"按预览调整手机朝向")}
        }
        let mask = required.first(where:{$0.human || $0.kind == .animal}).flatMap{boxes[$0.id]}
        let scene = shot.sceneMatch(light,pose:pose,excluding:mask)
        var evidence = scene.evidence
        // Before alignment a translation of the same scene can look like a
        // different background. Use a measured primary only to register the
        // images; keep the original scene test for the final ready decision.
        var backgroundCorrection:Suggestion?
        if evidence != .similar,pose == nil || shot.reference.pose == nil,
           let m = matches.first(where:{$0.anchorId == primary}),let b = m.currentBox?.rect,
           let a = required.first,let predicted = shot.projected(a.sourceBox.rect,pose:nil) {
            let delta = CGPoint(x:predicted.midX-b.midX,y:predicted.midY-b.midY)
            if max(abs(delta.x),abs(delta.y)) <= 0.20 {
                if unsatisfied?.anchorId == primary {
                    evidence = shot.verifyScene(light,pose:nil,excluding:mask,registration:delta)
                }
                if evidence != .similar && plan.preview.type == "crop" {
                    // Detector center jitter changes the inferred offset. Check
                    // the background itself within one position tolerance.
                    var best:(Double,CGPoint)?
                    for dx:CGFloat in [-0.04,-0.02,0,0.02,0.04] {for dy:CGFloat in [-0.04,-0.02,0,0.02,0.04] {
                        let offset = CGPoint(x:delta.x+dx,y:delta.y+dy)
                        if let score = shot.sceneCorrelation(light,pose:nil,excluding:mask,registration:offset),
                           score > (best?.0 ?? 0.70) {best = (score,offset)}
                    }}
                    if let (_,offset) = best {
                        if unsatisfied != nil {evidence = .similar}
                        else if max(abs(offset.x),abs(offset.y)) > 0.02 {
                            backgroundCorrection = abs(offset.x)>abs(offset.y)
                                ? Suggestion(action:"pan",direction:offset.x<0 ? "right":"left")
                                : Suggestion(action:"tilt",direction:offset.y<0 ? "down":"up")
                        }
                    }
                }
            }
        }
        if evidence == .different && backgroundCorrection == nil {return output(.replan)}
        if let missing,active == missing.id {return output(.lost,nil,"暂未找到"+String(missing.label.prefix(10)))}
        if plan.localView == nil,let p = plan.geometry.roll {
            guard let roll = angles?.roll else {return output(.evaluating,nil,"无法确认水平角")}
            if abs(p.targetDeg-roll) > p.toleranceDeg {
                return output(.aligning,Suggestion(action:"roll",direction:p.targetDeg > roll ? "clockwise":"counterclockwise"),"调整倾斜角度")
            }
        }
        if let p = plan.geometry.pitch {
            guard let pitch = angles?.pitch else {return output(.evaluating,nil,"无法确认俯仰角")}
            if abs(p.targetDeg-pitch) > p.toleranceDeg {
                return output(.aligning,Suggestion(action:"tilt",direction:p.targetDeg > pitch ? "up":"down"),"调整俯仰角度")
            }
        }
        if unsatisfied != nil || broken != nil {
            var suggestion:Suggestion?
            if let move = plan.movement,!suggestedMove {
                if moveStart == nil {moveStart = time}
                if time - (moveStart ?? time) < 1.8 {
                    suggestion = Suggestion(action:"translate",direction:move.direction)
                } else {suggestedMove = true}
            }
            if let rel = broken, unsatisfied == nil {
                let labels = Dictionary(uniqueKeysWithValues:required.map{($0.id,$0.label)})
                let other = String((labels[rel.b] ?? "另一目标").prefix(8))
                let text = rel.rule == .noOverlap ? "与"+other+"分开" :
                    ("放在"+other+(rel.rule == .above ? "上方":"左侧"))
                return output(.aligning,suggestion,(labels[rel.a] ?? "主体")+text)
            }
            if suggestion == nil,let m = unsatisfied,let b = m.currentBox?.rect {
                let t = m.targetBox.rect, dx = b.midX-t.midX,dy = b.midY-t.midY
                if max(abs(dx),abs(dy)) > VisualMatch.positionTolerance {
                    suggestion = abs(dx) > abs(dy) ? Suggestion(action:"pan",direction:dx > 0 ? "right":"left") :
                        Suggestion(action:"tilt",direction:dy > 0 ? "down":"up")
                } else if abs(b.height/t.height-1) > 0.12 {
                    suggestion = Suggestion(action:"scale",direction:b.height < t.height ? "closer":"farther")
                }
            }
            if let portraitHint {
                if portraitHint == "暂未看清眼睛" || portraitHint == "正在确认人像位置" {
                    return output(.evaluating,nil,portraitHint)
                }
                return output(.aligning,portraitCorrection ?? suggestion,portraitHint)
            }
            return output(.aligning,suggestion)
        }
        if let backgroundCorrection {return output(.aligning,backgroundCorrection,"主体已对齐 · 微调背景取景")}
        // Registration above may rescue a not-yet-aligned anchor; those frames return
        // before this point. Only the original scene measurement can release the shutter.
        var result=Guidance.atFinalGate(matches,cameraReady:cameraReady,scene:scene)
        result.localViewError=viewError
        return result
    }
}

import Vision

enum HumanDetection {
    // Magnify the actual pixels around a click (or an existing small person).
    // A cropped limb or a bystander at the crop boundary is not a full body.
    static func focused(_ image:CIImage,near p:CGPoint,following:Bool = false) -> [CGRect] {
        let extent = image.extent
        guard extent.width.isFinite,extent.height.isFinite,!extent.isEmpty else {return []}
        var previous:[(box:CGRect,confidence:Float)] = []
        for side:CGFloat in (following ? [0.24,0.32,0.18]:[0.24,0.18]) {
            let seen = focused(image,near:p,side:side)
            let strong = seen.filter{$0.confidence >= 0.65}
            if !strong.isEmpty {return strong.map(\.box)}
            // For a known person two independent crops may corroborate an
            // otherwise marginal full-body detection after the camera moves.
            if following,seen.count == 1,let b = seen.first {
                let matches = previous.filter { a in
                    let r = a.box.intersection(b.box)
                    let i = r.isNull ? 0:r.width*r.height
                    return i >= 0.70*(a.box.width*a.box.height+b.box.width*b.box.height-i)
                }
                if matches.count == 1 {return [b.confidence >= matches[0].confidence ? b.box:matches[0].box]}
            }
            previous += seen
        }
        return []
    }
    private static func focused(_ image:CIImage,near p:CGPoint,side:CGFloat) -> [(box:CGRect,confidence:Float)] {
        let extent = image.extent
        let roi = CGRect(x:min(1-side,max(0,p.x-side/2)),y:min(1-side,max(0,p.y-side/2)),width:side,height:side)
        let bounds = Framing(title:"",rect:roi).photoRect(extent)
        let local = image.cropped(to:bounds).transformed(by:.init(translationX:-bounds.minX,y:-bounds.minY))
        let request = VNDetectHumanRectanglesRequest()
        request.upperBodyOnly = false
        try? VNImageRequestHandler(ciImage:local).perform([request])
        return (request.results ?? []).compactMap { obs in
            let b = obs.boundingBox
            guard obs.confidence >= 0.55,b.minX>0.02,b.minY>0.02,b.maxX<0.98,b.maxY<0.98,b.height<0.65 else {return nil}
            let r = CGRect(x:(bounds.minX-extent.minX+b.minX*bounds.width)/extent.width,
                          y:(extent.maxY-bounds.maxY+(1-b.maxY)*bounds.height)/extent.height,
                          width:b.width*bounds.width/extent.width,height:b.height*bounds.height/extent.height)
            return (r,obs.confidence)
        }
    }
    // Vision reports human rectangles in full-image coordinates even for an ROI.
    static func boxes(_ primary:VNDetectHumanRectanglesRequest, handler:VNImageRequestHandler,
                      threshold:Float = 0.55, search:Bool = true) -> [CGRect] {
        func read(_ req:VNDetectHumanRectanglesRequest,_ confidence:Float) -> [CGRect] {
            (req.results ?? []).filter{$0.confidence >= confidence}.map {
                let b = $0.boundingBox
                return CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)
            }
        }
        let found = read(primary,threshold)
        guard found.isEmpty, search else {return found}
        var small = [CGRect]()
        for x:CGFloat in [0,0.225,0.45] {
            let region = VNDetectHumanRectanglesRequest()
            region.upperBodyOnly = false
            region.regionOfInterest = CGRect(x:x,y:0.225,width:0.55,height:0.55)
            do {try handler.perform([region])} catch {continue}
            for b in read(region,max(threshold,0.65)) where b.height < 0.32 && b.height > b.width {
                guard b.minY > 0.23, b.maxY < 0.77,
                      !small.contains(where:{$0.contains(CGPoint(x:b.midX,y:b.midY))}) else {continue}
                small.append(b)
            }
        }
        return small
    }
}

struct PetDetection {
    let species:String
    let box:CGRect
    // Paw/ear visibility changes with pose. Keep the detector rectangle for
    // association and the joint-inclusive rectangle for framing and display.
    var detectorBox:CGRect? = nil
    static func detect(_ handler:VNImageRequestHandler, mirrored:(() -> VNImageRequestHandler)? = nil,
                       previous:PetDetection? = nil) -> [PetDetection] {
        func recognize(_ input:VNImageRequestHandler,flipped:Bool,area:CGRect) -> [PetDetection] {
            let request = VNRecognizeAnimalsRequest()
            request.regionOfInterest = area
            do {try input.perform([request])} catch {return []}
            return (request.results ?? []).compactMap { observation -> PetDetection? in
                guard let label = observation.labels.first,label.confidence >= 0.4 else {return nil}
                let b = observation.boundingBox
                return PetDetection(species:label.identifier.lowercased(),
                    box:CGRect(x:flipped ? 1-b.maxX:b.minX,y:1-b.maxY,width:b.width,height:b.height))
            }.sorted {$0.box.width*$0.box.height > $1.box.width*$1.box.height}
        }
        let full = Framing.full.rect
        var detections = recognize(handler,flipped:false,area:full)
        // Retry only missed frames. All later requests use the original orientation.
        if detections.isEmpty,let mirrored {
            detections = recognize(mirrored(),flipped:true,area:full)
            if detections.isEmpty {
                detections = recognize(handler,flipped:false,area:full.insetBy(dx:0.075,dy:0.075))
            }
        }
        if detections.count == 1,let pet = detections.first {
            let classify = VNClassifyImageRequest()
            // VN request regions use a bottom-left origin.
            let region = CGRect(x:pet.box.minX,y:1-pet.box.maxY,width:pet.box.width,height:pet.box.height)
            classify.regionOfInterest = region.insetBy(dx:-0.03,dy:-0.03).intersection(full)
            try? handler.perform([classify])
            func confidence(_ name:String) -> Float {
                classify.results?.first{$0.identifier == name}?.confidence ?? 0
            }
            let alternative = pet.species == "cat" ? "dog":"cat"
            let other = confidence(alternative), own = confidence(pet.species)
            let overlap = previous.map{$0.box.intersection(pet.box)} ?? .null
            let continuous = previous?.species == alternative && !overlap.isNull &&
                overlap.width*overlap.height > pet.box.width*pet.box.height*0.55
            // A recent overlapping observation can resolve a close call, but
            // cannot create a box or replace a consistent species classification.
            if (other > 0.1 && other > own*4) || (continuous && other > 0.015 && other > own*1.2) {
                detections[0] = PetDetection(species:alternative,box:pet.box)
            }
        }
        guard !detections.isEmpty else {return []}
        // Object detection often stops at the rump. Use observed joints only,
        // never the desired framing, to recover a visible tail.
        let pose = VNDetectAnimalBodyPoseRequest()
        do {try handler.perform([pose])} catch {return detections}
        var tails = [Int:[[CGPoint]]]()
        var outlines = [Int:[[CGPoint]]]()
        for animal in pose.results ?? [] {
            guard let joints = try? animal.recognizedPoints(.all) else {continue}
            typealias Joint = VNAnimalBodyPoseObservation.JointName
            func point(_ key:Joint) -> CGPoint? {
                guard let joint = joints[key],joint.confidence >= 0.55 else {return nil}
                return CGPoint(x:joint.location.x,y:1-joint.location.y)
            }
            // Require a unique match on the head before extending a detector box.
            let head = [Joint.nose,.leftEye,.rightEye].compactMap(point)
            let matches = detections.indices.filter { i in
                head.filter { detections[i].box.contains($0) }.count >= 2
            }
            if matches.count == 1,let i = matches.first {
                let b = detections[i].box
                let reach = max(b.width,b.height)*0.36
                let tips:[Joint] = [.leftFrontPaw,.rightFrontPaw,.leftBackPaw,.rightBackPaw,.leftEarTop,.rightEarTop]
                let visible = tips.compactMap(point).filter { tip in
                    b.insetBy(dx:-reach,dy:-reach).contains(tip) &&
                    !detections.indices.contains { $0 != i && detections[$0].box.contains(tip) }
                }
                outlines[i,default:[]].append(visible)
            }
            let keys:[VNAnimalBodyPoseObservation.JointName] = [.tailBottom,.tailMiddle,.tailTop]
            let points = keys.compactMap { key -> CGPoint? in
                guard let joint = joints[key],joint.confidence >= 0.4 else {return nil}
                return CGPoint(x:joint.location.x,y:1-joint.location.y)
            }
            guard points.count == 3 else {continue}
            let owners = detections.indices.filter {
                detections[$0].box.insetBy(dx:-0.02,dy:-0.02).contains(points[0])
            }
            if owners.count == 1 {tails[owners[0],default:[]].append(points)}
        }
        return detections.enumerated().map { index,pet in
            var refined = pet
            if let candidates = tails[index],candidates.count == 1,let points = candidates.first {
                refined = pet.includingTail(points)
            }
            if let sets = outlines[index],sets.count == 1,let tips = sets.first {
                let pad = max(pet.box.width,pet.box.height)*0.035
                let b = tips.reduce(refined.box) { r,p in
                    r.union(CGRect(x:p.x-pad,y:p.y-pad,width:2*pad,height:2*pad))
                }
                refined = PetDetection(species:pet.species,box:b.intersection(Framing.full.rect),detectorBox:pet.box)
            }
            return refined
        }
    }
    func includingTail(_ points:[CGPoint]) -> PetDetection {
        let span = max(box.width,box.height)
        guard points.count == 3,box.insetBy(dx:-0.02,dy:-0.02).contains(points[0]),
              zip(points,points.dropFirst()).allSatisfy({ a,b in hypot(a.x-b.x,a.y-b.y) <= span*0.85 })
        else {return self}
        let pad = span*0.045
        let extended = points.reduce(box) { rect,p in
            rect.union(CGRect(x:p.x-pad,y:p.y-pad,width:2*pad,height:2*pad))
        }.intersection(CGRect(x:0,y:0,width:1,height:1))
        return PetDetection(species:species,box:extended,detectorBox:detectorBox ?? box)
    }
}

// Freeze the identity and the normalized source rectangle before a lens change.
// Saliency may nominate a region but never supplies a live tracking rectangle.
struct LocalScene {
    struct Feature {
        let kind:PhotoPlan.Kind
        let box:CGRect
        let label:String
        var species:String? = nil
        var trackingRegion:CGRect? = nil
    }
    let primary:Feature
    let background:[Feature]
    // Preview and planning must agree even when Vision changes detection order.
    static func choose(_ candidates:[Feature],tap:CGPoint?) -> Feature? {
        let valid = candidates.filter { !$0.box.isEmpty && Framing.full.rect.contains($0.box) }
        if let tap {
            let direct = valid.filter { $0.box.contains(tap) }
            let hits = direct.isEmpty ? valid.filter { $0.box.insetBy(dx:-0.015,dy:-0.015).contains(tap) } : direct
            // Keep a face attached to its body for full-length framing.
            let eligible = hits.filter { f in
                f.kind != .face || !hits.contains { $0.kind == .person &&
                    $0.box.contains(CGPoint(x:f.box.midX,y:f.box.midY)) }
            }
            return eligible.min { $0.box.width*$0.box.height < $1.box.width*$1.box.height }
        }
        func weight(_ f:Feature) -> CGFloat {
            let b = f.box
            let center = 1 - hypot(b.midX-0.5,b.midY-0.5)
            return sqrt(b.width*b.height)*(0.5+center)*(f.kind == .person ? 1.15:1)
        }
        return valid.max { weight($0) < weight($1) }
    }
    static func select(reference:Scout,faces:[CGRect],bodies:[CGRect],pets:[PetDetection],
                       salient:[CGRect],tap:CGPoint?,locked:Feature? = nil) -> LocalScene? {
        var candidates = bodies.map{Feature(kind:.person,box:$0,label:"人物")}
        candidates += pets.map{Feature(kind:.animal,box:$0.box,label:$0.species == "cat" ? "猫":"狗",species:$0.species)}
        candidates += faces.map{Feature(kind:.face,box:$0,label:"人脸")}
        var chosen:Feature?
        if let locked {chosen = locked; candidates.insert(locked,at:0)}
        else {chosen = choose(candidates,tap:tap)}
        let other = salient.filter{!$0.isEmpty && !$0.isNull}
        var patches = [Feature]()
        func add(_ center:CGPoint,label:String) {
            let r = CGRect(x:min(0.82,max(0.02,center.x-0.08)),
                           y:min(0.86,max(0.02,center.y-0.06)),width:0.16,height:0.12)
            guard !patches.contains(where:{$0.box.intersects(r)}),
                  !candidates.contains(where:{$0.box.intersects(r)}),
                  let patch = Patch(reference.luma,r),
                  patch.locate(reference.luma,near:r,previous:nil) != nil else {return}
            patches.append(Feature(kind:.region,box:r,label:label))
        }
        if let tap,chosen == nil {
            add(tap,label:"点选区域")
            guard !patches.isEmpty else {return nil}
            chosen = patches.removeFirst()
        }
        for b in other {add(CGPoint(x:b.midX,y:b.midY),label:"景物")}
        for y:CGFloat in [0.33,0.55,0.72] {
            for x:CGFloat in [0.33,0.67,0.5] {add(CGPoint(x:x,y:y),label:"景物")}
        }
        if chosen == nil && !patches.isEmpty {chosen = patches.removeFirst()}
        guard let main = chosen else {return nil}
        let support = patches.filter{!$0.box.intersects(main.box)}
        return LocalScene(primary:main,background:support)
    }

    func plan(_ frame:Framing,score:Float,view:LocalView? = nil) -> PhotoPlan? {
        let r = frame.rect
        guard Framing.full.rect.contains(r),view == nil || view?.framing.rect == r else {return nil}
        func anchor(_ f:Feature,_ key:String,required:Bool) -> PhotoPlan.Anchor? {
            let b = f.box
            let t:CGRect
            if let view {
                guard view.contains(b),let projected=view.project(b) else {return nil}
                t=projected
            } else {
                guard r.contains(b) else {return nil}
                t=CGRect(x:(b.minX-r.minX)/r.width,y:(b.minY-r.minY)/r.height,width:b.width/r.width,height:b.height/r.height)
            }
            return PhotoPlan.Anchor(id:key,label:f.label,kind:f.kind,
                sourceBox:.init(x:b.minX,y:b.minY,width:b.width,height:b.height),
                target:.init(cx:t.midX,cy:t.midY,height:f.kind == .region ? nil:t.height),
                required:required,species:f.species,trackingRegion:f.trackingRegion)
        }
        guard let main=anchor(primary,"main",required:true) else {return nil}
        var anchors = [main]
        if let second = background.lazy.filter({r.insetBy(dx:0.01,dy:0.01).contains($0.box)})
            .compactMap({anchor($0,"background",required:false)}).first {
            // A texture sample is not an independent photographic subject.
            anchors.append(second)
        }
        let types = ["中心构图":"center","三分法":"thirds","留白构图":"negativeSpace","对角线构图":"diagonal",
                     "引导线":"leadingLines","对称构图":"symmetry","地平线":"horizon","层次构图":"layers"]
        var plan = PhotoPlan(id:UUID().uuidString,title:frame.title,composition:types[frame.title] ?? "other",
            reason:"保留主体与取景环境",score:min(100,max(0,Double(score+1)*50)),
            preview:.init(type:"crop",x:r.minX,y:r.minY,size:r.width),
            visual:.init(anchors:anchors,relations:[]),
            geometry:.init(pitch:nil,roll:.init(targetDeg:0,toleranceDeg:LocalView.rollTolerance),preferredZoom:nil),movement:nil)
        plan.localView=view
        return plan.valid(face:nil,body:nil) ? plan : nil
    }
}

// Shared by the view controller and real-photo replay. The score belongs to
// the actual candidate pixels; aliases for the same crop reuse its evaluation.
extension LocalScene {
    static let visibleCardCount = 3, maxRecommendations = 5
    struct Choice {
        let framing:Framing, score:Float, image:CGImage, plan:PhotoPlan
    }
    // Input is already ranked. Only the shortlist is capped; hidden candidates
    // are still available for review without repeating an aesthetics request.
    static func selectCards(_ ordered:[Choice],scout:Scout,tapped:Bool) -> [Choice] {
        let styleLimit = tapped ? 2 : 1
        func accepts(_ item:Choice,after shown:[Choice]) -> Bool {
            var same = 0
            for card in shown {
                if card.framing.similar(to:item.framing) {return false}
                if card.framing.title == item.framing.title {
                    same += 1
                    if same >= styleLimit {return false}
                }
            }
            return true
        }
        var best = [Choice]()
        func fill(to limit:Int) {
            for item in ordered {
                if best.count == limit {break}
                if accepts(item,after:best) {best.append(item)}
            }
        }
        if !tapped && scout.ultra {
            // Keep the existing main-lens preference on the first screen.
            fill(to:visibleCardCount)
            if let last=best.last,best.allSatisfy({scout.needsUltra($0.framing)}) {
                let keep=Array(best.prefix(visibleCardCount-1))
                if let main=ordered.first(where:{!scout.needsUltra($0.framing) &&
                    $0.score >= last.score-0.12 && accepts($0,after:keep)}) {best=keep+[main]}
            }
        }
        fill(to:maxRecommendations)
        return best
    }
    func ranked(snapshot:CGImage, ci:CIContext, grid:SceneGrid, body:CGRect?, marks:[CGRect],
                portrait:PortraitReading?, scout:Scout, tapped:Bool,
                inspectCandidates:(([Framing],[Choice])->Void)? = nil,
                canFrame:(Framing)->Bool) -> (best:[Choice], pool:[Choice]) {
        let input = CIImage(cgImage:snapshot)
        let b = primary.box
        let protectedBody=tapped ? (primary.kind == .person ? b:nil):body
        var proposals = Framing.candidates(subject:b,face:primary.kind == .face,grid:grid,
            person:protectedBody,secondary:marks,
            mainSide:scout.ultra ? scout.mainSide:nil,portrait:portrait)
        if tapped {
            // Keep the source as a real competitor. A click near a frame edge
            // may not be able to reach a perfect third; still offer a centered
            // subject window constrained to the available image.
            proposals.insert(.full,at:0)
            for side:CGFloat in [0.86,0.73,0.64,0.5] {
                let y = min(1-side,max(0,b.midY-side/2))
                for anchor:CGFloat in [0.5,1/3,2/3] {
                    let x = min(1-side,max(0,b.midX-side*anchor))
                    proposals.append(Framing(title:"主体取景",rect:CGRect(x:x,y:y,width:side,height:side)))
                }
            }
        }
        var cache = [SIMD3<Double>:(CGImage,Float)](), scored = [Choice]()
        var base:Choice?
        for proposal in proposals {
            guard let view=LocalView(proposal,scout:scout) else {continue}
            let f=view.framing
            guard canFrame(f),view.contains(b),let projected=view.project(b) else {continue}
            if let protected=protectedBody,!view.contains(protected) {continue}
            if tapped && f.rect != Framing.full.rect {
                // Leave space even when the detector box just misses feet or a
                // tail. At the input boundary keep as much room as exists.
                let room = max(0.04*f.rect.width,(primary.kind == .animal ? 0.12:0.07)*max(b.width,b.height))
                let safe = b.insetBy(dx:-room,dy:-room).intersection(Framing.full.rect)
                guard view.contains(safe) else {continue}
            }
            autoreleasepool {
                let r=f.rect,key=SIMD3(Double(r.midX),Double(r.midY),Double(r.width))
                if cache[key] == nil {
                    guard let cg=view.render(input,using:ci) else {return}
                    let request = VNCalculateImageAestheticsScoresRequest()
                    try? VNImageRequestHandler(cgImage:cg,options:[:]).perform([request])
                    guard let v = request.results?.first?.overallScore,v.isFinite else {return}
                    cache[key] = (cg,v)
                }
                guard let (cg,v)=cache[key],var p=plan(f,score:v,view:view) else {return}
                if f.title=="三分法",let portrait,portrait.projected(in:view)?.accepts(Framing.full.rect) != true {return}
                if p.composition=="leadingLines" {
                    guard let line=SceneGrid(snapshot:cg).leadingSegment(in:Framing.full.rect,target:CGPoint(x:projected.midX,y:projected.midY)) else {return}
                    p.localLeadingLine=line
                }
                let choice=Choice(framing:f,score:v,image:cg,plan:p)
                scored.append(choice)
                // Even after leveling narrows the original field, compare against
                // its real pixels when deciding whether the tapped subject gains from zoom.
                if proposal.rect == Framing.full.rect,base == nil {base=choice}
            }
        }
        var ordered = scored.sorted{$0.score > $1.score}
        if tapped,let base {
            // 0.02 is the raw Vision delta used in the discovery benchmark.
            // Use it as a tie band, not as a predicted human rating.
            if max(b.width,b.height) < 1.0/3 {
                // A wide background can score well while the tapped subject is
                // barely visible. Give a modest preference per stop of zoom, and
                // don't reward placing it beyond the outside thirds. UI scores
                // remain unmodified Vision scores.
                func preference(_ c:Choice) -> CGFloat {
                    let r = c.framing.rect
                    let target=c.plan.visual.anchors[0].target,x=target.cx,y=target.cy
                    let outside = max(0,1.0/3-min(x,1-x),1.0/3-min(y,1-y))
                    return CGFloat(c.score)+0.12*log2(1/r.width)-outside*0.4
                }
                ordered.sort{preference($0)>preference($1)}
            } else if max(b.width,b.height)>0.75,let high = ordered.first?.score,high-base.score < 0.02 {
                ordered.insert(base,at:0)
            }
        }
        let best = Self.selectCards(ordered,scout:scout,tapped:tapped)
        var pool = best
        for item in ordered where pool.count < 6 && !pool.contains(where:{$0.framing.similar(to:item.framing)}) {
            pool.append(item)
        }
        inspectCandidates?(proposals,ordered)
        return (best,pool)
    }
}

// A measured subject in the optical coordinates of a specific camera frame.
struct SubjectSeed {
    typealias Feature = LocalScene.Feature
    let feature:Feature
    let scout:Scout
    var userSelected = false

    func prediction(in frame:Scout) -> CGRect? {
        ShotPlan(scout:scout,frame:.full,subject:nil,face:false,liveSpan:frame.span)
            .projected(feature.box,pose:frame.pose)
    }

    fileprivate static func nearby(_ b:CGRect,_ r:CGRect)->Bool {
        min(b.height,r.height)>max(b.height,r.height)*0.55 &&
        min(b.width,r.width)>max(b.width,r.width)*0.5 &&
        hypot(b.midX-r.midX,b.midY-r.midY)<min(0.17,max(0.06,r.height*0.55))
    }
    fileprivate static func searchWindow(around p:CGPoint,expected:CGRect?)->CGRect {
        let side=min(1,max(0.32,expected.map{max($0.width,$0.height)*2.3} ?? 0.5))
        guard side<0.96 else {return Framing.full.rect}
        return CGRect(x:max(0,min(1-side,p.x-side/2)),y:max(0,min(1-side,p.y-side/2)),width:side,height:side)
    }
    fileprivate static func foregroundBoxes(_ image:CIImage,in area:CGRect,tap:CGPoint?=nil)->[CGRect] {
        let crop=image.cropped(to:Framing(title:"",rect:area).photoRect(image.extent))
        let local=crop.transformed(by:.init(translationX:-crop.extent.minX,y:-crop.extent.minY))
        let request=VNGenerateForegroundInstanceMaskRequest()
        do {try VNImageRequestHandler(ciImage:local,orientation:.up).perform([request])} catch {return []}
        guard let mask=request.results?.first?.instanceMask else {return []}
        return rectangles(mask,in:area,tap:tap)
    }

    func follow(in frame:Scout,candidates:[Feature]) -> Feature? {
        guard let r = prediction(in:frame) else {return nil}
        let matches=candidates.filter{$0.kind==feature.kind && $0.species==feature.species && Self.nearby($0.box,r)}
        if matches.count == 1 {
            var hit = matches[0]
            hit.trackingRegion = feature.trackingRegion
            return hit
        }
        if feature.kind == .person && matches.count>1 {
            func iou(_ f:Feature) -> CGFloat {
                let i = f.box.intersection(r),v = i.isNull ? 0:i.width*i.height
                return v/(f.box.width*f.box.height+r.width*r.height-v)
            }
            let byOverlap = matches.sorted{ iou($0)>iou($1) }
            if iou(byOverlap[0])>0.60 && iou(byOverlap[0])-iou(byOverlap[1])>0.20 {return byOverlap[0]}
        }
        guard feature.kind == .object || feature.kind == .region,
              let b = Patch(scout.luma,feature.box,region:feature.trackingRegion)?.locate(frame.luma,near:r,previous:nil)
        else {return nil}
        return Feature(kind:feature.kind,box:b,label:feature.label,trackingRegion:feature.trackingRegion)
    }

    static func detect(_ image:CIImage,frame:Scout,faces:[CGRect],bodies:[CGRect],pets:[PetDetection],
                       tap:CGPoint?,prior:SubjectSeed?) -> Feature? {
        let humans = bodies.map {Feature(kind:.person,box:$0,label:"人物")}
        let animals = pets.map {Feature(kind:.animal,box:$0.box,label:$0.species == "cat" ? "猫":"狗",species:$0.species)}
        let portraits = faces.map {Feature(kind:.face,box:$0,label:"人脸")}
        let known = humans + animals + portraits
        if let prior,prior.feature.kind != .object && prior.feature.kind != .region {
            var match = prior.follow(in:frame,candidates:known)
            if match == nil,prior.userSelected,prior.feature.kind == .person,let r = prior.prediction(in:frame),r.height < 0.16 {
                let local = HumanDetection.focused(image,near:CGPoint(x:r.midX,y:r.midY),following:true)
                match = prior.follow(in:frame,candidates:local.map{Feature(kind:.person,box:$0,label:"人物")})
            }
            guard let hit = match else {return nil}
            if prior.userSelected,hit.kind == .person,bodies.count > 1 {
                return personOutline(image,hit:hit,tap:CGPoint(x:hit.box.midX,y:hit.box.midY),others:bodies)
            }
            return hit
        }
        if prior == nil,let hit = LocalScene.choose(known,tap:tap) {
            if let tap,hit.kind == .person,bodies.count>1 {
                return personOutline(image,hit:hit,tap:tap,others:bodies)
            }
            return hit
        }
        let expected = prior?.prediction(in:frame)
        let aim = tap ?? expected.map{CGPoint(x:$0.midX,y:$0.midY)}
        var areas = [Framing.full.rect]
        if aim == nil && prior == nil {areas.append(CGRect(x:0.25,y:0.25,width:0.5,height:0.5))}
        if let aim {
            let window=Self.searchWindow(around:aim,expected:expected)
            if window != Framing.full.rect {
                if prior != nil {areas.insert(window,at:0)} else {areas.append(window)}
            }
        }
        for area in areas {
            let objects = Self.foregroundBoxes(image,in:area,tap:tap).filter { b in
                guard b.width >= 0.04,b.height >= 0.03,b.width*b.height < 0.68,
                      Patch(frame.luma,b) != nil else {return false}
                if let aim {return b.insetBy(dx:-0.012,dy:-0.012).contains(aim)}
                return true
            }.map{Feature(kind:.object,box:$0,label:"主体")}
            if let prior {
                if !objects.isEmpty,let hit = prior.follow(in:frame,candidates:objects) {
                    // A merged instance on the planning frame must not undo a
                    // tighter tap. Check its original pixels before accepting growth.
                    if let expected,hit.box.width*hit.box.height > expected.width*expected.height*1.20,
                       hit.box.insetBy(dx:-0.025,dy:-0.025).contains(expected),
                       let matched = prior.follow(in:frame,candidates:[]) {return matched}
                    return hit
                }
            } else if let best = objects.max(by:{$0.box.width*$0.box.height < $1.box.width*$1.box.height}) {
                // Large merged masks can include the hands and clothes holding an object.
                // Accept only a smaller, textured region supported by the user's tap.
                if let tap, area.width == 1, best.box.width*best.box.height > 0.55,
                   let detail = detailAtTap(image,tap:tap,frame:frame,inside:best.box) {
                    return detail
                }
                // A full-view mask can merge a central object with a neighbor
                // touching a single image edge. Accept a tighter instance only
                // if it survives a second view without touching that view's border.
                let b = best.box
                let edges = [b.minX<0.01,b.maxX>0.99,b.minY<0.01,b.maxY>0.99].filter{$0}.count
                if let tap,area == Framing.full.rect,edges == 1,max(b.width,b.height)>0.5 {
                    let side:CGFloat = 0.86
                    let roi = CGRect(x:max(0,min(1-side,tap.x-side/2)),y:max(0,min(1-side,tap.y-side/2)),width:side,height:side)
                    let part = image.cropped(to:Framing(title:"",rect:roi).photoRect(image.extent))
                    let req = VNGenerateForegroundInstanceMaskRequest()
                    let local = part.transformed(by:CGAffineTransform(translationX:-part.extent.minX,y:-part.extent.minY))
                    try? VNImageRequestHandler(ciImage:local,orientation:.up).perform([req])
                    if let m = req.results?.first?.instanceMask,let r = rectangles(m,in:roi,tap:tap).first,
                       b.insetBy(dx:-0.02,dy:-0.02).contains(r),r.contains(tap),
                       r.width*r.height > 0.5*b.width*b.height,Patch(frame.luma,r) != nil {
                        return Feature(kind:.object,box:r,label:"主体")
                    }
                }
                return best
            }
        }
        if prior == nil,let tap {
            let people = HumanDetection.focused(image,near:tap).filter{$0.contains(tap)}
            if people.count == 1 {return Feature(kind:.person,box:people[0],label:"人物")}
            if let hit = corroboratedObject(image,frame:frame,tap:tap) {return hit}
        }
        return prior?.follow(in:frame,candidates:[])
    }

    // Cluttered scenes can have no foreground instance. Don't turn a tap into
    // a fixed-size texture patch: require two independently evaluated windows
    // to agree on an object, then validate that its appearance is trackable.
    private static func corroboratedObject(_ image:CIImage,frame:Scout,tap:CGPoint) -> Feature? {
        var previous = [(box:CGRect,whole:Bool)]()
        for side:CGFloat in [0.50,0.40,0.32] {
            let roi = CGRect(x:min(1-side,max(0,tap.x-side/2)),y:min(1-side,max(0,tap.y-side/2)),width:side,height:side)
            let crop = image.cropped(to:Framing(title:"",rect:roi).photoRect(image.extent))
            let request = VNGenerateObjectnessBasedSaliencyImageRequest()
            let local = crop.transformed(by:CGAffineTransform(translationX:-crop.extent.minX,y:-crop.extent.minY))
            try? VNImageRequestHandler(ciImage:local,orientation:.up).perform([request])
            let boxes = (request.results?.first?.salientObjects ?? []).compactMap { o -> (box:CGRect,whole:Bool)? in
                let b = o.boundingBox
                let whole = b.minX>0.01 && b.minY>0.01 && b.maxX<0.99 && b.maxY<0.99
                let r = CGRect(x:roi.minX+b.minX*side,y:roi.minY+(1-b.maxY)*side,width:b.width*side,height:b.height*side)
                return r.insetBy(dx:r.width*0.06,dy:r.height*0.06).contains(tap) ? (r,whole):nil
            }
            var matched = [CGRect]()
            for a in previous {for b in boxes where a.whole || b.whole {
                let i = areaOfOverlap(a.box,b.box)
                if i/(a.box.width*a.box.height+b.box.width*b.box.height-i)>=0.55 {
                    let visible = b.whole ? b.box:a.box
                    if !matched.contains(visible) {matched.append(visible)}
                }
            }}
            if matched.count == 1,let b = matched.first,let patch = Patch(frame.luma,b),
               patch.locate(frame.luma,near:b,previous:nil) != nil {
                // Saliency often isolates the most conspicuous part (a hull or
                // a roof). Prefer the enclosing instance at the tapped pixel
                // when it ends inside the crop and agrees with the salient core.
                for side:CGFloat in [0.72,0.36] {
                    let roi = CGRect(x:min(1-side,max(0,tap.x-side/2)),y:min(1-side,max(0,tap.y-side/2)),width:side,height:side)
                    let crop = image.cropped(to:Framing(title:"",rect:roi).photoRect(image.extent))
                    let req = VNGenerateForegroundInstanceMaskRequest()
                    try? VNImageRequestHandler(ciImage:crop.transformed(by:.init(translationX:-crop.extent.minX,y:-crop.extent.minY))).perform([req])
                    if let mask = req.results?.first?.instanceMask,let outline = rectangles(mask,in:roi,tap:tap).first,
                       areaOfOverlap(b,outline) >= 0.80*b.width*b.height,
                       outline.width*outline.height > b.width*b.height,
                       outline.width*outline.height <= 5*b.width*b.height {
                        let core = b.intersection(outline)
                        let unit = CGRect(x:(core.minX-outline.minX)/outline.width,y:(core.minY-outline.minY)/outline.height,
                                          width:core.width/outline.width,height:core.height/outline.height)
                        if let p = Patch(frame.luma,outline,region:unit),p.locate(frame.luma,near:outline,previous:nil) != nil {
                            return Feature(kind:.object,box:outline,label:"点选物体",trackingRegion:unit)
                        }
                    }
                }
                return Feature(kind:.object,box:b,label:"点选物体")
            }
            previous.append(contentsOf:boxes)
        }
        // A cup in front of a bottle may split differently on every crop.
        // Accept the common visible extent only if both an actual instance at
        // the tapped pixel and an objectness observation support it.
        if !previous.isEmpty {
            let side:CGFloat = 0.64
            let roi = CGRect(x:min(1-side,max(0,tap.x-side/2)),y:min(1-side,max(0,tap.y-side/2)),width:side,height:side)
            let crop = image.cropped(to:Framing(title:"",rect:roi).photoRect(image.extent))
            let req = VNGenerateForegroundInstanceMaskRequest()
            try? VNImageRequestHandler(ciImage:crop.transformed(by:CGAffineTransform(translationX:-crop.extent.minX,y:-crop.extent.minY))).perform([req])
            if let mask = req.results?.first?.instanceMask,let fg = rectangles(mask,in:roi,tap:tap).first {
                func agreement(_ b:CGRect) -> CGFloat {
                    let i = areaOfOverlap(b,fg)
                    return i/(b.width*b.height+fg.width*fg.height-i)
                }
                if let best = previous.max(by:{agreement($0.box)<agreement($1.box)}),agreement(best.box)>=0.55 {
                    // A clipped observation may confirm the instance, but
                    // its artificial ROI edge must never trim the output.
                    let r = best.whole ? fg.intersection(best.box):fg
                    if r.contains(tap),let p = Patch(frame.luma,r),p.locate(frame.luma,near:r,previous:nil) != nil {
                        return Feature(kind:.object,box:r,label:"点选物体")
                    }
                }
            }
        }
        return nil
    }

    // An adjacent person can share the foreground instance. Extend one edge
    // at a time, only where the mask ends inside the ROI (or at the real image
    // edge) and the added strip does not intersect another person's detector.
    private static func personOutline(_ image:CIImage,hit:Feature,tap:CGPoint,others:[CGRect]) -> Feature {
        let b = hit.box, roi = b.insetBy(dx:-0.25*b.width,dy:-0.10*b.height).intersection(Framing.full.rect)
        let crop = image.cropped(to:Framing(title:"",rect:roi).photoRect(image.extent))
        let req = VNGenerateForegroundInstanceMaskRequest()
        try? VNImageRequestHandler(ciImage:crop.transformed(by:CGAffineTransform(translationX:-crop.extent.minX,y:-crop.extent.minY))).perform([req])
        guard let mask = req.results?.first?.instanceMask,let outline = rectangles(mask,in:roi,tap:tap,allowClipped:true).first,
              outline.contains(tap),areaOfOverlap(outline,b) >= b.width*b.height*0.75 else {return hit}
        let neighbors = others.filter{$0 != b}
        var result = b
        for edge in [CGRect(x:outline.minX,y:b.minY,width:max(0,b.minX-outline.minX),height:b.height),
                     CGRect(x:b.maxX,y:b.minY,width:max(0,outline.maxX-b.maxX),height:b.height),
                     CGRect(x:b.minX,y:outline.minY,width:b.width,height:max(0,b.minY-outline.minY)),
                     CGRect(x:b.minX,y:b.maxY,width:b.width,height:max(0,outline.maxY-b.maxY))] where !edge.isEmpty {
            let clipped = (roi.minX>0 && edge.minX<=roi.minX+0.002) || (roi.maxX<1 && edge.maxX>=roi.maxX-0.002)
                || (roi.minY>0 && edge.minY<=roi.minY+0.002) || (roi.maxY<1 && edge.maxY>=roi.maxY-0.002)
            if !clipped && !neighbors.contains(where:{areaOfOverlap($0,edge)>0}) {result = result.union(edge)}
        }
        return Feature(kind:.person,box:result,label:hit.label)
    }
    private static func areaOfOverlap(_ a:CGRect,_ b:CGRect) -> CGFloat {
        let i = a.intersection(b)
        return i.isNull ? 0:i.width*i.height
    }
    private static func detailAtTap(_ image:CIImage,tap:CGPoint,frame:Scout,inside mask:CGRect) -> Feature? {
        let roi = CGRect(x:min(0.3,max(0,tap.x-0.35)),y:min(0.3,max(0,tap.y-0.35)),width:0.7,height:0.7)
        let crop = image.cropped(to:Framing(title:"",rect:roi).photoRect(image.extent))
        let local = crop.transformed(by:CGAffineTransform(translationX:-crop.extent.minX,y:-crop.extent.minY))
        let req = VNGenerateAttentionBasedSaliencyImageRequest()
        do {try VNImageRequestHandler(ciImage:local).perform([req])} catch {return nil}
        for item in req.results?.first?.salientObjects ?? [] {
            let b = item.boundingBox
            guard b.minX > 0.02,b.minY > 0.02,b.maxX < 0.98,b.maxY < 0.98 else {continue}
            let box = CGRect(x:roi.minX+b.minX*roi.width,y:roi.minY+(1-b.maxY)*roi.height,
                             width:b.width*roi.width,height:b.height*roi.height)
            let overlap = mask.intersection(box)
            guard box.contains(tap),box.width*box.height < 0.35,
                  overlap.width*overlap.height > box.width*box.height*0.75,
                  Patch(frame.luma,box) != nil else {continue}
            return Feature(kind:.object,box:box,label:"点选区域")
        }
        return nil
    }

    private static func rectangles(_ mask:CVPixelBuffer,in area:CGRect,tap:CGPoint?,allowClipped:Bool = false) -> [CGRect] {
        guard CVPixelBufferGetPixelFormatType(mask) == kCVPixelFormatType_OneComponent8,
              CVPixelBufferLockBaseAddress(mask,.readOnly) == kCVReturnSuccess else {return []}
        defer {CVPixelBufferUnlockBaseAddress(mask,.readOnly)}
        guard let data = CVPixelBufferGetBaseAddress(mask)?.assumingMemoryBound(to:UInt8.self) else {return []}
        let w = CVPixelBufferGetWidth(mask),h = CVPixelBufferGetHeight(mask),row = CVPixelBufferGetBytesPerRow(mask)
        // A bounding box can enclose pixels belonging to a different instance.
        // Resolve a manual tap on the original mask before reducing it to boxes.
        var selected:Int?
        if let tap {
            let x = Int((tap.x-area.minX)/area.width*CGFloat(w))
            let y = Int((tap.y-area.minY)/area.height*CGFloat(h))
            guard (0..<w).contains(x),(0..<h).contains(y) else {return []}
            selected = Int(data[y*row+x])
            if selected == 0 {return []}
        }
        var bounds = Array(repeating:CGRect.null,count:256)
        for y in stride(from:0,to:h,by:2) {
            for x in stride(from:0,to:w,by:2) {
                let id = Int(data[y*row+x])
                if id != 0 && (selected == nil || selected == id) {bounds[id] = bounds[id].union(CGRect(x:x,y:y,width:2,height:2))}
            }
        }
        return bounds.compactMap { r in
            guard !r.isNull else {return nil}
            if !allowClipped && area.width < 1 && (r.minX <= 2 || r.minY <= 2 || r.maxX >= CGFloat(w-2) || r.maxY >= CGFloat(h-2)) {return nil}
            return CGRect(x:area.minX+r.minX/CGFloat(w)*area.width,y:area.minY+r.minY/CGFloat(h)*area.height,
                          width:r.width/CGFloat(w)*area.width,height:r.height/CGFloat(h)*area.height).intersection(Framing.full.rect)
        }
    }
}

extension PhotoPlan {
    func locking(_ subject:LocalScene.Feature) -> PhotoPlan? {
        guard let first = visual.anchors.first else {return nil}
        let b = subject.box,r = first.sourceBox.rect,overlap = r.intersection(b)
        guard !overlap.isNull,overlap.width*overlap.height >= 0.35*max(b.width*b.height,r.width*r.height),
              framing.rect.contains(b) else {return nil}
        var target = first.target
        if preview.type == "crop" {
            let crop = framing.rect
            target = Target(cx:(b.midX-crop.minX)/crop.width,cy:(b.midY-crop.minY)/crop.height,height:b.height/crop.height)
        }
        let locked = Anchor(id:first.id,label:first.label,kind:subject.kind,
            sourceBox:Region(x:b.minX,y:b.minY,width:b.width,height:b.height),
            target:target,required:true,species:subject.species,trackingRegion:subject.trackingRegion)
        let result = PhotoPlan(id:id,title:title,composition:composition,reason:reason,score:score,
            preview:preview,visual:Visual(anchors:[locked]+visual.anchors.dropFirst(),relations:visual.relations),
            geometry:geometry,movement:movement)
        return result.valid(face:nil,body:nil) ? result : nil
    }
}

// Upright, normalized image coordinates. Never substitute a bystander's eyes.
struct PortraitReading {
    enum Style:String {case close = "特写", half = "半身", full = "全身", travel = "人景"}
    let box:CGRect
    let isFace:Bool
    var face:CGRect?
    var eyes:CGPoint?
    var shoulders:CGPoint?
    var feetY:CGFloat?

    func projected(in view:LocalView)->Self? {
        guard let b=view.project(box) else {return nil}
        return Self(box:b,isFace:isFace,face:face.flatMap{view.project($0)},eyes:eyes.flatMap{view.project($0)},
                    shoulders:shoulders.flatMap{view.project($0)},feetY:feetY.flatMap{view.project(CGPoint(x:box.midX,y:$0))?.y})
    }

    var upper:Bool {
        if isFace {return true}
        if feetY != nil {return false}
        return (face?.height ?? 0) >= 0.22*box.height || box.maxY >= 0.978
    }
    func style(_ side:CGFloat) -> Style {
        if upper {return (face?.height ?? (isFace ? box.height:0))/side >= 0.32 ? .close:.half}
        return box.height/side <= 0.60 ? .travel:.full
    }
    func axis(_ style:Style) -> CGFloat {
        if style == .close {return eyes?.x ?? face?.midX ?? box.midX}
        return shoulders?.x ?? box.midX
    }
    func accepts(_ crop:CGRect) -> Bool {
        guard crop.contains(box),crop.width > 0 else {return false}
        let kind = style(crop.height)
        let x = (axis(kind)-crop.minX)/crop.width
        guard abs(min(x,1-x)-1.0/3) <= 0.035,
              (box.minY-crop.minY)/crop.height >= 0.03 else {return false}
        if upper {
            guard let eyes else {return false}
            return abs((eyes.y-crop.minY)/crop.height-1.0/3) <= 0.035
        }
        let bottom = (max(box.maxY,feetY ?? 0)-crop.minY)/crop.height
        return bottom <= 0.97 && (kind != .travel || (box.midY-crop.minY)/crop.height >= 0.43)
    }
    func windows(side:CGFloat) -> [CGRect] {
        let kind = style(side)
        let y:CGFloat
        if upper {
            guard let eyes else {return []}
            y = eyes.y-side/3
        } else {
            y = max(box.maxY,feetY ?? 0)-side*(kind == .travel ? 0.87:0.94)
        }
        return [CGFloat(1)/3,CGFloat(2)/3].map { third in
            CGRect(x:min(1-side,max(0,axis(kind)-side*third)),
                   y:min(1-side,max(0,y)),width:side,height:side)
        }.filter(accepts)
    }

    static func measure(_ handler:VNImageRequestHandler,box:CGRect,isFace:Bool) -> Self {
        let landmarks = VNDetectFaceLandmarksRequest()
        let pose = VNDetectHumanBodyPoseRequest()
        try? handler.perform([landmarks])
        if !isFace {try? handler.perform([pose])}
        var reading = Self(box:box,isFace:isFace)
        let candidates = (landmarks.results ?? []).filter { obs in
            let f = obs.boundingBox
            let x = f.midX, y = 1-f.midY
            return abs(x-box.midX) <= box.width*0.48 && y >= box.minY &&
                y <= box.minY + box.height*(isFace ? 0.85:0.5)
        }
        if candidates.count == 1,let obs = candidates.first {
            let f = obs.boundingBox
            reading.face = CGRect(x:f.minX,y:1-f.maxY,width:f.width,height:f.height)
            func center(_ eye:VNFaceLandmarkRegion2D?) -> CGPoint? {
                guard let points = eye?.normalizedPoints,!points.isEmpty else {return nil}
                let n = CGFloat(points.count)
                let x = points.reduce(CGFloat.zero){$0+$1.x}/n
                let y = points.reduce(CGFloat.zero){$0+$1.y}/n
                return CGPoint(x:f.minX+x*f.width,y:1-(f.minY+y*f.height))
            }
            if let left = center(obs.landmarks?.leftEye),let right = center(obs.landmarks?.rightEye) {
                reading.eyes = CGPoint(x:(left.x+right.x)/2,y:(left.y+right.y)/2)
            }
        }
        if isFace {return reading}
        var bodies = [(CGPoint,CGFloat?)]()
        for observation in pose.results ?? [] {
            guard let joints = try? observation.recognizedPoints(.all) else {continue}
            func joint(_ name:VNHumanBodyPoseObservation.JointName) -> CGPoint? {
                guard let j = joints[name],j.confidence >= 0.4 else {return nil}
                let p = CGPoint(x:j.location.x,y:1-j.location.y)
                return box.insetBy(dx:-0.015,dy:-0.015).contains(p) ? p:nil
            }
            guard let l = joint(.leftShoulder),let r = joint(.rightShoulder) else {continue}
            let axis = CGPoint(x:(l.x+r.x)/2,y:(l.y+r.y)/2)
            guard box.contains(axis) else {continue}
            let ankles = [joint(.leftAnkle),joint(.rightAnkle)].compactMap{$0?.y}.filter{$0 > box.midY}
            bodies.append((axis,ankles.max()))
        }
        if bodies.count == 1 {reading.shoulders = bodies[0].0;reading.feetY = bodies[0].1}
        return reading
    }
}
