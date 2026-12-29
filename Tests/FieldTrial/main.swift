import Foundation
import simd

// File fixtures exercise the same library and archive code as the device.
let fm=FileManager.default
let tmp=fm.temporaryDirectory.appendingPathComponent("AimFieldRecording-"+UUID().uuidString)
try fm.createDirectory(at:tmp,withIntermediateDirectories:true)
defer {try? fm.removeItem(at:tmp)}
let library=FieldLibrary(root:tmp.appendingPathComponent("library",isDirectory:true))
let scene=try Data(contentsOf:URL(fileURLWithPath:"TestAssets/StyleStudy/line.jpg"))
let preview=try Data(contentsOf:URL(fileURLWithPath:"TestAssets/StyleStudy/track.jpg"))
let photo=try Data(contentsOf:URL(fileURLWithPath:"TestAssets/Discovery/parking.jpg"))
let base=Date(timeIntervalSince1970:1_800_000_000)
let pose=simd_quatd(ix:0,iy:0,iz:0,r:1)
let scout=Scout(ultra:true,span:1,mainSpan:0.546,aspect:0.75,pose:pose,gravity:SIMD3(0,-1,0))
let framing=Framing(title:"靠枕取景",rect:CGRect(x:0.10,y:0.12,width:0.73,height:0.73))
let view=LocalView(framing,scout:scout)!
let zoom=scout.readCrop(view.framing,on:.init(span:1,maximum:2),actualZoom:1/0.73,pixels:4032)!
let offLevel=view.error(at:view.pose*simd_quatd(angle:0.12,axis:SIMD3(0,0,1)))!
precondition(offLevel.suggestion != nil)

func record(_ i:Int,ai:Bool)->FieldTrial {
    // Two shots can share a second. Retention must follow their shutter order.
    let shutter=FieldTrial.Shutter(lens:"fixture-ultra",deviceZoom:zoom.actualZoom,equivalentZoom:0.5*zoom.actualZoom,
        shutterTime:base.addingTimeInterval(Double(i)/20),requestedDeviceZoom:zoom.requestedZoom,
        actualCropWidth:zoom.actualWidth,viewError:ai ? nil:offLevel,pitch:2.5,rollDegrees:6.9)
    return .init(id:UUID(),started:base,requestedRank:2,tapped:!ai,cards:[
        .init(title:"原景",window:Framing.full.rect,score:nil),
        .init(title:framing.title,window:view.framing.rect,score:0.5,view:ai ? nil:view.record,reason:"保留场景层次",
              subjects:["靠枕"],previewType:"crop")
    ],final:.init(file:"final.jpg",shutter:shutter,savedToAlbum:i != 11),
       origin:ai ? .init(mode:"discover",model:"gpt-6.3-astra",effort:"medium"):.init(mode:"local"),
       scene:.init(ultraWide:scout.ultra,span:scout.span,aspect:scout.aspect),guidanceSeconds:3.2,
       events:[.init(seconds:1,message:"aligning · 手机向右转")],
       finalGateSamples:[.init(seconds:2,cameraWaits:[.adjustingFocus],backgroundEvidence:.uncertain,
                               backgroundScore:nil,ready:false,viewError:ai ? nil:offLevel)],
       guideAtTap:.init(seconds:3,state:"aligning",suggestion:nil,detail:"正在寻找靠枕",
                        cameraWaits:[.adjustingFocus],viewError:ai ? nil:offLevel))
}
let initial=try library.restore()
precondition(initial.isEmpty)
let history=(0...11).map {record($0,ai:$0.isMultiple(of:2))}
for (i,item) in history.enumerated() {
    let current=try library.save(item,scene:scene,preview:preview,photo:photo)
    precondition(current.count==min(i+1,FieldLibrary.limit) && current.first?.id==item.id)
}
let recent=try library.restore()
precondition(recent.map(\.id)==history.suffix(FieldLibrary.limit).reversed().map(\.id))
for item in history.prefix(2) {precondition(!fm.fileExists(atPath:library.folder(item.id).path))}
precondition(recent[1].origin?.mode=="discover" && recent[1].origin?.model=="gpt-6.3-astra" && recent[1].origin?.effort=="medium")
let local=recent[0]
precondition(local.title==framing.title && local.requestedRank==2 && local.tapped)
precondition(local.scene?.ultraWide==true && local.scene?.aspect==0.75 && local.baseline==nil)
precondition(local.final?.savedToAlbum==false && local.final?.actualCropWidth==zoom.actualWidth)
precondition(local.final?.viewError?.rollDegrees==offLevel.rollDegrees && local.guideAtTap?.state=="aligning")
precondition(local.cards?[1].view?.sourceCorners==view.sourceCorners)
precondition(local.cards?[1].view?.targetPose==view.record.targetPose)
precondition(local.finalGateSamples?.first?.ready==false)

