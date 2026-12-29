#if DEBUG
import UIKit
import ImageIO
import UniformTypeIdentifiers
import QuickLook

// Debug only, with no ownership of camera controls or the shutter.
final class FieldTestController: NSObject, QLPreviewControllerDataSource {
    struct Capture {
        var report:FieldTrial
        let scene:CGImage, preview:UIImage
    }
    private struct Draft {
        var capture:Capture
        let startedAt:Double
        var lastSampleAt:Double?
    }

    private unowned let camera:Camera
    private let library:FieldLibrary
    private let io=DispatchQueue(label:"aim.field.files",qos:.utility)
    private let button=UIButton(type:.system)
    private var draft:Draft?
    private var groups=[FieldTrial](), previewURLs=[URL]()
    private var lastError:String?
    private(set) var enabled=false

    init(camera:Camera) {
        self.camera=camera
        library=FieldLibrary(root:FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0]
            .appendingPathComponent("AimFieldTests",isDirectory:true))
        super.init()
        button.accessibilityIdentifier="fieldEntry"
        button.configuration = .tinted()
        button.tintColor = .white
        button.showsMenuAsPrimaryAction=true
        camera.view.addSubview(button)
        refresh()
        updateLibrary {try self.library.restore()}
    }

    func layout() {
        let row=camera.status.frame,r=camera.view.safeAreaLayoutGuide.layoutFrame
        let width:CGFloat=98
        button.frame=CGRect(x:r.maxX-width-4,y:row.midY-19,width:width,height:38)
        camera.status.frame=CGRect(x:r.minX+4,y:row.minY,width:max(0,r.width-width-12),height:row.height)
    }

    private func refresh() {
        button.configuration?.title=enabled ? (lastError == nil ? "记录 · 开":"记录失败"):"记录 · 关"
        button.accessibilityHint="切换实拍记录或管理已存记录"
        var items:[UIMenuElement]=[
            UIAction(title:"实拍记录",image:UIImage(systemName:"camera"),state:enabled ? .on:.off) { [weak self] _ in
                guard let self else {return}
                self.enabled.toggle(); self.lastError=nil; self.resetSelection()
                self.camera.recordFieldSelection()
                self.refresh()
            }
        ]
        var saved:[UIMenuElement]=groups.map { record in
            let time=record.sortTime.formatted(date:.abbreviated,time:.standard)
            return UIMenu(title:record.title,subtitle:time,image:UIImage(systemName:"photo"),children:[
                UIAction(title:"查看照片",image:UIImage(systemName:"photo.on.rectangle")) { [weak self] _ in self?.preview(record) },
                UIAction(title:"分享本组 ZIP",image:UIImage(systemName:"square.and.arrow.up")) { [weak self] _ in self?.share(record) },
                UIAction(title:"删除本组",image:UIImage(systemName:"trash"),attributes:.destructive) { [weak self] _ in self?.confirmDelete(record) }
            ])
        }
        if saved.isEmpty {
            saved.append(UIAction(title:"暂无记录",attributes:.disabled) { _ in })
        } else {
            saved.append(UIAction(title:"删除全部记录",image:UIImage(systemName:"trash"),attributes:.destructive) { [weak self] _ in
                self?.confirmDelete()
            })
        }
        items.append(UIMenu(title:"已存记录（\(groups.count)/\(FieldLibrary.limit)）",children:saved))
        if let lastError {
            items.append(UIAction(title:"查看记录错误",image:UIImage(systemName:"exclamationmark.circle")) { [weak self] _ in self?.alert(lastError) })
        }
        button.menu=UIMenu(children:items)
    }

    func resetSelection() {draft=nil}

    func selected(_ options:[Camera.Option],index:Int,scout:Scout,tapped:Bool,reviewed:Bool) {
        guard enabled,options.indices.contains(index),let scene=scout.snapshot else {return}
        let selected=options[index]
        var report=FieldTrial(id:UUID(),started:Date(),requestedRank:index+1,tapped:tapped)
        report.cards=options.map { item in
            .init(title:item.framing.title,window:item.framing.rect,score:item.score,view:item.plan?.localView?.record,
                  reason:item.plan?.reason,subjects:item.plan?.visual.anchors.filter(\.required).map(\.label),
                  previewType:item.plan?.preview.type)
        }
        report.origin=selected.fieldOrigin ?? .init(mode:selected.placement != nil ? "placement":(reviewed ? "reviewedLocal":"local"))
        report.scene = .init(ultraWide:scout.ultra,span:scout.span,aspect:scout.aspect)
        report.events=[]; report.finalGateSamples=[]
        draft = .init(capture:.init(report:report,scene:scene,preview:selected.thumbnail),startedAt:CACurrentMediaTime())
    }

    func observed(_ guide:Guidance,at time:Double,cameraWaits:[CameraWait]) {
        guard var current=draft,time >= current.startedAt,CACurrentMediaTime()-time < 0.8 else {return}
        let seconds=time-current.startedAt
        let sample=FieldTrial.Observation(seconds:seconds,state:guide.state.rawValue,suggestion:guide.suggestion?.text,
            detail:guide.detail,cameraWaits:cameraWaits,viewError:guide.localViewError)
        var report=current.capture.report
        let message=sample.state+" · "+(sample.suggestion ?? sample.detail ?? "")
        if report.events?.last?.message != message {
            report.events?.append(.init(seconds:seconds,message:message))
            if (report.events?.count ?? 0)>120 {report.events?.removeFirst()}
        }
        if let scene=guide.finalScene {
            report.finalGateSamples?.append(.init(seconds:seconds,cameraWaits:cameraWaits,
                backgroundEvidence:scene.evidence,backgroundScore:scene.score,ready:guide.ready,viewError:guide.localViewError))
            if (report.finalGateSamples?.count ?? 0)>120 {report.finalGateSamples?.removeFirst()}
        }
        report.guideAtTap=sample
        current.capture.report=report; current.lastSampleAt=time
        draft=current
    }

    // Freeze at tap. A lens or card change cannot relabel an in-flight shot.
    func capture(at time:Double)->Capture? {
        guard enabled,let draft else {return nil}
        var result=draft.capture
        result.report.guidanceSeconds=max(0,time-draft.startedAt)
        if draft.lastSampleAt.map({time-$0>0.8}) ?? true {result.report.guideAtTap=nil}
        // Repeated shutters use the same recommendation but have independent records.
        result.report.id=UUID()
        return result
    }

    func save(_ capture:Capture,shutter:FieldTrial.Shutter,photo:Data,savedToAlbum:Bool) {
        updateLibrary {
            guard let source=CGImageSourceCreateWithData(photo as CFData,nil),CGImageSourceGetCount(source)>0,
                  let type=CGImageSourceGetType(source),let ext=UTType(type as String)?.preferredFilenameExtension,
                  let scene=UIImage(cgImage:capture.scene).jpegData(compressionQuality:0.95),
                  let preview=capture.preview.jpegData(compressionQuality:0.95) else {throw CocoaError(.fileWriteUnknown)}
            var record=capture.report
            record.final = .init(file:"final."+ext,shutter:shutter,savedToAlbum:savedToAlbum)
            return try self.library.save(record,scene:scene,preview:preview,photo:photo)
        }
    }

    private func updateLibrary(_ work:@escaping () throws -> [FieldTrial]) {
        io.async {
            let result=Result {try work()}
            DispatchQueue.main.async {
                switch result {
                case .success(let groups):self.groups=groups;self.lastError=nil
                case .failure(let error):self.lastError=error.localizedDescription
                }
                self.refresh()
            }
        }
    }

    private func preview(_ record:FieldTrial) {
        let folder=library.folder(record.id)
        let scene=record.scene == nil ? record.baseline?.file : FieldTrial.sceneFile
        previewURLs=[scene,FieldTrial.previewFile,record.final?.file].compactMap {name in
            guard let name, name==FieldTrial.sceneFile || name==FieldTrial.previewFile || FieldLibrary.photoName(name) else {return nil}
            let url=folder.appendingPathComponent(name)
            return FileManager.default.fileExists(atPath:url.path) ? url:nil
        }
        guard !previewURLs.isEmpty else {alert("本组没有保存图片");return}
        let viewer=QLPreviewController()
        viewer.dataSource=self
        camera.present(viewer,animated:true)
    }
    func numberOfPreviewItems(in controller:QLPreviewController)->Int {previewURLs.count}
    func previewController(_ controller:QLPreviewController,previewItemAt index:Int)->QLPreviewItem {previewURLs[index] as NSURL}

    private func share(_ record:FieldTrial) {
        io.async {
            let zip=FileManager.default.temporaryDirectory.appendingPathComponent("Aim-实拍-"+String(record.id.uuidString.prefix(8))+"-"+UUID().uuidString+".zip")
            let result=Result {try FieldTrial.archive(self.library.folder(record.id),to:zip)}
            DispatchQueue.main.async {
                if case .failure(let error)=result {self.alert("分享失败："+error.localizedDescription);return}
                guard self.camera.presentedViewController == nil else {try? FileManager.default.removeItem(at:zip);return}
                let share=UIActivityViewController(activityItems:[zip],applicationActivities:nil)
                self.anchor(share)
                share.completionWithItemsHandler={_,_,_,_ in try? FileManager.default.removeItem(at:zip)}
                self.camera.present(share,animated:true)
            }
        }
    }

    private func confirmDelete(_ record:FieldTrial? = nil) {
        let title=record == nil ? "删除全部测试记录？":"删除本组记录？"
        let scope=record == nil ? "删除 Aim 里的全部测试记录。":"只删除 Aim 里的这一组。"
        let alert=UIAlertController(title:title,message:scope+"相册成片和已分享的副本仍会保留。",preferredStyle:.alert)
        alert.addAction(UIAlertAction(title:"取消",style:.cancel))
        alert.addAction(UIAlertAction(title:record == nil ? "全部删除":"删除",style:.destructive) { [weak self] _ in
            guard let self else {return}
            self.updateLibrary {
                if let record {try self.library.delete(record.id)}
                else {try self.library.deleteAll()}
                return try self.library.groups()
            }
        })
        camera.present(alert,animated:true)
    }
    private func alert(_ message:String) {
        let alert=UIAlertController(title:"实拍记录",message:message,preferredStyle:.alert)
        alert.addAction(UIAlertAction(title:"好",style:.cancel))
        camera.present(alert,animated:true)
    }
    private func anchor(_ controller:UIViewController) {
        controller.popoverPresentationController?.sourceView=button
        controller.popoverPresentationController?.sourceRect=button.bounds
    }
}
#endif
