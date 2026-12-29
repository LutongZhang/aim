import Foundation
import CoreImage
import Vision

enum DiscoveryStudy {
    // Fixed before the first discovery call. Labels are read only by the judge.
    static let cases = [("31","Discovery/parking.jpg"),("32","Discovery/desk.jpg"),("33","Commons/0-6.jpg"),
                        ("34","Discovery/room.jpg"),("35","Discovery/market.jpg"),("36","Discovery/mall.jpg"),("37","blank")]
    static func run(_ flag:String)throws {
        let prepare=flag=="--discover-ai-prepare"
        guard prepare || flag=="--discover-ai-evaluate",CommandLine.arguments.count==3 else {throw CocoaError(.fileReadUnknown)}
        let dir=URL(fileURLWithPath:CommandLine.arguments[2],isDirectory:true)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let labels=try JSONSerialization.jsonObject(with:Data(contentsOf:URL(fileURLWithPath:"Tests/Discovery/cases.json"))) as! [[Any]]
        var output=[[String:Any]]()
        for (prefix,file) in cases {
            let row=try autoreleasepool {() throws -> [String:Any] in
                let image:CGImage
                if file=="blank" {
                    let plane=CIImage(color:CIColor(red:0.65,green:0.65,blue:0.65)).cropped(to:CGRect(x:0,y:0,width:400,height:500))
                    image=ci.createCGImage(plane,from:plane.extent)!
                } else {image=try load(file)}
                let obs=try TapFrame(image), req=VNGenerateObjectnessBasedSaliencyImageRequest()
                try? obs.handler.perform([req])
                let marks=(req.results?.first?.salientObjects ?? []).map{let b=$0.boundingBox;return CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)}
                let lens=Scout.LensRange(span:obs.scout.mainSpan,maximum:2)
                let frame=CompositionFrame(scout:obs.scout,main:lens,wide:lens,locked:nil,faces:obs.faces,bodies:obs.bodies,pets:obs.pets,marks:marks)
                var row:[String:Any]=["file":file,"prefix":prefix]
                try jpeg(image,dir.appendingPathComponent(prefix+"-source.jpg"))
                if prepare {try AIStudy.prepare(dir:dir,prefix:prefix,frame:frame,portrait:nil);return row}
                let meta=try JSONSerialization.jsonObject(with:Data(contentsOf:dir.appendingPathComponent(prefix+"-transport.json"))) as! [String:Any]
                row["transport"]=meta
                let wire=try Data(contentsOf:dir.appendingPathComponent(prefix+"-response.json"))
                let (data,error)=PhoneAI.decode(wire,status:meta["http"] as? Int ?? 0)
                guard let data else {row["error"]=error;return row}
                let raw=try JSONSerialization.jsonObject(with:data) as! [String:Any]
                row["nominees"]=raw["subjects"];row["rawCount"]=(raw["plans"] as? [Any])?.count ?? 0
                var dropped=[String:String]()
                let cards=frame.cards(data,image:image){dropped[$0]=$1}
                let key=URL(fileURLWithPath:file).deletingPathExtension().lastPathComponent
                var refs=labels.first{($0[0] as? String)==key}?[2] as? [String:[CGFloat]] ?? [:]
                if key=="parking" || key=="desk" {
                    for c in (SwiftTapFixtures.all) where c.file==file {let b=c.expected;refs[c.name]=[b.minX,b.minY,b.maxX,b.maxY]}
                }
                if key=="0-6" {let b=validationCases[1].expected;refs["右侧人物"]=[b.minX,b.minY,b.maxX,b.maxY]}
                row["rejected"]=dropped
                row["cards"]=try cards.enumerated().map{i,c -> [String:Any] in
                    try jpeg(c.image,dir.appendingPathComponent("\(prefix)-\(i+1)-pick.jpg"))
                    let boxes=c.plan.visual.anchors.map(\.sourceBox.rect)
                    let hits=refs.filter{_,v in boxes.contains{CompositionFrame.overlap($0,CGRect(x:v[0],y:v[1],width:v[2]-v[0],height:v[3]-v[1]))>=0.5}}.keys.sorted()
                    return ["title":c.name,"style":c.plan.title,"preview":c.plan.preview.type,"subjects":c.plan.subjectIds ?? [],
                            "actualBoxes":boxes.map{[$0.minX,$0.minY,$0.maxX,$0.maxY]},"annotationHits":hits,
                            "visionScore":c.aesthetic.map { Int((($0+1)*50).rounded()) } as Any,
                            "reason":c.plan.reason,"required":c.plan.visual.anchors.filter(\.required).count]
                }
                return row
            }
            output.append(row);print(prefix,file,(row["cards"] as? [Any])?.count ?? 0)
        }
        try JSONSerialization.data(withJSONObject:output,options:[.sortedKeys,.prettyPrinted])
            .write(to:dir.appendingPathComponent(prepare ? "discovery-prepared.json":"discovery.json"),options:.atomic)
    }
}
private enum SwiftTapFixtures {static let all=cases+deskCases}
