import Foundation
import Vision
import CoreImage

// Expected styles are used only by the report; ranking never sees them.
enum StyleStudy {
    struct Input:Decodable {let style,file,name,why:String;let tap:[CGFloat];let window:[CGFloat]?}
    static func run() throws {
        let inputs=try JSONDecoder().decode([Input].self,from:Data(contentsOf:URL(fileURLWithPath:"Tests/StyleStudy/cases.json")))
        var rows=[[String:Any]]()
        for c in inputs {
            try autoreleasepool {
                let original=try load(c.file)
                let w=c.window ?? [0,0,1], rect=CGRect(x:w[0],y:w[1],width:w[2],height:w[2])
                let px=rect.applying(.init(scaleX:CGFloat(original.width),y:CGFloat(original.height))).integral
                guard let image=original.cropping(to:px) else {throw CocoaError(.fileReadCorruptFile)}
                let src=try TapFrame(image)
                let k=480/src.image.extent.height
                let scaled=src.image.transformed(by:.init(scaleX:k,y:k))
                guard let small=ci.createCGImage(scaled,from:scaled.extent) else {throw CocoaError(.fileReadCorruptFile)}
                let stable=try TapFrame(small,bodyThreshold:0.55), req=VNGenerateObjectnessBasedSaliencyImageRequest()
                try stable.handler.perform([req])
                let marks=(req.results?.first?.salientObjects ?? []).map {a in let b=a.boundingBox;return CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)}
                var current=src.faces.reduce(CGRect.null){$0.union($1)}
                if current.isNull {
                    let attention=VNGenerateAttentionBasedSaliencyImageRequest()
                    try src.handler.perform([attention])
                    if let b=attention.results?.first?.salientObjects?.first?.boundingBox {
                        current=CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)
                    }
                }
                let sceneMarks=marks+(current.isNull ? []:[current])
                let lens=Scout.LensRange(span:src.scout.mainSpan,maximum:2)
                for tapped in [false,true] {
                    let p=CGPoint(x:(c.tap[0]-w[0])/w[2],y:(c.tap[1]-w[1])/w[2])
                    let prior=src.pick(tapped ? p:nil).map{SubjectSeed(feature:$0,scout:src.scout,userSelected:tapped)}
                    let previousPet=prior.flatMap {s -> PetDetection? in
                        guard s.feature.kind == .animal,let species=s.feature.species,let box=s.prediction(in:src.scout) else {return nil}
                        return PetDetection(species:species,box:box)
                    }
                    let pets=previousPet.map { PetDetection.detect(src.handler,mirrored:{VNImageRequestHandler(cgImage:image,orientation:.upMirrored)},previous:$0) } ?? src.pets
                    let lock=prior.flatMap{SubjectSeed.detect(src.image,frame:src.scout,faces:src.faces,bodies:stable.bodies,pets:pets,tap:nil,prior:$0)}
                    var row:[String:Any]=["file":c.file,"name":c.name,"style":c.style,"why":c.why,"window":w,"tap":c.tap,"mode":tapped ? "点选":"自动","generated":[],"eligible":[],"cards":[],"equalFrameRanks":[]]
                    guard (!tapped || lock != nil),let scene=LocalScene.select(reference:src.scout,faces:src.faces,bodies:stable.bodies,pets:pets,salient:sceneMarks,tap:nil,locked:lock) else {
                        row["status"]="无主体";rows.append(row);continue
                    }
                    let f=scene.primary,b=f.box
                    row["primary"]=[b.minX,b.minY,b.width,b.height];row["kind"]=f.kind.rawValue
                    let person=[PhotoPlan.Kind.face,.person].contains(f.kind) ? PortraitReading.measure(src.handler,box:b,isFace:f.kind == .face):nil
                    let body=stable.bodies.reduce(CGRect.null){$0.union($1)}
                    var eligible=[LocalScene.Choice]()
                    let best=scene.ranked(snapshot:small,ci:ci,grid:SceneGrid(snapshot:small),body:body.isNull ? nil:body,marks:marks,portrait:person,scout:src.levelScout,tapped:tapped,inspectCandidates:{raw,valid in
                        eligible=valid
                        row["generated"]=Set(raw.map(\.title)).sorted();row["eligible"]=Set(valid.map{$0.framing.title}).sorted()
                    },canFrame:{!src.scout.cropLenses($0,main:lens,wide:nil).isEmpty}).best
                    let targets=eligible.filter{$0.framing.title==c.style}.map{$0.framing.rect}
                    row["equalFrameRanks"]=best.indices.filter{targets.contains(best[$0].framing.rect) || (c.style=="原景" && best[$0].framing.rect == Framing.full.rect)}.map{$0+1}
                    row["cards"]=best.map {choice -> [String:Any] in
                        let r=choice.framing.rect
                        var card:[String:Any]=["title":choice.framing.title,"window":[r.minX,r.minY,r.width],"score":choice.score]
                        card["sourceCorners"]=choice.plan.localView?.sourceCorners.map{[$0.x,$0.y]}
                        if c.style=="黄金分割",let known=outdoorCases.first(where:{$0.file==c.file}) {
                            // Normalize the independent pre-existing subject box through the actual
                            // (pixel-rounded) input crop and the recommended window, after ranking.
                            let x=(known.expected.midX*CGFloat(original.width)-px.minX)/px.width
                            let y=(known.expected.midY*CGFloat(original.height)-px.minY)/px.height
                            if let p=choice.plan.localView?.project(CGPoint(x:x,y:y)) {card["knownCenter"]=[p.x,p.y]}
                        }
                        return card
                    }
                    row["status"]=best.isEmpty ? "无卡":"有卡";rows.append(row)
                }
            }
        }
        try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys]).write(to:URL(fileURLWithPath:CommandLine.arguments[2]),options:.atomic)
    }
}