let failed=record(12,ai:true)
do {
    _ = try library.save(failed,scene:scene,preview:Data(),photo:photo)
    preconditionFailure("Incomplete group was accepted")
} catch {}
let afterFailure=try library.groups()
precondition(afterFailure.map(\.id)==recent.map(\.id))

let archiveURL=tmp.appendingPathComponent("export.zip"), extracted=tmp.appendingPathComponent("unpacked")
try FieldTrial.archive(library.folder(local.id),to:archiveURL)
try library.delete(local.id)
precondition(!fm.fileExists(atPath:library.folder(local.id).path))
let afterDelete=try library.restore()
precondition(afterDelete.map(\.id)==recent.dropFirst().map(\.id))
let unzip=Process()
unzip.executableURL=URL(fileURLWithPath:"/usr/bin/unzip")
unzip.arguments=["-qq",archiveURL.path,"-d",extracted.path]
try unzip.run();unzip.waitUntilExit()
precondition(unzip.terminationStatus==0)
let members=(fm.enumerator(at:extracted,includingPropertiesForKeys:nil)?.allObjects as? [URL]) ?? []
let manifest=members.first{$0.lastPathComponent=="result.json"}!
let folder=manifest.deletingLastPathComponent()
let exported=try FieldTrial.read(in:folder)
precondition(exported.id==local.id)
for (name,bytes) in [(FieldTrial.sceneFile,scene),(FieldTrial.previewFile,preview),("final.jpg",photo)] {
    let copy=try Data(contentsOf:folder.appendingPathComponent(name))
    precondition(copy==bytes)
}
let json=try JSONSerialization.jsonObject(with:Data(contentsOf:manifest)) as! [String:Any]
precondition((json["finalGateSamples"] as? [[String:Any]])?.first?["backgroundScore"] is NSNull)
precondition(json["baseline"]==nil)

let legacyID=UUID(),legacy=library.folder(legacyID)
try fm.createDirectory(at:legacy,withIntermediateDirectories:true)
let historical:[String:Any]=["id":legacyID.uuidString,"started":"2026-01-01T10:00:00Z","requestedRank":1,"tapped":false,"phase":"failed",
    "baseline":["file":"baseline.heic","lens":"fixture","deviceZoom":1,"equivalentZoom":1,"shutterTime":"2026-01-01T10:00:01Z"]]
try JSONSerialization.data(withJSONObject:historical).write(to:legacy.appendingPathComponent("result.json"))
let stale=library.root.appendingPathComponent(".aim-recording-"+UUID().uuidString)
try fm.createDirectory(at:stale,withIntermediateDirectories:true)
let restored=try library.restore()
precondition(!fm.fileExists(atPath:stale.path) && restored.last?.id==legacyID && restored.last?.baseline?.file=="baseline.heic")
try library.deleteAll()
let cleared=try library.groups()
precondition(cleared.isEmpty && !fm.fileExists(atPath:legacy.path) && fm.fileExists(atPath:archiveURL.path))
try library.deleteAll() // Empty library is safe to clear again.
let next=record(13,ai:false), afterClear=try library.save(next,scene:scene,preview:preview,photo:photo)
precondition(afterClear.map(\.id)==[next.id])
print("Field recording OK: manual out-of-tolerance shot, AI provenance, exact three images and ZIP, last 10, single and bulk deletion, legacy and interrupted staging")
