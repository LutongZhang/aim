import QuartzCore
import Security
import simd
import UIKit
import CoreMotion
import AVFoundation
import Vision
import Photos
import CoreImage

// This field uses a native wheel instead of a keyboard. Edits belong to the
// open settings alert until Save (or a successful connection check).
private final class EffortPicker:UIPickerView,UIPickerViewDataSource,UIPickerViewDelegate,UITextFieldDelegate {
    private weak var field:UITextField?
    private var model="", options=[PhoneAI.Effort]()
    private var drafts=[String:PhoneAI.Effort]()
    init(field:UITextField,model:String) {
        self.field=field
        super.init(frame:.zero)
        dataSource=self;delegate=self
        let label=UILabel();label.text="思考强度";label.font=field.font;label.sizeToFit()
        field.leftView=label;field.leftViewMode = .always
        let arrow=UIImageView(image:UIImage(systemName:"chevron.up.chevron.down",withConfiguration:UIImage.SymbolConfiguration(pointSize:11)))
        arrow.contentMode = .center;arrow.frame=CGRect(x:0,y:0,width:22,height:22);arrow.tintColor = .secondaryLabel
        field.rightView=arrow;field.textAlignment = .right
        field.accessibilityIdentifier="openAIReasoningEffort";field.accessibilityLabel="思考强度"
        field.inputView=self;field.delegate=self;field.tintColor = .clear
        show(model)
    }
    required init?(coder:NSCoder) {fatalError("init(coder:) has not been implemented")}
    func selection(for model:String)->PhoneAI.Selection {
        if let effort=drafts[model] {return .init(model:model,effort:effort)}
        return .saved(for:model)
    }
    @objc func modelEdited(_ sender:UITextField) {
        show((sender.text ?? "").trimmingCharacters(in:.whitespacesAndNewlines))
    }
    private func show(_ id:String) {
        model=id; options=PhoneAI.Effort.choices(for:id)
        let effort=selection(for:id).effort,enabled=options.count>1
        reloadAllComponents()
        if let row=options.firstIndex(of:effort) {selectRow(row,inComponent:0,animated:false)}
        field?.text=enabled ? effort.title : (PhoneAI.validModel(id) ? "此模型不支持":"请先输入模型")
        field?.isEnabled=enabled;field?.rightViewMode=enabled ? .always:.never
    }
    func numberOfComponents(in pickerView:UIPickerView)->Int {1}
    func pickerView(_ pickerView:UIPickerView,numberOfRowsInComponent component:Int)->Int {options.count}
    func pickerView(_ pickerView:UIPickerView,titleForRow row:Int,forComponent component:Int)->String? {options[row].title}
    func pickerView(_ pickerView:UIPickerView,didSelectRow row:Int,inComponent component:Int) {
        let effort=options[row];drafts[model]=effort;field?.text=effort.title
    }
    func textField(_ textField:UITextField,shouldChangeCharactersIn range:NSRange,replacementString string:String)->Bool {false}
}

@main class App: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey:Any]? = nil) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = Camera()
        w.makeKeyAndVisible()
        window = w
        return true
    }
}
final class Camera: UIViewController, AVCaptureVideoDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession(), photo = AVCapturePhotoOutput()
    private var activeShutterID: Int64? // capture queue; callbacks may outlive a previous exposure
    let queue = DispatchQueue(label:"aim.capture")
    let frame = UIView(), status = UILabel(), shutter = UIButton()
#if DEBUG
    private var fieldTest: FieldTestController?
    private var fieldCapture:(FieldTestController.Capture,FieldTrial.Shutter)? // capture queue, belongs to activeShutterID
#endif
    lazy var preview = AVCaptureVideoPreviewLayer(session:session)
    var lastTime = 0.0, busy = false, active = false
    let motion = CMMotionManager()
    let level = UILabel()
#if DEBUG && targetEnvironment(simulator)
    let replayEnabled = ProcessInfo.processInfo.arguments.contains("-aimReplay")
    var replay = ReplayCamera()
    let replayView = UIImageView()
#endif
    var angles = AngleGuide()
    let ci = CIContext()
    struct Option {
        let framing: Framing
        let score: Float?
        let thumbnail: UIImage
        var plan:PhotoPlan? = nil
        var estimated = false
        var placement:Placement? = nil
        var portrait:PortraitReading? = nil
#if DEBUG
        var fieldOrigin:FieldTrial.Origin? = nil
#endif
    }
    enum DeviceKey {
        static let query:[String:Any] = [
            kSecClass as String:kSecClassGenericPassword,
            kSecAttrService as String:"Aim.OpenAI",
            kSecAttrAccount as String:"personal"
        ]
        static func read() -> String? {
            var q = query
            q[kSecReturnData as String] = true
            var result:CFTypeRef?
            guard SecItemCopyMatching(q as CFDictionary,&result) == errSecSuccess,let data = result as? Data else {return nil}
            return String(data:data,encoding:.utf8)
        }
        static func save(_ value:String) -> Bool {
            let attrs:[String:Any] = [kSecValueData as String:Data(value.utf8),
                kSecAttrAccessible as String:kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
            let result = SecItemUpdate(query as CFDictionary,attrs as CFDictionary)
            if result == errSecItemNotFound {
                return SecItemAdd(query.merging(attrs){_,new in new} as CFDictionary,nil) == errSecSuccess
            }
            return result == errSecSuccess
        }
        static func remove() -> Bool {
            let result = SecItemDelete(query as CFDictionary)
            return result == errSecSuccess || result == errSecItemNotFound
        }
    }
    private static nonisolated func makeRequest(_ provider:String,_ mode:String,_ images:[String],
                                                 gateway:String,token:String,candidateKey:String?,selection:PhoneAI.Selection) -> URLRequest? {
        if provider == "openai" {
            guard let key = candidateKey ?? DeviceKey.read() else {return nil}
            return try? PhoneAI.request(key:key,mode:mode,images:images,selection:selection)
        }
        guard let url = URL(string:gateway),url.scheme == "https" else {return nil}
        var request = URLRequest(url:url,timeoutInterval:45)
        request.httpMethod = "POST"
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        request.setValue("Bearer "+token,forHTTPHeaderField:"Authorization")
        let body:[String:Any] = ["mode":mode,"provider":provider,"images":images]
        guard let data = try? JSONSerialization.data(withJSONObject:body) else {return nil}
        request.httpBody = data
        return request
    }
    // Carry the same revision from preparation through delivery. Cancelling a
    // selection must also prevent a pending image encode from starting an upload.
    private let encoding = DispatchQueue(label:"aim.encode",qos:.userInitiated,autoreleaseFrequency:.workItem)
    private var cloudRevision:Int?
    private var cloudTasks=[URLSessionDataTask]()
    private var compositionBatch:CompositionBatch?
    var cloudInFlight:Bool {cloudRevision != nil}
    private func prepareRequest(_ id:Int,provider:String,mode:String,images:[UIImage],candidateKey:String? = nil,selection:PhoneAI.Selection = .saved(),
                                completion:@escaping (Data?,String?)->Void) {
        guard revision == id else {return}
        cloudRevision = id
        let address = provider == "openai" ? "" : gateway
        let token = provider == "openai" ? "" : sessionToken
        encoding.async { [weak self] in
            let encoded = images.compactMap { $0.jpegData(compressionQuality:0.8)?.base64EncodedString() }
            let valid = encoded.count == images.count
            let request = valid ? Camera.makeRequest(provider,mode,encoded,gateway:address,token:token,
                                                     candidateKey:candidateKey,selection:selection) : nil
            DispatchQueue.main.async { [weak self] in
                guard let self,self.revision == id,self.cloudRevision == id else {return}
                guard let request else {
                    completion(nil,valid ? "无法创建请求 · 检查密钥" : "图像编码失败")
                    return
                }
                self.startRequests([request],provider:provider,probe:mode == "probe",model:selection.model) { _,data,message in
                    completion(data,message)
                }
            }
        }
    }
    final class NoRedirect:NSObject,URLSessionTaskDelegate {
        func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping (URLRequest?)->Void) {completionHandler(nil)}
    }
    private func startRequests(_ requests:[URLRequest],provider:String,probe:Bool=false,model:String,
                               completion:@escaping (Int,Data?,String?)->Void) {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        let session = URLSession(configuration:config,delegate:NoRedirect(),delegateQueue:nil)
        cloudTasks = requests.enumerated().map { index,request in
            session.dataTask(with:request) { data,response,error in
                guard error == nil,let http = response as? HTTPURLResponse else {
                    completion(index,nil,Camera.failure(error,response,data));return
                }
                if provider == "openai" {
                    let (payload,message) = PhoneAI.decode(data,status:http.statusCode,probe:probe,model:model)
                    completion(index,payload,message)
                } else {
                    completion(index,data,Camera.failure(nil,response,data))
                }
            }
        }
        for task in cloudTasks {task.resume()}
        session.finishTasksAndInvalidate()
    }
    static func failure(_ error:Error?, _ response:URLResponse?,_ data:Data?) -> String? {
        if let error {
            let n = (error as NSError).code
            switch n {
            case -1001:return "连接超时 · 检查网络后重试"
            case -999:return "请求已取消 · 请重试"
            case -1201,-1204:return "证书时间异常 · 检查手机时间"
            case -1206 ... -1200:return "TLS 连接失败（\(n)）· 检查网络或代理"
            case -1009,-1004,-1003,-1005:return "无法连接服务 · 检查手机网络"
            default:return "网络连接失败（\(n)）"
            }
        }
        guard let http = response as? HTTPURLResponse else {return "未收到服务响应"}
        return http.statusCode == 200 ? nil : AimFailure.describe(status:http.statusCode,data:data)
    }
    private func enableAI(_ selection:PhoneAI.Selection) {
        if selection != .saved() {originalView()}
        selection.save()
        setAIEnabled(true)
    }
    private func checkConnection(candidateKey:String?,selection:PhoneAI.Selection,enableOnSuccess:Bool) {
        stopReview()
        revision += 1
        let id = revision
        status.text = "正在直连 OpenAI · 不发照片"
        prepareRequest(id,provider:"openai",mode:"probe",images:[],candidateKey:candidateKey,selection:selection) { [weak self] _,message in
            DispatchQueue.main.async {
                guard let self,self.revision == id,self.cloudRevision == id else {return}
                self.stopReview()
                if message == nil,let candidateKey,!DeviceKey.save(candidateKey) {
                    self.status.text = "连接成功 · 钥匙串保存失败"
                    return
                }
                if message == nil && enableOnSuccess {self.enableAI(selection)}
                self.status.text = message ?? "已直连 OpenAI · 模型可见，未验证思考强度或额度"
            }
        }
    }
    @objc func editAIKey() {configureOpenAI(settings:true)}
    func configureOpenAI(settings:Bool) {
        let saved = hasAIKey
        let current=PhoneAI.Selection.saved()
        let note = settings ? "API Key 保存在本机钥匙串。启用不发送照片。思考强度越高通常越慢；自填模型的可用档位由服务端决定。" : "本次复评会向 OpenAI 发送 \(pool.count) 张候选缩略图，可能含人脸并产生费用。"
        let alert = UIAlertController(title:settings ? "AI 设置":"AI 复评",message:note,preferredStyle:.alert)
        alert.addTextField { f in
            f.placeholder = saved ? "已保存 · 留空使用或输入新密钥" : "粘贴 OpenAI API Key（sk-…）"
            f.isSecureTextEntry = true
            f.autocorrectionType = .no
            f.autocapitalizationType = .none
            f.smartDashesType = .no
            f.keyboardType = .asciiCapable
        }
        var modelField:UITextField?,effortPicker:EffortPicker?
        if settings {
            alert.addTextField { f in
                f.placeholder = "选择或输入模型 ID"
                f.text = current.model;modelField=f
                f.accessibilityIdentifier = "openAIModel"
                f.autocapitalizationType = .none
                f.autocorrectionType = .no
                f.smartDashesType = .no
                f.keyboardType = .asciiCapable
                let picker = UIButton(type:.system)
                picker.setTitle("选择模型 ▾",for:.normal)
                picker.accessibilityIdentifier="openAIModelMenu"
                picker.sizeToFit()
                var ids=[String]()
                for id in [current.model,PhoneAI.model,"gpt-4.1","gpt-4o"] where !ids.contains(id) {ids.append(id)}
                picker.menu = UIMenu(children:ids.map { id in UIAction(title:id) { [weak f] _ in
                    f?.text=id; f?.sendActions(for:.editingChanged)
                } })
                picker.showsMenuAsPrimaryAction = true
                f.rightView = picker
                f.rightViewMode = .always
            }
            alert.addTextField { f in
                let picker=EffortPicker(field:f,model:current.model)
                modelField?.addTarget(picker,action:#selector(EffortPicker.modelEdited(_:)),for:.editingChanged)
                effortPicker=picker
            }
        }
        alert.addAction(UIAlertAction(title:"取消",style:.cancel))
        if !settings {alert.addAction(UIAlertAction(title:"其他模型（自有服务）",style:.default) { _ in self.chooseProvider() })}
        if saved {
            alert.addAction(UIAlertAction(title:"删除本机密钥",style:.destructive) { _ in
                self.stopReview()
                if DeviceKey.remove() {self.setAIEnabled(false);self.status.text="已删除本机密钥 · 仅使用本地构图"}
                else {self.status.text="删除失败 · 请重试"}
            })
        }
        let field = alert.textFields?.first
        let submit:(Bool)->Void = { [weak self] probe in
            guard let self else {return}
            let model = (modelField?.text ?? current.model).trimmingCharacters(in:.whitespacesAndNewlines)
            guard PhoneAI.validModel(model) else {self.status.text="请输入有效的模型 ID";return}
            let selection=effortPicker?.selection(for:model) ?? current
            let text = field?.text?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
            field?.text = nil
            if !text.isEmpty {
                guard text.hasPrefix("sk-"),text.count > 12,text.utf8.allSatisfy({(33...126).contains($0)}) else {
                    self.status.text = "请粘贴完整的 OpenAI API Key";return
                }
                if probe {self.checkConnection(candidateKey:text,selection:selection,enableOnSuccess:settings);return}
                guard DeviceKey.save(text) else {self.status.text = "钥匙串保存失败";return}
            } else if !saved {self.status.text = "请先输入 OpenAI API Key";return}
            if probe {self.checkConnection(candidateKey:nil,selection:selection,enableOnSuccess:settings);return}
            if settings {self.enableAI(selection)}
            else {self.sendReview("openai")}
        }
        alert.addAction(UIAlertAction(title:"只测连接（不发照片）",style:.default) { _ in submit(true) })
        alert.addAction(UIAlertAction(title:settings ? "保存并启用":"本次发送",style:.default) { _ in submit(false) })
        present(alert,animated:true)
    }
    let composeButton = UIButton(type:.system)
    let compareButton = UIButton(type:.system)
    let shotReason=UILabel()
    var localList = [Option]()
    var remoteList = [Option]()
    var lastFailure:String?
    var remoteModel = ""
    var showingCloud = false
    func clearComparison() {
        shotReason.isHidden=true
        lastFailure = nil
        localList = []
        remoteList = []
        compareButton.isHidden = true
        showingCloud = false
        remoteModel = ""
    }
    @objc func toggleSource() {
        if remoteList.isEmpty || localList.isEmpty {return}
        clearSteering()
        showingCloud.toggle()
        renderOptions(showingCloud ? remoteList : localList,forPlacement:false,reviewed:showingCloud)
        compareButton.setTitle(showingCloud ? "看本地" : "看 AI",for:.normal)
        showSceneStatus()
        if let scout,viewingWide != scout.ultra || shootingZoom != 1 {
            setLens(scout.ultra,thenRank:false)
        }
    }
    func setupDirect() {
        for b in [composeButton,compareButton] {
            b.titleLabel?.font = .boldSystemFont(ofSize:14)
            b.backgroundColor = UIColor.black.withAlphaComponent(0.72)
            b.tintColor = .systemYellow
            b.layer.cornerRadius = 16
            view.addSubview(b)
        }
        composeButton.isHidden = true // Simulator step control only
        compareButton.isHidden = true
        compareButton.addTarget(self,action:#selector(toggleSource),for:.touchUpInside)
    }
    private var hasAIKey:Bool {
#if DEBUG && targetEnvironment(simulator)
        if replayEnabled {return !ProcessInfo.processInfo.arguments.contains("-missingAIKey")}
#endif
        return DeviceKey.read() != nil
    }
    @objc func changeAI() {
        if aiSwitch.isOn {
            setAIEnabled(false)
            editAIKey()
        } else {setAIEnabled(aiSwitch.isOn)}
    }
    private func setAIEnabled(_ enabled:Bool) {
        aiSwitch.setOn(enabled,animated:true)
        UserDefaults.standard.set(enabled,forKey:"aiComposition")
        if !enabled && (cloudInFlight || !remoteList.isEmpty || !suggest.isEnabled) {originalView()}
        review.isHidden = !enabled || pool.count < 2 || picked != nil || cloudInFlight || showingCloud
        if options.isEmpty && suggest.isEnabled {status.text = enabled ? "AI 已启用 · 点推荐构图选择拍法":"仅使用本地构图"}
    }
    @objc func chooseRecommendation() {
        if planning {recommend();return}
        if !aiSwitch.isOn {
            guard !subjectUnavailable else {status.text="请重新点选主体";return}
            recommend();return
        }
        chooseComposition()
    }
    private func chooseComposition() {
        let note="AI 构图保留当前主体；AI 主体 + AI 构图从整张图找主体。两种 AI 拍法都会把同一帧和拍摄参数发给 OpenAI，分别请求最佳、紧构图和环境构图，共 3 次，可能含人脸并消耗 API 额度。本地构图不上传。"
        let sheet=UIAlertController(title:"选择构图方式",message:note,preferredStyle:.actionSheet)
        for (title,mode) in [("本地构图",RecommendationMode.local),("AI 构图",.currentSubject),("AI 主体 + AI 构图",.discover)] {
            let action=UIAlertAction(title:title,style:.default) { _ in self.recommend(mode) }
            action.isEnabled = mode == .discover || !subjectUnavailable
            sheet.addAction(action)
        }
        sheet.addAction(UIAlertAction(title:"取消",style:.cancel))
        sheet.popoverPresentationController?.sourceView = suggest
        sheet.popoverPresentationController?.sourceRect = suggest.bounds
        present(sheet,animated:true)
    }

    func publishDirect(_ list:[Option],model:String,issue:String? = nil) {
        let first=remoteList.isEmpty
        remoteModel = model
        remoteList = list
        if list.isEmpty {
            lastFailure = issue ?? "无法解析 AI 构图"
            status.text = lastFailure
            review.isHidden = !aiSwitch.isOn || pool.count < 2
            return
        }
        lastFailure=nil
        if first {showingCloud = true}
        review.isHidden = true
        compareButton.isHidden = localList.isEmpty
        compareButton.setTitle(showingCloud ? "看本地":"看 AI",for:.normal)
        if showingCloud {renderOptions(list,forPlacement:false,reviewed:true)}
        showSceneStatus()
    }
    private func showSceneStatus() {
        if !showingCloud {status.text="本地推荐 · 点选构图";return}
        status.text=cloudInFlight ? "AI 已出 \(remoteList.count) 张 · 可先选，其他构图仍在生成" :
            remoteModel + " · 选方案后按提示拍摄"
    }
    func sendScene(_ id:Int,_ source:CGImage,intent:CompositionFrame,angles:CameraAngles?,portrait:PortraitReading?) {
        guard revision == id else {return}
        let selection=PhoneAI.Selection.saved(), focuses=PhotoProtocol.Focus.allCases
        let context=intent.context(angles:angles,portrait:portrait),ci=self.ci
        cloudRevision=id
        compositionBatch=CompositionBatch()
        encoding.async { [weak self] in
            let requests:[URLRequest]? = autoreleasepool {
                guard let key=DeviceKey.read() else {return nil}
                // Bound the three request bodies while leaving the original
                // frame intact for local subject validation and thumbnails.
                let ratio=min(1,1600/CGFloat(max(source.width,source.height)))
                let upload:CGImage?
                if ratio<1 {
                    let scaled=CIImage(cgImage:source).transformed(by:.init(scaleX:ratio,y:ratio))
                    upload=ci.createCGImage(scaled,from:scaled.extent)
                } else {upload=source}
                guard let upload,let jpeg=UIImage(cgImage:upload).jpegData(compressionQuality:0.9) else {return nil}
                let images=[jpeg.base64EncodedString()]
                return try? focuses.map { focus in
                    try PhoneAI.request(key:key,mode:"compose",images:images,context:context,selection:selection,
                                        focus:focus,preferredWidth:intent.preferredWidth(for:focus))
                }
            }
            DispatchQueue.main.async {
                guard let self,self.revision==id,self.cloudRevision==id else {return}
                guard let requests else {
                    self.stopReview()
                    self.publishDirect([],model:selection.model,issue:"无法准备 AI 构图请求 · 请检查密钥或重新取景")
                    return
                }
                self.startRequests(requests,provider:"openai",model:selection.model) { [weak self] index,data,message in
                    DispatchQueue.main.async {
                        guard let self,self.revision==id,self.cloudRevision==id else {return}
                        let focus=focuses[index]
                        guard let data,message == nil else {
                            self.receiveScene(id,focus:focus,card:nil,issue:message,intent:intent,selection:selection)
                            return
                        }
                        self.ranking.async {
                            let card=autoreleasepool {intent.cards(data,image:source,portrait:portrait,limit:1).first}
                            self.queue.async {
                                let current=card == nil || self.sameCompositionView(intent.scout)
                                DispatchQueue.main.async {
                                    guard self.revision==id,self.cloudRevision==id else {return}
                                    guard current else {self.originalView();self.status.text="画面已变化 · 请重新推荐";return}
                                    self.receiveScene(id,focus:focus,card:card,issue:nil,intent:intent,selection:selection)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    private func receiveScene(_ id:Int,focus:PhotoProtocol.Focus,card:CompositionFrame.Card?,issue:String?,
                              intent:CompositionFrame,selection:PhoneAI.Selection) {
        guard revision==id,cloudRevision==id,var batch=compositionBatch,
              let added=batch.receive(focus,card:card,issue:issue) else {return}
        let finished=batch.pending.isEmpty
        if finished {stopReview()} else {compositionBatch=batch}
        if added,let card {
            var option=Option(framing:card.plan.framing,score:card.aesthetic,thumbnail:UIImage(cgImage:card.image),
                              plan:card.plan,estimated:card.plan.preview.type=="reference",portrait:card.portrait)
#if DEBUG
            option.fieldOrigin = .init(mode:intent.locked == nil ? "discover":"currentSubject",model:selection.model,
                                       effort:selection.effort.rawValue,focus:focus.rawValue)
#endif
            publishDirect(remoteList+[option],model:selection.model)
            if intent.locked==nil {discoveryCache=(intent.scout,remoteList,localList)}
        } else if finished {
            if remoteList.isEmpty {publishDirect([],model:selection.model,issue:batch.failure)}
            else {showSceneStatus()}
        }
    }
    let review = UIButton(type:.system)
    var pool = [Option]()
    var gateway = "", sessionToken = ""
    func stopReview() {
        cloudRevision = nil
        compositionBatch=nil
        for task in cloudTasks {task.cancel()}
        cloudTasks.removeAll()
        review.isEnabled = true
    }
    @objc func chooseJudge() {configureOpenAI(settings:false)}
    func chooseProvider() {
        let sheet = UIAlertController(title:"AI 复评",message:"本次向你的服务及所选模型发送候选缩略图，可能含人脸并产生费用。",preferredStyle:.actionSheet)
        for (vendor,name) in [("google","Google · Gemini 4 Carbon"),("anthropic","Anthropic · Claude Opus 5.6"),("qwen","阿里云 · Qwen4-Max")] {
            sheet.addAction(UIAlertAction(title:name,style:.default) { _ in self.confirmJudge(vendor,name) })
        }
        sheet.addAction(UIAlertAction(title:"保持本地",style:.cancel))
        sheet.popoverPresentationController?.sourceView = review
        present(sheet,animated:true)
    }
    func confirmJudge(_ provider:String,_ name:String) {
        let instruction = "发送 \(pool.count) 张缩略图供排序。"
        let alert = UIAlertController(title:name,message:instruction+"填写自有 HTTPS 服务地址和 Aim 访问令牌，切勿填写厂商 API Key。凭据仅保留在内存中。",preferredStyle:.alert)
        alert.addTextField { f in f.placeholder = "https://你的域名/rank"; f.text = self.gateway; f.keyboardType = .URL; f.autocapitalizationType = .none; f.autocorrectionType = .no }
        alert.addTextField { f in f.placeholder = "AIM_TOKEN"; f.isSecureTextEntry = true; f.text = self.sessionToken }
        alert.addAction(UIAlertAction(title:"取消",style:.cancel))
        alert.addAction(UIAlertAction(title:"发送并复评",style:.default) { [weak self,weak alert] _ in
            guard let self,let fields = alert?.textFields, let addr = fields[0].text,let token = fields[1].text,
                let url = URL(string:addr),url.scheme == "https",url.host != nil,url.user == nil,url.password == nil,
                url.path.hasSuffix("/rank"),token.count >= 32,!token.hasPrefix("sk-"),
                self.gateway.isEmpty || addr == self.gateway || token != self.sessionToken else {
                self?.status.text = "检查 HTTPS 地址和令牌 · 保留本地推荐";return
            }
            self.gateway = addr
            self.sessionToken = token
            self.sendReview(provider)
        })
        present(alert,animated:true)
    }
    struct Ranking:Decodable { let order:[Int]; let model:String }
    func sendReview(_ provider:String) {
        let items = pool
        guard items.count >= 2 else {return}
        stopReview()
        revision += 1
        let id = revision
        review.isEnabled = false
        status.text = "正在复评 · 随时可选本地方案"
        prepareRequest(id,provider:provider,mode:planning ? "placement":"composition",images:items.map{$0.thumbnail}) { [weak self] data,message in
            DispatchQueue.main.async {
                guard let self,self.revision == id,self.cloudRevision == id else {return}
                self.stopReview()
                guard let data,message == nil,
                      let result = try? JSONDecoder().decode(Ranking.self,from:data),
                      result.order.sorted() == Array(1...items.count) else {
                    self.status.text = message ?? "排序结果无效 · 保留原推荐";return
                }
                var chosen = [Option]()
                for n in result.order {
                    let item = items[n-1]
                    if !self.planning && chosen.contains(where:{$0.framing.title == item.framing.title || $0.framing.similar(to:item.framing)}) {continue}
                    chosen.append(item)
                    if chosen.count == 3 {break}
                }
                if chosen.count < 3 {
                    chosen.append(contentsOf:self.options.filter{$0.estimated && $0.placement == nil}.prefix(3-chosen.count))
                }
                self.renderOptions(chosen,forPlacement:self.planning,reviewed:true)
                self.status.text = result.model + " · 按推荐顺序排列"
            }
        }
    }
    let ranking = DispatchQueue(label:"aim.ranking",qos:.userInitiated)
    let placeButton = UIButton(type:.system)
    let ghost = CAShapeLayer(), outline = CAShapeLayer(), border = CAShapeLayer()
    var planning = false
    var placement:Placement?
    var holdHintUntil = 0.0

    static func silhouette(_ r:CGRect)->UIBezierPath {
        let path = UIBezierPath(ovalIn:CGRect(x:0.32,y:0,width:0.36,height:0.135))
        let points:[(CGFloat,CGFloat)] = [(0.39,0.14),(0.61,0.14),(0.87,0.18),(1,0.50),(0.88,0.52),(0.73,0.29),(0.78,0.54),(0.72,0.97),(0.81,1),(0.55,1),(0.5,0.6),(0.45,1),(0.19,1),(0.28,0.97),(0.22,0.54),(0.27,0.29),(0.12,0.52),(0,0.50),(0.13,0.18)]
        for (i,p) in points.enumerated() {
            let point = CGPoint(x:p.0,y:p.1)
            if i == 0 {path.move(to:point)} else {path.addLine(to:point)}
        }
        path.close()
        path.apply(CGAffineTransform(a:r.width,b:0,c:0,d:r.height,tx:r.minX,ty:r.minY))
        return path
    }
    func setupPlacement(){
        placeButton.setTitle("推荐站位",for:.normal)
        placeButton.titleLabel?.font = .boldSystemFont(ofSize:14)
        placeButton.tintColor = .systemYellow
        placeButton.layer.cornerRadius = 10
        placeButton.backgroundColor = .secondarySystemFill
        placeButton.addTarget(self,action:#selector(planShot),for:.touchUpInside)
        actionStrip.addArrangedSubview(placeButton)
        frame.clipsToBounds = true
        for l in [guideShadow,guideLines,border,outline,ghost,portraitMarks] {
            l.lineCap = .round
            l.lineJoin = .round
            l.shadowOffset = .zero
            l.lineWidth = 2
            l.fillColor = UIColor.clear.cgColor
            l.strokeColor = UIColor.white.cgColor
            l.shadowOpacity = 0.55
            l.shadowRadius = 2
            l.isHidden = true
            frame.layer.addSublayer(l)
        }
        border.strokeColor = UIColor.black.withAlphaComponent(0.72).cgColor
        border.lineWidth = 4
        ghost.lineWidth = 3
    }
    @objc func planShot() {
        planning = true
        recommend()
    }
    func screenRect(_ r:CGRect)->CGRect {
        r.applying(CGAffineTransform(scaleX:frame.bounds.width,y:frame.bounds.height))
    }
    var guideStability = GuideStability()
    var roll:CGFloat = 0
    var guidance:Guidance?
    let referenceThumbnail = UIImageView()


    private let guideLines = CAShapeLayer(), guideShadow = CAShapeLayer()
    private var compositionGrid:SceneGrid?
    private var portraitReference:PortraitReading?
    private var guideSegments = [GuideSegment]()

    private func selectGuides(_ plan:PhotoPlan?) {
        guideSegments = plan.map {GuideSegment.lines(for:$0,grid:compositionGrid)} ?? []
        let accent = plan?.composition == "leadingLines" || plan?.composition == "center"
        guideLines.lineWidth = accent ? 1.8 : 0.9
        guideLines.strokeColor = UIColor.white.withAlphaComponent(accent ? 0.92 : 0.56).cgColor
        guideShadow.lineWidth = guideLines.lineWidth + 1
        guideShadow.strokeColor = UIColor.black.withAlphaComponent(0.28).cgColor
        guideLines.shadowOpacity = 0
        guideShadow.shadowOpacity = 0
        layoutGuides()
    }

    private func layoutGuides() {
        let size = frame.bounds.size
        let transform = CGAffineTransform(scaleX:size.width,y:size.height)
        let path = CGMutablePath()
        for segment in guideSegments {
            path.move(to:segment.start.applying(transform))
            path.addLine(to:segment.end.applying(transform))
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for layer in [guideShadow,guideLines] {
            layer.path = path
            layer.isHidden = path.isEmpty || guidance?.state == .replan
        }
        CATransaction.commit()
    }

    private let portraitMarks = CAShapeLayer()
    private func drawPortraitMarks(_ result:Guidance,live:PortraitReading?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer {CATransaction.commit()}
        portraitMarks.isHidden = true
        guard let live,let guide = multiGuide,let style = guide.style,
              result.matches.first?.anchorId == guide.plan.visual.anchors.first?.id,
              result.state != .replan,!result.ready else {return}
        let rect = screenRect(live.box)
        let path = CGMutablePath()
        func mark(_ a:CGPoint,_ b:CGPoint) {path.move(to:a);path.addLine(to:b)}
        if guide.portrait?.upper == true,let eyes = live.eyes {
            let y = eyes.y*frame.bounds.height
            mark(CGPoint(x:rect.minX-10,y:y),CGPoint(x:rect.minX+8,y:y))
            mark(CGPoint(x:rect.maxX-8,y:y),CGPoint(x:rect.maxX+10,y:y))
        }
        let x = live.axis(style)*frame.bounds.width
        mark(CGPoint(x:x,y:rect.minY-9),CGPoint(x:x,y:rect.minY+6))
        mark(CGPoint(x:x,y:rect.maxY-6),CGPoint(x:x,y:rect.maxY+9))
        portraitMarks.path = path
        portraitMarks.isHidden = false
    }
    func hideFrames() {
        portraitMarks.isHidden = true
        guideLines.isHidden = true
        guideShadow.isHidden = true
        ghost.isHidden = true
        outline.isHidden = true
        border.isHidden = true
    }

    private func corners(_ rect:CGRect, angle:CGFloat = 0, continuous:Bool = false) -> CGPath {
        let r = rect.intersection(frame.bounds.insetBy(dx:4,dy:4))
        let path = UIBezierPath()
        guard !r.isNull, min(r.width,r.height) > 4 else {return path.cgPath}
        let arm = min(32,min(r.width,r.height)*0.36)
        let radius = min(9,arm*0.6)
        for x in [CGFloat(-1),1] {
            for y in [CGFloat(-1),1] {
                let c = CGPoint(x:x < 0 ? r.minX:r.maxX,y:y < 0 ? r.minY:r.maxY)
                path.move(to:CGPoint(x:c.x-x*arm,y:c.y))
                path.addLine(to:CGPoint(x:c.x-x*radius,y:c.y))
                path.addQuadCurve(to:CGPoint(x:c.x,y:c.y-y*radius),controlPoint:c)
                path.addLine(to:CGPoint(x:c.x,y:c.y-y*arm))
            }
        }
        if continuous {
            path.removeAllPoints()
            path.append(UIBezierPath(roundedRect:r,cornerRadius:radius))
        }
        var t = CGAffineTransform(translationX:r.midX,y:r.midY)
        t = t.rotated(by:angle).translatedBy(x:-r.midX,y:-r.midY)
        path.apply(t)
        return path.cgPath
    }

    func drawFrames(_ result:Guidance) {
        guard let match = result.matches.first, result.state != .replan else {hideFrames(); return}
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer {CATransaction.commit()}
        guideLines.isHidden = guideSegments.isEmpty
        guideShadow.isHidden = guideSegments.isEmpty
        let goal = screenRect(match.targetBox.rect)
        ghost.isHidden = false
        ghost.path = corners(goal)
        ghost.strokeColor = (result.ready ? UIColor.systemGreen : .systemYellow).cgColor
        ghost.opacity = result.ready ? 1 : Float(0.65+match.matchScore*0.35)
        ghost.lineWidth = result.ready ? 3 : 2+match.matchScore
        ghost.lineDashPattern = result.ready ? nil : [6,4]
        outline.isHidden = result.ready || match.currentBox == nil
        border.isHidden = outline.isHidden
        if let current = match.currentBox {
            let actual = screenRect(current.rect)
            let desiredRoll = multiGuide?.plan.geometry.roll?.targetDeg
            let residual = desiredRoll.map {roll-CGFloat($0)*CGFloat.pi/180} ?? 0
            outline.path = corners(actual,angle:multiGuide == nil ? (tiltHint == nil ? 0 : roll) : residual,continuous:true)
            border.path = outline.path
        }
    }
    func standingOptions(_ image:CGImage,grid:SceneGrid,marks:[CGRect],scout:Scout) -> [Option] {
        let size = CGSize(width:image.width,height:image.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return Placement.views(grid,landmarks:marks,scout:scout).map { plan,window in
            let thumbnail = UIGraphicsImageRenderer(size:size,format:format).image { _ in
                let r = window.rect
                UIImage(cgImage:image).draw(in:CGRect(x:-r.minX*size.width/r.width,y:-r.minY*size.height/r.height,
                    width:size.width/r.width,height:size.height/r.height))
                let path = Camera.silhouette(plan.box.applying(CGAffineTransform(scaleX:size.width,y:size.height)))
                UIColor.systemYellow.withAlphaComponent(0.8).setFill()
                path.fill()
                UIColor.black.setStroke()
                path.lineWidth = 2
                path.stroke()
            }
            return Option(framing:Framing(title:plan.title,rect:window.rect),score:0,thumbnail:thumbnail,estimated:true,placement:plan)
        }
    }
    // Main thread owns the visible selection. Capture queue owns the preview scan.
    var selectedSubject:SubjectSeed?
    var subjectUnavailable = false
    var previewing = true
    var previewPoint:CGPoint?
    var previewSeed:SubjectSeed?
    var lastScan = 0.0
    var previewGeneration = 0
    var scanGeneration = 0
    var pendingSeed:SubjectSeed?
    private var discoveryCache:(Scout,[Option],[Option])?
    private var lastCompositionFrame:(Observation,Double)?
    // Capture queue. A revision alone cannot detect a pan while waiting.
    private func sameCompositionView(_ scout:Scout)->Bool {
        guard let (frame,time)=lastCompositionFrame,active,CACurrentMediaTime()-time < 1.5,
              !frame.turning,let device=currentDevice,usingWide==scout.ultra else {return false}
        let span=Camera.span(device)/device.videoZoomFactor
        guard abs(span/scout.span-1)<0.04 else {return false}
        let shot=ShotPlan(scout:scout,frame:.full,subject:nil,face:false,liveSpan:span)
        if let pose=frame.pose,scout.pose != nil {
            guard let rect=shot.projected(Framing.full.rect,pose:pose),
                  max(abs(rect.midX-0.5),abs(rect.midY-0.5)) <= 0.04 else {return false}
        }
        return shot.verifyScene(frame.light,pose:frame.pose,excluding:nil) == .similar
    }

    func startPreview(_ point:CGPoint? = nil) {
        selectedSubject = nil
        subjectUnavailable = point != nil
        previewGeneration += 1
        let generation = previewGeneration
        hideFrames()
        queue.async {
            self.analysisEpoch += 1
            self.scanGeneration = generation
            self.previewing = true
            self.previewPoint = point
            self.previewSeed = nil
            self.lastScan = 0
        }
    }

    func showSubject(_ seed:SubjectSeed?) {
        selectedSubject = seed
        hideFrames()
        guard let seed else {return}
        let path = corners(screenRect(seed.feature.box),continuous:true)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        outline.path = path
        border.path = path
        border.isHidden = false
        outline.isHidden = false
        CATransaction.commit()
    }

    var pending: Int?
    var pendingPlacement = false
    var pendingMode:RecommendationMode = .local
    var stability = Stillness()
    var requestedAt = 0.0
    func luminance(_ pixels:CVPixelBuffer) -> [UInt8] {
        let type = CVPixelBufferGetPixelFormatType(pixels)
        let videoRange = type == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        if (videoRange || type == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange),
           CVPixelBufferGetPlaneCount(pixels) > 0,CVPixelBufferLockBaseAddress(pixels,.readOnly) == kCVReturnSuccess {
            defer {CVPixelBufferUnlockBaseAddress(pixels,.readOnly)}
            let width = CVPixelBufferGetWidthOfPlane(pixels,0),height = CVPixelBufferGetHeightOfPlane(pixels,0)
            let stride = CVPixelBufferGetBytesPerRowOfPlane(pixels,0)
            if let base = CVPixelBufferGetBaseAddressOfPlane(pixels,0) {
                let bytes = UnsafeBufferPointer(start:base.assumingMemoryBound(to:UInt8.self),count:stride*height)
                if let grid = LumaGrid.read(bytes,width:width,height:height,stride:stride,videoRange:videoRange) {return grid}
            }
        }
        let source = CIImage(cvPixelBuffer:pixels)
        let w = SceneGrid.w, h = SceneGrid.h
        let e = source.extent
        let scale = CGAffineTransform(scaleX:CGFloat(w)/e.width,y:CGFloat(h)/e.height)
        let scaled = source.transformed(by:scale)
        var bytes = [UInt8](repeating:0,count:w*h)
        bytes.withUnsafeMutableBytes {
            ci.render(scaled,toBitmap:$0.baseAddress!,rowBytes:w,bounds:CGRect(x:0,y:0,width:w,height:h),format:.L8,colorSpace:CGColorSpaceCreateDeviceGray())
        }
        return LumaGrid.flipRows(bytes)
    }
    // Device state is only accessed from the capture queue.
    var currentDevice: AVCaptureDevice? { (session.inputs.first as? AVCaptureDeviceInput)?.device }
    var mainSpan = Scout.span(degrees:0,ultra:false)
    var meteredTarget:MeterTarget?
    var lastMeter = 0.0
    var lastLight:LightReading?
    var lastLightTime = 0.0
    var biasSampled = false
    var adjustmentDeadline = 0.0
    var tuningFailed = false

    static func span(_ device:AVCaptureDevice) -> CGFloat {
        let format = device.activeFormat
        let corrected = device.isGeometricDistortionCorrectionEnabled ? format.geometricDistortionCorrectedVideoFieldOfView : 0
        return Scout.span(degrees:corrected > 0 ? corrected : format.videoFieldOfView,
                          ultra:device.deviceType == .builtInUltraWideCamera)
    }
    private static func optics(_ device:AVCaptureDevice,span:CGFloat? = nil) -> Scout.LensRange {
        .init(span:span ?? Self.span(device),minimum:device.minAvailableVideoZoomFactor,
              maximum:device.maxAvailableVideoZoomFactor)
    }
    // Capture queue. An inactive input's format is only an estimate until committed.
    private func lensRanges(for scout:Scout) -> (main:Scout.LensRange?,wide:Scout.LensRange?) {
        let main = usingWide ? AVCaptureDevice.default(.builtInWideAngleCamera,for:.video,position:.back) : currentDevice
        let wide = scout.ultra ? (usingWide ? currentDevice : AVCaptureDevice.default(.builtInUltraWideCamera,for:.video,position:.back)) : nil
        return (main.map {Self.optics($0,span:usingWide ? mainSpan:nil)},wide.map {Self.optics($0)})
    }
    private static func readCrop(_ frame:Framing,from scout:Scout,on device:AVCaptureDevice) -> Scout.CropReadback? {
        let size=CMVideoFormatDescriptionGetDimensions(device.activeFormat.formatDescription)
        return scout.readCrop(frame,on:optics(device),actualZoom:device.videoZoomFactor,pixels:max(size.width,size.height))
    }
    static func attitude(_ motion:CMDeviceMotion?) -> simd_quatd? {
        guard let q = motion?.attitude.quaternion else {return nil}
        return simd_quatd(ix:q.x,iy:q.y,iz:q.z,r:q.w)
    }
    // Allow one missed motion update. A paused sensor must not provide an old
    // pose for a new recommendation, a live guidance frame, or an automatic shutter.
    private func freshMotion(_ sample:CMDeviceMotion?)->CMDeviceMotion? {
        guard let sample,
              CACurrentMediaTime()-sample.timestamp <= 2*motion.deviceMotionUpdateInterval else {return nil}
        return sample
    }
    func setPhotoSize(_ device:AVCaptureDevice) {
        let sizes = device.activeFormat.supportedMaxPhotoDimensions
        if let size = sizes.max(by:{Int64($0.width)*Int64($0.height) < Int64($1.width)*Int64($1.height)}) {
            photo.maxPhotoDimensions = size
        }
    }

    // Start a new shot with continuous AF, AE and white balance. Never keep an
    // old crop or exposure bias when returning to scouting or changing lenses.
    func prepare(_ device:AVCaptureDevice, zoom:CGFloat) -> Bool {
        do {try device.lockForConfiguration()} catch {return false}
        defer {device.unlockForConfiguration()}
        device.videoZoomFactor = max(device.minAvailableVideoZoomFactor,min(zoom,device.maxAvailableVideoZoomFactor))
        applyMeter(device,point:CGPoint(x:0.5,y:0.5))
        if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
            device.whiteBalanceMode = .continuousAutoWhiteBalance
        }
        if device.minExposureTargetBias <= 0 && device.maxExposureTargetBias >= 0 {
            device.setExposureTargetBias(0,completionHandler:nil)
        }
        analysisEpoch += 1
        meteredTarget = nil
        motionPoint = nil
        motionSamples = 0
        movingUntil = 0
        shortExposure = false
        if device.isExposureModeSupported(.continuousAutoExposure) {device.activeMaxExposureDuration = .invalid}
        if device.isLowLightBoostSupported {device.automaticallyEnablesLowLightBoostWhenAvailable = true}
        lastMeter = 0
        lastLight = nil
        biasSampled = false
        tuningFailed = false
        settleUntil = CACurrentMediaTime() + 0.45
        adjustmentDeadline = settleUntil
        return true
    }
    func applyMeter(_ device:AVCaptureDevice,point:CGPoint) {
        if device.isFocusModeSupported(.continuousAutoFocus) {
            if device.isFocusPointOfInterestSupported {device.focusPointOfInterest = point}
            device.focusMode = .continuousAutoFocus
        }
        if device.isExposureModeSupported(.continuousAutoExposure) {
            if device.isExposurePointOfInterestSupported {device.exposurePointOfInterest = point}
            device.exposureMode = .continuousAutoExposure
        }
    }

    // Invalidate readiness immediately; only throttle physical changes.
    func meter(_ light:[UInt8],at box:CGRect?,face:Bool,now:Double) {
        guard let device = currentDevice,now >= settleUntil else {return}
        let target = MeterTarget(box,portrait:face)
        let point = target.point
        if target.differs(from:meteredTarget) {
            biasSampled = false
            guard now-lastMeter > 0.45 else {return}
            let zoom = device.videoZoomFactor
            let raw = CGPoint(x:0.5+(point.y-0.5)/zoom,y:0.5-(point.x-0.5)/zoom)
            do {try device.lockForConfiguration()} catch {tuningFailed = true;return}
            applyMeter(device,point:CGPoint(x:min(1,max(0,raw.x)),y:min(1,max(0,raw.y))))
            device.unlockForConfiguration()
            meteredTarget = target
            lastMeter = now
            tuningFailed = false
            adjustmentDeadline = now+0.30
        }
        let moving = now < movingUntil
        guard !biasSampled || now-lastLightTime > 1.4 || shortExposure != moving else {return}
        let reading = LightReading(light,face:face ? box : nil)
        let policy = ExposurePolicy(reading:reading,moving:moving,iso:device.iso,seconds:device.exposureDuration.seconds)
        let shouldLimit = policy.limit != nil && device.isExposureModeSupported(.continuousAutoExposure)
        if shouldLimit != shortExposure {
            do {try device.lockForConfiguration()} catch {tuningFailed = true;return}
            let fmt = device.activeFormat
            if let limit = policy.limit {
                let cap = CMTime(seconds:limit,preferredTimescale:1_000_000)
                device.activeMaxExposureDuration = max(fmt.minExposureDuration,min(fmt.maxExposureDuration,cap))
            } else {device.activeMaxExposureDuration = .invalid}
            device.unlockForConfiguration()
            shortExposure = shouldLimit
            adjustmentDeadline = now+0.30
            biasSampled = false
        }
        guard now >= adjustmentDeadline,!device.isAdjustingExposure else {return}
        lastLightTime = now
        if biasSampled,let lastLight,abs(lastLight.average-reading.average) < 22,
           abs(lastLight.highlights-reading.highlights) < 0.045,
           abs((lastLight.faceMean ?? 0)-(reading.faceMean ?? 0)) < 20 {return}
        let bias = min(device.maxExposureTargetBias,max(device.minExposureTargetBias,policy.bias(reading,portrait:face)))
        if abs(device.exposureTargetBias-bias) > 0.08 {
            do {try device.lockForConfiguration()} catch {tuningFailed = true;return}
            device.setExposureTargetBias(bias,completionHandler:nil)
            device.unlockForConfiguration()
            adjustmentDeadline = now+0.3
        }
        lastLight = reading
        tuningFailed = false
        biasSampled = true
    }

    private func prepareCrop(_ target:Framing,from scout:Scout) -> Bool {
        let ranges = lensRanges(for:scout)
        for choice in scout.cropLenses(target,main:ranges.main,wide:ranges.wide) {
            guard switchInput(choice.ultra),let device=currentDevice else {continue}
            // A switch can change both the base field of view and available zoom range.
            guard let zoom=Self.optics(device).zoom(for:scout.span*target.rect.width),
                  prepare(device,zoom:zoom),
                  Self.readCrop(target,from:scout,on:device) != nil else {continue}
            return true
        }
        return false
    }
    private func prepareReference(_ target:Framing,from scout:Scout,preferred:CGFloat?) -> Bool {
        let wide = scout.needsUltra(target) || (scout.ultra && preferred == 0.5)
        guard switchInput(wide) else {return false}
        if scout.ultra && !wide && mainSpan/scout.span+0.00001 < target.rect.width {
            guard switchInput(true) else {return false}
        }
        guard let device=currentDevice else {return false}
        let cropZoom=Self.span(device)/(scout.span*target.rect.width), format=device.activeFormat
        let desired=preferred.map{$0/(usingWide ? 0.5:1)} ?? cropZoom
        let zoom=Scout.referenceZoom(requested:min(cropZoom,desired),ultra:usingWide,limit:device.maxAvailableVideoZoomFactor,
                                     threshold:format.videoZoomFactorUpscaleThreshold,native:format.secondaryNativeResolutionZoomFactors)
        return prepare(device,zoom:zoom)
    }
    func beginShot(_ item:Option) {
#if DEBUG && targetEnvironment(simulator)
        if replayEnabled {replayPick(item);return}
#endif
        guard let scout else {status.text = "请重新分析画面";return}
        guard item.plan != nil || item.placement != nil else {status.text = "请重新选择主体";return}
        let id = revision, subject = item.plan?.visual.anchors.first?.sourceBox.rect
        let face = item.plan?.visual.anchors.first?.kind == .face
        let target = item.framing
        let crop = item.plan?.preview.type == "crop"
        let preferred = item.plan?.geometry.preferredZoom
        controls(false)
        status.text = "正在选择镜头…"
        queue.async {
            let prepared = crop ? self.prepareCrop(target,from:scout) : self.prepareReference(target,from:scout,preferred:preferred)
            let device = self.currentDevice, ultra = self.usingWide, actualZoom = device?.videoZoomFactor ?? 1
            var plan:ShotPlan?
            if prepared,let device {
                let result = ShotPlan(scout:scout,frame:target,subject:subject,face:face,liveSpan:Self.span(device)/actualZoom,view:item.plan?.localView)
                self.livePlacement = item.placement
                self.tracker = item.plan.map {AnchorTracker(plan:$0,shot:result)}
                plan = result
            }
            let selected = plan
            DispatchQueue.main.async {
                self.controls(true)
                self.reflectLens(ultra,zoom:actualZoom)
                guard self.revision == id else {self.resetAfterResume();return}
                guard let selected else {
                    self.clearSteering()
                    self.positionPreview()
                    self.selectGuides(nil)
                    self.status.text = crop ? "镜头未能达到推荐倍率 · 请重选构图" : "镜头调整失败 · 可按当前画面拍摄"
                    return
                }
                self.placement = item.placement
                self.multiGuide = item.plan.map {MultiGuide($0,portrait:$0.subjectIds == nil ? self.portraitReference:item.portrait)}
                self.steering = selected
#if DEBUG
                self.recordFieldSelection()
#endif
                self.status.text = "稳住手机 · 正在调整"
            }
        }
    }
    func reflectLens(_ ultra:Bool,zoom:CGFloat) {
        viewingWide = ultra
        shootingZoom = zoom
        let base = ultra ? "0.5× 超广角" : "1× 主摄"
        let factor = Double(zoom) * (ultra ? 0.5 : 1)
        let kind = ultra ? "超广角" : "主摄"
        lensLabel.text = zoom > 1.01 ? String(format:"约 %.1f× ",factor) + kind : base
        if let c = preview.connection,c.isVideoRotationAngleSupported(90) {c.videoRotationAngle = 90}
    }

    // Remaining selection state is confined to the main thread.
    var picked:Int?
    var scout:Scout?
    var steering:ShotPlan?
    var multiGuide:MultiGuide?
    // Set on the capture queue, updated only on the analysis queue.
    var tracker:AnchorTracker?
    var tiltHint:String?
    var needsResumeReset = false
    var shootingZoom:CGFloat = 1
#if DEBUG
    func recordFieldSelection() {
        guard let fieldTest,fieldTest.enabled,steering != nil,let picked,let scout else {return}
        fieldTest.selected(options,index:picked,scout:scout,tapped:selectedSubject?.userSelected == true,reviewed:showingCloud)
    }
#endif
    func clearSteering() {
#if DEBUG
        fieldTest?.resetSelection()
#endif
        placement = nil
        hideFrames()
        guideStability = GuideStability()
        queue.async {
            self.analysisEpoch += 1
            self.livePlacement = nil
            self.tracker = nil
            self.subjectLock = SubjectLock()
        }
        picked = nil
        steering = nil
        multiGuide = nil
        holdHintUntil = 0
        guidance = nil
        guideSegments.removeAll()
        referenceThumbnail.image = nil
        referenceThumbnail.isHidden = true
        level.isHidden = true
    }
    func steer(_ box:CGRect?,face:Bool,pose:simd_quatd?,cameraWaits:[CameraWait],light:[UInt8],
               turning:Bool = false,time:Double = CACurrentMediaTime(),
               anchors:[String:CGRect] = [:],angles:CameraAngles? = nil,portrait:PortraitReading? = nil) {
        guard let target = steering, suggest.isEnabled, shutter.isEnabled,
              CACurrentMediaTime() >= holdHintUntil else {return}
        let result:Guidance
        if let multi = multiGuide?.update(shot:target,boxes:anchors,light:light,pose:pose,
            angles:angles,turning:turning,time:time,cameraReady:cameraWaits.isEmpty,live:portrait) {
            result = multi
        } else {
            let pair = target.frames(pose:pose,box:box,isFace:face,placement:placement)
            let tracked = (target.goal != nil || placement != nil) ? box : nil
            let stable = guideStability.ready(light,box:tracked,turning:turning,time:time)
            result = target.evaluate(pair:pair,placement:placement,pose:pose,live:light,
                stable:stable,level:tiltHint == nil,cameraReady:cameraWaits.isEmpty,roll:roll)
        }
        let previous = guidance
        guidance = result
        drawFrames(result)
        drawPortraitMarks(result,live:portrait)
        switch result.state {
        case .ready:
            if previous?.ready != true {UIImpactFeedbackGenerator(style:.light).impactOccurred()}
            status.text = "✓ 已就绪 · 轻点快门"
        case .moving, .aligning:
            status.text = result.matches.first?.aligned == true
                ? (tiltHint == nil ? "保持稳定" : "调整水平") : "让白框与黄框重合"
        case .lost:
            status.text = placement != nil ? "等待人物入镜" : "暂未找到目标"
        case .replan:
            status.text = "画面已变化 · 请重新取景"
        case .evaluating:
            status.text = cameraWaits.contains(.tuningFailed) ? "自动调整受限 · 可手动拍摄" :
                (!cameraWaits.isEmpty ? "保持稳定 · 正在对焦测光" : "请核对画面 · 可手动拍摄")
        }
        if let plan = multiGuide?.plan,let first = result.matches.first,
           let a = plan.visual.anchors.first(where:{$0.id == first.anchorId}) {
            let needed = Set(plan.visual.anchors.filter(\.required).map(\.id))
            let count = result.matches.filter{needed.contains($0.anchorId) && $0.aligned}.count
            if let detail = result.detail {status.text = detail}
            else if result.state == .aligning || result.state == .moving {
                let progress = needed.count > 1 ? "\(count)/\(needed.count) · " : ""
                let style = a.id == plan.visual.anchors.first?.id ? multiGuide?.style?.rawValue:nil
                status.text = progress + (style ?? String(a.label.prefix(10))) + " · " +
                    (first.aligned ? "保持稳定":"让白框与黄框重合")
            }
        }
        if (result.state == .moving || result.state == .aligning),result.localViewError?.suggestion == nil,
           outline.isHidden || outline.path?.isEmpty != false {
            status.text = placement != nil ? "等待人物入镜" : "正在寻找目标"
        }
        // Never retain stale instructions while the user tries another movement.
        level.textColor = .white.withAlphaComponent(0.86)
        if let hint = result.suggestion {
            level.text = "建议 · " + hint.text
        } else if placement != nil {
            level.text = "站位仅供参考 · 请确认脚下安全"
        } else {
            level.text = target.wider ? "为保留画质，实拍范围较宽" : nil
        }
        level.isHidden = level.text == nil
#if DEBUG
        fieldTest?.observed(result,at:time,cameraWaits:cameraWaits)
#endif
    }
    var revision = 0
    var options = [Option]()
    let cardScroll = UIScrollView(), actionStrip = UIStackView()
    let suggest = UIButton(type:.system), reset = UIButton(type:.system)
    let tiles = (0..<LocalScene.maxRecommendations).map { _ in UIButton() }

    let expand = UISwitch()
    let expandLabel = UILabel()
    let aiSwitch = UISwitch()
    let aiLabel = UILabel()
    let lensLabel = UILabel()
    var viewingWide = false // main thread
    var usingWide = false   // capture queue
    var settleUntil = 0.0

    func configureExpansion() {
        expandLabel.text = "扩展视野"
        expandLabel.font = .systemFont(ofSize:13,weight:.medium)
        expandLabel.textAlignment = .center
        expandLabel.textColor = .white
        lensLabel.font = .systemFont(ofSize:13,weight:.semibold)
        lensLabel.textColor = .white
        lensLabel.textAlignment = .center
        lensLabel.numberOfLines = 2
        lensLabel.adjustsFontSizeToFitWidth = true
        lensLabel.text = "1× 主摄"
        lensLabel.backgroundColor = UIColor.black.withAlphaComponent(0.58)
        lensLabel.layer.cornerRadius = 14
        lensLabel.clipsToBounds = true
        aiLabel.text = "AI 构图 · 设置"
        aiLabel.isUserInteractionEnabled=true
        aiLabel.accessibilityIdentifier="aiSettings";aiLabel.accessibilityTraits = .button
        aiLabel.addGestureRecognizer(UITapGestureRecognizer(target:self,action:#selector(editAIKey)))
        aiLabel.font = .systemFont(ofSize:13,weight:.medium)
        aiLabel.textColor = .white
        aiLabel.textAlignment = .center
        aiSwitch.sizeToFit()
        aiSwitch.accessibilityIdentifier = "aiComposition"
        aiSwitch.accessibilityLabel = "AI 构图"
        aiSwitch.isOn = UserDefaults.standard.bool(forKey:"aiComposition") && hasAIKey
        aiSwitch.addTarget(self,action:#selector(changeAI),for:.valueChanged)
        expand.sizeToFit()
        expand.accessibilityLabel = "推荐构图时扩展视野"
        expand.isOn = UserDefaults.standard.bool(forKey:"expandFraming")
        expand.isEnabled = false
        expand.addTarget(self,action:#selector(changeExpansion),for:.valueChanged)
        for v in [expand,expandLabel,lensLabel,aiLabel,aiSwitch] {view.addSubview(v)}
    }
    @objc func changeExpansion() {
        UserDefaults.standard.set(expand.isOn,forKey:"expandFraming")
        if selectedSubject != nil && options.isEmpty && suggest.isEnabled && !cloudInFlight {return}
        originalView()
        if expand.isOn {status.text = "点推荐构图 · 使用超广角"}
    }
    func controls(_ enabled:Bool) {
        review.isUserInteractionEnabled = enabled
        composeButton.isEnabled = enabled
        compareButton.isEnabled = enabled
        shutter.isEnabled = enabled
        cardScroll.isUserInteractionEnabled = enabled
        actionStrip.isUserInteractionEnabled = enabled
        expand.isUserInteractionEnabled = enabled
        aiSwitch.isEnabled = enabled
        shutter.alpha = enabled ? 1 : 0.45
    }
    // Reconfigure one physical camera at a time. Keep the old input on failure.
    func switchInput(_ wide:Bool) -> Bool {
        if wide == usingWide {return true}
        let kind: AVCaptureDevice.DeviceType = wide ? .builtInUltraWideCamera : .builtInWideAngleCamera
        guard let old = session.inputs.first as? AVCaptureDeviceInput,
              let device = AVCaptureDevice.default(kind,for:.video,position:.back),
              let next = try? AVCaptureDeviceInput(device:device) else {return false}
        session.beginConfiguration()
        session.removeInput(old)
        let accepted = session.canAddInput(next)
        if accepted {
            session.addInput(next)
            usingWide = wide
        } else if session.canAddInput(old) {session.addInput(old)}
        for output in session.outputs {
            if let c = output.connection(with:.video), c.isVideoRotationAngleSupported(90) {
                c.videoRotationAngle = 90
            }
        }
        session.commitConfiguration()
        if let active = currentDevice {
            if !usingWide {mainSpan = Camera.span(active)}
            setPhotoSize(active)
        }
        analysisEpoch += 1
        pending = nil
        settleUntil = CACurrentMediaTime() + 0.45
        return accepted
    }
    func setLens(_ wide:Bool, thenRank:Bool,mode:RecommendationMode = .local) {
        controls(false)
        let id = revision
        status.text = wide ? "正在扩展视野…" : "正在恢复主摄…"
        queue.async {
            let switched = self.switchInput(wide)
            let prepared = self.currentDevice.map{self.prepare($0,zoom:1)} ?? false
            let success = switched && prepared
            let zoom = self.currentDevice?.videoZoomFactor ?? 1
            let actual = self.usingWide
            DispatchQueue.main.async {
                self.reflectLens(actual,zoom:zoom)
                self.controls(true)
                guard self.revision == id else {self.resetAfterResume();return}
                if !success {
                    self.status.text = "相机调整失败 · 请重试"
                    self.reset.isHidden = !actual
                    if !actual { self.planning = false; self.placeButton.isHidden = false }
                    return
                }
                if thenRank && UIApplication.shared.applicationState == .active {
                    self.reset.isHidden = false
                    self.recommend(mode)
                } else {self.status.text = self.options.isEmpty ? "轻点快门拍照" : "选方案后按提示拍摄"}
            }
        }
    }

    func configureStrip() {
        frame.clipsToBounds = true
        actionStrip.overrideUserInterfaceStyle = .dark
        actionStrip.axis = .horizontal
        actionStrip.distribution = .fillEqually
        actionStrip.spacing = 6
        view.addSubview(actionStrip)
        cardScroll.overrideUserInterfaceStyle = .dark
        cardScroll.contentInsetAdjustmentBehavior = .never
        cardScroll.showsVerticalScrollIndicator = false
        cardScroll.accessibilityIdentifier = "compositionCards"
        view.addSubview(cardScroll)
        for (i,tile) in tiles.enumerated() {
            tile.tag = i
            tile.layer.cornerRadius = 9
            tile.clipsToBounds = true
            tile.titleLabel?.font = .boldSystemFont(ofSize:12)
            tile.titleLabel?.layer.shadowOpacity = 1
            tile.titleLabel?.layer.shadowRadius = 2
            tile.contentVerticalAlignment = .bottom
            tile.addTarget(self,action:#selector(pick(_:)),for:.touchUpInside)
            tile.isHidden = true
            cardScroll.addSubview(tile)
        }
        for b in [reset,suggest] {
            b.titleLabel?.font = .boldSystemFont(ofSize:14)
            b.tintColor = .white
            b.layer.cornerRadius = 10
            b.backgroundColor = .secondarySystemFill
            actionStrip.addArrangedSubview(b)
        }
        reset.setTitle("退出",for:.normal)
        reset.isHidden = true
        suggest.setTitle("推荐构图",for:.normal)
        reset.addTarget(self,action:#selector(cancelSelection),for:.touchUpInside)
        suggest.addTarget(self,action:#selector(chooseRecommendation),for:.touchUpInside)
    }
    func positionPreview() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        preview.frame = frame.bounds
        CATransaction.commit()
        for tile in tiles where tile.tag < options.count {
            tile.layer.borderColor = UIColor.systemYellow.cgColor
            tile.layer.borderWidth = picked == tile.tag ? 3 : 0
            if picked == tile.tag {tile.accessibilityTraits.insert(.selected)}
            else {tile.accessibilityTraits.remove(.selected)}
        }
    }
    @objc func cancelSelection() {
        guard reset.title(for:.normal)=="取消点选",let cache=discoveryCache else {originalView();return}
        let id=revision
        queue.async {
            let valid=self.sameCompositionView(cache.0)
            DispatchQueue.main.async {
                guard self.revision==id else {return}
                guard valid else {self.originalView();return}
                self.stopReview();self.revision += 1;self.clearSteering();self.startPreview()
                self.scout=cache.0;self.localList=cache.2;self.pool=cache.2
                self.subjectUnavailable=false;self.suggest.isEnabled=true;self.reset.setTitle("退出",for:.normal)
                self.publishDirect(cache.1,model:PhoneAI.Selection.saved().model)
            }
        }
    }
    @objc func originalView() {
        discoveryCache=nil
#if DEBUG && targetEnvironment(simulator)
        if replayEnabled {resetReplay();return}
#endif
        clearComparison()
        planning = false
        placeButton.isHidden = false
        stopReview()
        revision += 1
        queue.async { self.pending = nil }
        reset.setTitle("退出",for:.normal)
        suggest.isEnabled = true
        suggest.setTitle("推荐构图",for:.normal)
        clearSteering()
        review.isHidden = true
        pool.removeAll()
        options.removeAll()
        view.setNeedsLayout()
        for tile in tiles { tile.isHidden = true }
        reset.isHidden = true
        positionPreview()
        status.text = "原景 · 轻点快门拍照"
        scout = nil
        startPreview()
        if viewingWide || shootingZoom != 1 {setLens(false,thenRank:false)}
        else {queue.async {
            if !self.busy,let device = self.currentDevice {self.tuningFailed = !self.prepare(device,zoom:1)}
        }}
    }
    @objc func pick(_ button:UIButton) {
        guard options.indices.contains(button.tag) else {return}
        let item=options[button.tag]
        if item.plan?.subjectIds != nil,let scout {
#if DEBUG && targetEnvironment(simulator)
            if replayEnabled {pickConfirmed(button);return}
#endif
            // Freeze the visible options as soon as a card is tapped, even
            // while the capture queue is rechecking the original scene.
            stopReview()
            let id=revision,shot=steering
            queue.async {
                let valid:Bool
                if let shot,let (f,time)=self.lastCompositionFrame {
                    valid=CACurrentMediaTime()-time < 1.5 && !f.turning && shot.verifyScene(f.light,pose:f.pose,excluding:nil) == .similar
                } else {valid=self.sameCompositionView(scout)}
                DispatchQueue.main.async {
                    guard self.revision==id,self.options.indices.contains(button.tag),
                          self.options[button.tag].thumbnail === item.thumbnail else {return}
                    if valid {self.pickConfirmed(button)} else {self.originalView();self.status.text="画面已变化 · 请重新推荐"}
                }
            }
            return
        }
        pickConfirmed(button)
    }
    private func pickConfirmed(_ button:UIButton) {
        stopReview()
        revision += 1
        queue.async { self.pending = nil }
        reset.setTitle("退出",for:.normal)
        suggest.isEnabled = true
        let item = options[button.tag]
        previewGeneration += 1
        queue.async {self.previewing = false}
        clearSteering()
        shotReason.text=item.plan?.reason
        shotReason.isHidden=item.plan?.subjectIds == nil
        review.isHidden = true
        referenceThumbnail.image = item.thumbnail
        referenceThumbnail.isHidden = false
        picked = button.tag
        selectGuides(item.plan)
        beginShot(item)
        positionPreview()
    }
    @objc func selectSubject(_ gesture:UITapGestureRecognizer) {
        guard suggest.isEnabled,shutter.isEnabled,!planning,frame.bounds.width > 0 else {return}
        let p = gesture.location(in:frame)
        let point = CGPoint(x:p.x/frame.bounds.width,y:p.y/frame.bounds.height)
        stopReview()
        revision += 1
        clearComparison()
        clearSteering()
        pool.removeAll()
        options.removeAll()
        for tile in tiles {tile.isHidden = true}
        placeButton.isHidden = true
        review.isHidden = true
        reset.isHidden = false
        reset.setTitle("取消点选",for:.normal)
        suggest.setTitle("推荐构图",for:.normal)
        view.setNeedsLayout()
        status.text = "正在识别主体…"
        startPreview(point)
#if DEBUG && targetEnvironment(simulator)
        if replayEnabled {replaySubject(point)}
#endif
    }
    func recommend(_ mode:RecommendationMode = .local) {
#if DEBUG && targetEnvironment(simulator)
        if replayEnabled {replayRecommend(mode);return}
#endif
        composeButton.isHidden = true
        clearComparison()
        let wantsPlacement = planning
        let seed = planning ? nil : mode.seed(selectedSubject)
        if planning || mode == .discover {showSubject(nil);subjectUnavailable = false}
        previewGeneration += 1
        queue.async {self.previewing = false; self.analysisEpoch += 1}
        placeButton.isHidden = true
        clearSteering()
        review.isHidden = true
        pool.removeAll()
        options.removeAll()
        view.setNeedsLayout()
        for tile in tiles {tile.isHidden = true}
        positionPreview()
        stopReview()
        revision += 1
        let wantsUltra = expand.isOn && expand.isEnabled
        if wantsUltra != viewingWide || shootingZoom != 1 {
            setLens(wantsUltra,thenRank:true,mode:mode)
            return
        }
        let id = revision
        suggest.isEnabled = false
        suggest.setTitle(planning ? "站位分析" : "构图分析",for:.normal)
        status.text = seed?.userSelected == true ? "已点选主体 · 稳住手机":"请稳住画面 · 稳定后推荐"
        reset.isHidden = false
        reset.setTitle("取消",for:.normal)
        queue.async {
            guard self.session.isRunning else {
                DispatchQueue.main.async { if self.revision == id {
                    self.suggest.isEnabled = true
                    self.status.text = "请先开启相机和相册权限"
                }}
                return
            }
            self.pendingSeed = seed
            if let device = self.currentDevice {self.tuningFailed = !self.prepare(device,zoom:1)}
            self.stability = Stillness()
            self.requestedAt = CACurrentMediaTime()
            self.pendingMode = mode
            self.pendingPlacement = wantsPlacement
            self.pending = id
        }
    }
    func rank(_ id:Int, pixels:CVPixelBuffer, subject:CGRect?, observation:Observation, forPlacement:Bool) {
        let seed = pendingSeed
        let tapped = seed?.userSelected == true && !forPlacement
        pendingSeed = nil
        let span = currentDevice.map { Camera.span($0)/$0.videoZoomFactor } ?? mainSpan
        let optics = Scout(ultra:usingWide,span:span,mainSpan:mainSpan,
            aspect:CGFloat(CVPixelBufferGetWidth(pixels))/CGFloat(CVPixelBufferGetHeight(pixels)),
            pose:observation.pose,luma:observation.light,gravity:observation.gravity)
        let (mainRange,wideRange) = lensRanges(for:optics)
        let mode = pendingMode
        ranking.async {
            let source = CIImage(cvPixelBuffer:pixels)
            let small = source.transformed(by:CGAffineTransform(scaleX:480/source.extent.height,y:480/source.extent.height))
            let snapshot = self.ci.createCGImage(small,from:small.extent)
            var sampled=optics; sampled.snapshot=snapshot
            let reference=sampled
            let grid=snapshot.map {SceneGrid(snapshot:$0)}
            DispatchQueue.main.async {
                guard self.revision==id else {return}
                self.scout=reference;self.compositionGrid=grid
            }
            var best = [Option](), eligible = [Option]()
            if let snapshot,let grid {
                // Re-measure the subject on the exact stable frame used for planning.
                let human = VNDetectHumanRectanglesRequest()
                human.upperBodyOnly = false
                let salient = VNGenerateObjectnessBasedSaliencyImageRequest()
                let handler = VNImageRequestHandler(cgImage:snapshot,options:[:])
                try? handler.perform([human,salient])
                func topLeft(_ b:CGRect) -> CGRect {
                    CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)
                }
                let humans = HumanDetection.boxes(human,handler:handler)
                let body = humans.reduce(CGRect.null) { $0.union($1) }
                let others = (salient.results?.first?.salientObjects ?? []).map { topLeft($0.boundingBox) }
                let previousPet = seed.flatMap { selected -> PetDetection? in
                    guard selected.feature.kind == .animal,let species = selected.feature.species,
                          let projected = selected.prediction(in:reference) else {return nil}
                    return PetDetection(species:species,box:projected)
                }
                let pets = forPlacement ? [] : PetDetection.detect(
                    VNImageRequestHandler(cvPixelBuffer:pixels,orientation:.up),
                    mirrored:{ VNImageRequestHandler(cvPixelBuffer:pixels,orientation:.upMirrored) },
                    previous:previousPet)
                var locked = seed.flatMap { SubjectSeed.detect(source,frame:reference,faces:observation.faces,
                    bodies:humans,pets:pets,tap:nil,prior:$0) }
                if mode == .currentSubject && !tapped && locked == nil {
                    locked = SubjectSeed.detect(source,frame:reference,faces:observation.faces,bodies:humans,pets:pets,tap:nil,prior:nil)
                }
                if (tapped || mode == .currentSubject) && locked == nil {
                    DispatchQueue.main.async {
                        guard self.revision == id else {return}
                        self.suggest.isEnabled = true
                        self.suggest.setTitle("推荐构图",for:.normal)
                        self.subjectUnavailable = tapped
                        self.status.text = tapped ? "未找回原主体 · 请重新点选":"本地未识别主体 · 可点选或选择 AI 主体 + AI 构图"
                    }
                    return
                }
                if let locked {
                    DispatchQueue.main.async {
                        guard self.revision == id else {return}
                        self.showSubject(SubjectSeed(feature:locked,scout:reference,userSelected:tapped))
                    }
                }
                let scene = forPlacement ? nil : LocalScene.select(reference:reference,faces:observation.faces,
                    bodies:humans,pets:pets,salient:others+[subject].compactMap{$0},tap:nil,locked:locked)
                let portrait = scene.flatMap { scene -> PortraitReading? in
                    let f = scene.primary
                    guard f.kind == .person || f.kind == .face else {return nil}
                    return PortraitReading.measure(VNImageRequestHandler(cvPixelBuffer:pixels,orientation:.up),
                        box:f.box,isFace:f.kind == .face)
                }
                DispatchQueue.main.async {
                    guard self.revision == id else {return}
                    self.portraitReference = portrait
                }
                let protection = body.isNull ? nil : body
                if let intent=mode.intent(scout:reference,main:mainRange,wide:wideRange,subject:locked,
                                          faces:observation.faces,bodies:humans,pets:pets,marks:others) {
                    let fullFrame = self.ci.createCGImage(source,from:source.extent)
                    DispatchQueue.main.async {
                        guard self.revision == id else {return}
                        if let fullFrame {
                            self.status.text = "AI 和本地正在独立构图…"
                            self.sendScene(id,fullFrame,intent:intent,angles:observation.angles,
                                           portrait:mode == .currentSubject ? portrait:nil)
                        } else {self.publishDirect([],model:"",issue:"完整取景帧读取失败")}
                    }
                }
                if forPlacement {
                    let marks = others.isEmpty ? [subject].compactMap{$0} : others
                    best = self.standingOptions(snapshot,grid:grid,marks:marks,scout:reference)
                    eligible = best
                } else if let scene {
                    let choices = scene.ranked(snapshot:snapshot,ci:self.ci,grid:grid,body:protection,
                        marks:others,portrait:portrait,scout:reference,tapped:tapped,
                        canFrame:{!reference.cropLenses($0,main:mainRange,wide:wideRange).isEmpty})
                    func option(_ c:LocalScene.Choice) -> Option {
                        Option(framing:c.framing,score:c.score,thumbnail:UIImage(cgImage:c.image),plan:c.plan)
                    }
                    best = choices.best.map(option)
                    eligible = choices.pool.map(option)
                }
            }
            let shortlist = eligible
            let result = best
            DispatchQueue.main.async {
                guard self.revision == id else {return}
                self.suggest.isEnabled = true
                self.reset.setTitle("退出",for:.normal)
                self.localList = result
                self.pool = shortlist
                if !self.remoteList.isEmpty {
                    self.compareButton.isHidden = result.isEmpty
                    return
                }
                guard !result.isEmpty else {
                    self.suggest.setTitle("重算",for:.normal)
                    let noAttitude = reference.pose == nil || reference.gravity == nil
                    let local = noAttitude ? "未取得手机姿态 · 请稳住后重算":"未找到能完整预览的构图 · 请调整取景后重算"
                    self.status.text = self.cloudInFlight ? "正在等待 AI 构图" :
                        (!forPlacement && mode == .local ? local:"未找到合适构图 · 请重新点选")
                    return
                }
                self.review.isHidden = !self.aiSwitch.isOn || shortlist.count < 2 || self.cloudInFlight
                self.renderOptions(result,forPlacement:forPlacement,reviewed:false)
                if let failure = self.lastFailure {self.status.text = failure;return}
                if self.cloudInFlight {
                    self.status.text = "本地方案已就绪 · AI 构图中，点选将停止等待"
                    return
                }
                if forPlacement {
                    self.status.text = "选一个人形预览 · 保持取景不动\n站位仅供构图参考，请确认脚下安全"
                    return
                }
                let name = result.first?.plan?.visual.anchors.first?.label ?? "主体"
                self.status.text = "已选"+name+" · 选构图或点画面换主体"
            }
        }
    }
    func renderOptions(_ result:[Option],forPlacement:Bool,reviewed:Bool){
        self.options = result
        // A replacement list (including a switch between AI and local) starts
        // at the best card; tapping a card keeps the user's scroll position.
        cardScroll.setContentOffset(.zero,animated:false)
        shotReason.text=result.first?.plan?.reason
        shotReason.isHidden=result.first?.plan?.subjectIds == nil
        if selectedSubject?.userSelected==true && !forPlacement {reset.setTitle("取消点选",for:.normal)}
        // Continue measuring the chosen subject while the photographer compares thumbnails.
        if !forPlacement,let seed = selectedSubject {
            let generation = previewGeneration
            queue.async {
                self.previewing = true
                self.scanGeneration = generation
                self.previewSeed = seed
                self.previewPoint = CGPoint(x:seed.feature.box.midX,y:seed.feature.box.midY)
            }
        }
        self.view.setNeedsLayout()
        self.reset.isHidden = false
        self.suggest.setTitle("重算",for:.normal)
        for tile in self.tiles {
            tile.isHidden = !result.indices.contains(tile.tag)
            if tile.isHidden { continue }
            let item = result[tile.tag]
            let photo = item.thumbnail
            let card = UIGraphicsImageRenderer(size:CGSize(width:78,height:78)).image { ctx in
                UIColor(white:0.10,alpha:1).setFill()
                ctx.fill(CGRect(x:0,y:0,width:78,height:78))
                let scale=min(78/photo.size.width,(forPlacement ? 60:78)/photo.size.height)
                let width=photo.size.width*scale,height=photo.size.height*scale
                photo.draw(in:CGRect(x:(78-width)/2,y:(78-height)/2,width:width,height:height))
            }
            tile.setBackgroundImage(card,for:.normal)
            let score = item.score.map { "\(Int((($0+1)*50).rounded())) 分" } ?? "未评分"
            tile.titleLabel?.numberOfLines = 2
            tile.titleLabel?.textAlignment = .center
            tile.titleLabel?.adjustsFontSizeToFitWidth = true
            tile.titleLabel?.minimumScaleFactor = 0.75
            let aiScore = item.plan?.score.map { "\(Int($0.rounded()))分" }
            let detail = item.estimated ? "示意" : (aiScore ?? (reviewed ? "第 \(tile.tag+1) 名" : score))
            let lens = item.plan.map {"\($0.visual.anchors.filter(\.required).count)目标"} ?? (scout?.needsUltra(item.framing) == true ? "0.5×" : "1×")
            tile.setTitle(forPlacement ? "\(item.framing.title)\n\(lens)" : "\(item.framing.title)\n\(lens) · \(detail)",for:.normal)
            if let plan=item.plan,plan.subjectIds != nil {
                let name="拍"+plan.visual.anchors.map(\.label).joined(separator:"和")
                let style=item.estimated ? "机位参考":plan.title
                tile.setTitle(name+"\n"+style+" · "+score,for:.normal)
                tile.accessibilityLabel=name+" · "+style+" · 预览美学 "+score
                tile.accessibilityHint=plan.reason
            } else {tile.accessibilityLabel=nil;tile.accessibilityHint=nil}
        }
        self.positionPreview()
        if result.count > LocalScene.visibleCardCount {
            view.layoutIfNeeded()
            cardScroll.flashScrollIndicators()
        }
    }
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white:0.045,alpha:1)
        preview.videoGravity = .resizeAspect
        frame.layer.addSublayer(preview)
        frame.addGestureRecognizer(UITapGestureRecognizer(target:self,action:#selector(selectSubject(_:))))
        for v in [frame,status,shutter,level] { view.addSubview(v) }
        configureStrip()
        setupPlacement()
        configureExpansion()
        setupDirect()
        review.setTitle("AI 复评",for:.normal)
        review.titleLabel?.font = .boldSystemFont(ofSize:14)
        review.tintColor = .systemYellow
        review.backgroundColor = UIColor.black.withAlphaComponent(0.68)
        review.layer.cornerRadius = 16
        review.addTarget(self,action:#selector(chooseJudge),for:.touchUpInside)
        review.isHidden = true
        view.addSubview(review)
        referenceThumbnail.isHidden = true
        referenceThumbnail.contentMode = .scaleAspectFill
        referenceThumbnail.clipsToBounds = true
        referenceThumbnail.layer.cornerRadius = 8
        referenceThumbnail.layer.borderWidth = 1
        referenceThumbnail.layer.borderColor = UIColor.white.withAlphaComponent(0.7).cgColor
        referenceThumbnail.isAccessibilityElement = true
        referenceThumbnail.accessibilityLabel = "目标构图参考"
        referenceThumbnail.accessibilityIdentifier = "referenceThumbnail"
        view.addSubview(referenceThumbnail)
        shotReason.font = .systemFont(ofSize:13,weight:.medium)
        shotReason.textColor = .white
        shotReason.backgroundColor = UIColor.black.withAlphaComponent(0.64)
        shotReason.numberOfLines=2;shotReason.textAlignment = .center;shotReason.isHidden=true
        shotReason.layer.cornerRadius=8;shotReason.clipsToBounds=true
        shotReason.accessibilityIdentifier="compositionReason"
        view.addSubview(shotReason)
        level.accessibilityIdentifier = "suggestion"
        level.font = .systemFont(ofSize:13,weight:.medium)
        level.textAlignment = .center
        level.layer.cornerRadius = 18
        level.clipsToBounds = true
        level.backgroundColor = UIColor.black.withAlphaComponent(0.65)
        level.isHidden = true
        status.textColor = .white
        status.textAlignment = .center
        status.numberOfLines = 2
        status.font = .systemFont(ofSize:15,weight:.medium)
        status.text = "轻点画面选主体 · 轻点快门拍照"
        shutter.backgroundColor = .white
        shutter.layer.cornerRadius = 34
        shutter.layer.borderColor = UIColor.darkGray.cgColor
        shutter.layer.borderWidth = 4
        shutter.accessibilityLabel = "拍摄"
        shutter.addTarget(self, action:#selector(tap), for:.touchUpInside)
#if DEBUG && !targetEnvironment(simulator)
        fieldTest = FieldTestController(camera:self)
#endif
#if DEBUG && targetEnvironment(simulator)
        status.accessibilityIdentifier = "hint"
        suggest.accessibilityIdentifier = "recommend"
        reset.accessibilityIdentifier = "exit"
        shutter.accessibilityIdentifier = "shutter"
        composeButton.accessibilityIdentifier = "step"
        for tile in tiles {tile.accessibilityIdentifier = "option"+String(tile.tag)}
        if replayEnabled {setupReplay();return}
#endif
        let nc = NotificationCenter.default
        nc.addObserver(self,selector:#selector(start),name:UIApplication.didBecomeActiveNotification,object:nil)
        nc.addObserver(self,selector:#selector(stop),name:UIApplication.willResignActiveNotification,object:nil)
        AVCaptureDevice.requestAccess(for:.video) { ok in
            guard ok else { self.show("请在设置中允许相机访问"); return }
            PHPhotoLibrary.requestAuthorization(for:.addOnly) { permission in
                guard permission == .authorized || permission == .limited else { self.show("请允许添加照片，授权后重新打开"); return }
                self.queue.async { self.setup() }
            }
        }
    }
    override func viewDidLayoutSubviews(){
        super.viewDidLayoutSubviews()
        let r = view.safeAreaLayoutGuide.layoutFrame
        let w = min(r.width,(r.height-226)*0.75)
        frame.frame = CGRect(x:r.midX-w/2,y:r.midY-w*2/3-66,width:w,height:w*4/3)
        if steering == nil,let seed = selectedSubject,!outline.isHidden {showSubject(seed)}
        positionPreview()
        if !guideSegments.isEmpty {layoutGuides()}
        composeButton.frame = CGRect(x:frame.frame.minX+10,y:frame.frame.minY+10,width:80,height:40)
        compareButton.frame = CGRect(x:frame.frame.minX+10,y:frame.frame.minY+10,width:80,height:40)
        referenceThumbnail.frame = CGRect(x:frame.frame.maxX-67,y:frame.frame.minY+10,width:57,height:76)
        shotReason.frame=CGRect(x:frame.frame.minX+12,y:frame.frame.minY+90,width:w-24,height:38)
        review.frame = CGRect(x:frame.frame.maxX-96,y:frame.frame.minY+10,width:86,height:40)
        layoutOptionStrip(width:w,midX:r.midX,y:frame.frame.maxY+7)
        level.frame = CGRect(x:r.midX-112,y:frame.frame.maxY-54,width:224,height:36)
        status.frame = CGRect(x:0,y:frame.frame.minY-48,width:r.width,height:46)
        let left = r.midX - r.width*0.33
        expand.center = CGPoint(x:left,y:frame.frame.maxY+129)
        expandLabel.frame = CGRect(x:left-42,y:frame.frame.maxY+90,width:84,height:20)
        let right = r.midX + r.width*0.33
        aiSwitch.center = CGPoint(x:right,y:expand.center.y)
        aiLabel.frame = CGRect(x:right-42,y:expandLabel.frame.minY,width:84,height:20)
        lensLabel.frame = CGRect(x:r.midX-46,y:frame.frame.minY+15,width:92,height:30)
        shutter.frame = CGRect(x:r.midX-34,y:frame.frame.maxY+84,width:68,height:68)
#if DEBUG
        fieldTest?.layout()
#endif
    }
    private func layoutOptionStrip(width:CGFloat,midX:CGFloat,y:CGFloat) {
        let visible = min(options.count,LocalScene.visibleCardCount)
        let buttons = actionStrip.arrangedSubviews.filter{!$0.isHidden}.count
        // Reserve the three AI slots so adding a card does not move a button
        // the user could already be about to tap.
        let cardSlots = showingCloud && options.first?.plan?.subjectIds != nil ? LocalScene.visibleCardCount:visible
        let slots = CGFloat(max(1,cardSlots+buttons)),gap = actionStrip.spacing
        let rowWidth = visible == 0 ? width:min(width,slots*(66+gap)-gap)
        let step = (rowWidth+gap)/slots, left = midX-rowWidth/2
        let actionsX = CGFloat(cardSlots)*step
        cardScroll.isHidden = visible == 0
        cardScroll.frame = CGRect(x:left,y:y,width:max(0,actionsX-gap),height:66)
        for tile in tiles where tile.tag < options.count {
            tile.frame = CGRect(x:CGFloat(tile.tag)*step,y:0,width:max(0,step-gap),height:66)
        }
        cardScroll.contentSize = CGSize(width:max(0,CGFloat(options.count)*step-gap),height:66)
        actionStrip.frame = CGRect(x:left+actionsX,y:y,width:rowWidth-actionsX,height:66)
    }
    func show(_ message:String) { DispatchQueue.main.async { self.status.text = message } }
    @objc func start() { queue.async {
        self.active = true
        guard !self.session.inputs.isEmpty, !self.session.outputs.isEmpty else {return}
        self.analysisEpoch += 1
        self.session.startRunning()
        DispatchQueue.main.async { self.startAngles() }
    }}
    func resetAfterResume() {
        guard needsResumeReset,shutter.isEnabled,UIApplication.shared.applicationState == .active else {return}
        needsResumeReset = false
        originalView()
    }
    func startAngles() {
        resetAfterResume()
        guard UIApplication.shared.applicationState == .active, motion.isDeviceMotionAvailable,
              !motion.isDeviceMotionActive else { return }
        angles = AngleGuide()
        motion.deviceMotionUpdateInterval = 0.1
        motion.startDeviceMotionUpdates(to:.main) { [weak self] sample,_ in
            guard let self, self.motion.isDeviceMotionActive, let g = sample?.gravity else { return }
            let (label,correction) = self.angles.read(x:g.x,y:g.y,z:g.z)
            // Do not force leveling for a steep overhead composition.
            self.roll = CGFloat(atan2(g.x,-g.y).remainder(dividingBy: .pi/2))
            self.tiltHint = correction && abs(g.z) < 0.866 ?
                (label.contains("左") ? "↶ 手机顶部往左偏一点" : "↷ 手机顶部往右偏一点") : nil
        }
    }
    @objc func stop() {
#if DEBUG
        fieldTest?.resetSelection()
#endif
        stopReview()
        revision += 1
        queue.async { self.pending = nil }
        reset.setTitle("退出",for:.normal)
        suggest.isEnabled = true
        needsResumeReset = true
        tiltHint = nil
        motion.stopDeviceMotionUpdates()
        level.isHidden = true
        queue.async {
        self.pending = nil
        self.analysisEpoch += 1
        self.active = false
        self.session.stopRunning()
    }}
    func setup(){
        let video = AVCaptureVideoDataOutput()
        video.alwaysDiscardsLateVideoFrames = true
        session.sessionPreset = .photo
        guard let cam = AVCaptureDevice.default(.builtInWideAngleCamera,for:.video,position:.back),
              let input = try? AVCaptureDeviceInput(device:cam),session.canAddInput(input) else {show("后置相机不可用");return}
        session.addInput(input)
        guard session.canAddOutput(photo) else {show("无法拍照");return}
        session.addOutput(photo)
        guard session.canAddOutput(video) else {show("取景分析不可用");return}
        session.addOutput(video)
        photo.maxPhotoQualityPrioritization = .quality
        mainSpan = Camera.span(cam)
        setPhotoSize(cam)
        if !prepare(cam,zoom:1) {show("自动调整受限 · 可按当前画面拍摄")}
        let supportsWide = AVCaptureDevice.default(.builtInUltraWideCamera,for:.video,position:.back) != nil
        DispatchQueue.main.async {
            self.expand.isEnabled = supportsWide
            if !supportsWide {self.expand.isOn = false;self.expandLabel.text = "无超广角"}
        }
        if video.availableVideoPixelFormatTypes.contains(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange) {
            video.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
        }
        video.setSampleBufferDelegate(self,queue:queue)
        for output in [video as AVCaptureOutput,photo] {
            if let c = output.connection(with:.video),c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
        }
        DispatchQueue.main.async {
            if let c = self.preview.connection,c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            if UIApplication.shared.applicationState == .active {self.start()}
        }
    }
    // Keep one outstanding frame. Vision and pixel reads must never hold up
    // session reconfiguration or a manual shutter request.
    private var lastPet:(time:Double,epoch:Int,pet:PetDetection)?
    let analysis = DispatchQueue(label:"aim.vision",qos:.userInitiated,autoreleaseFrequency:.workItem)
    var analyzing = false
    var analysisEpoch = 0
    var livePlacement:Placement?
    var subjectLock = SubjectLock()
    var motionPoint:CGPoint?
    var motionTime = 0.0
    var movingUntil = 0.0
    var motionSamples = 0
    var shortExposure = false

    struct Observation {
        let faces:[CGRect]
        let bodies:[CGRect]
        let saliency:CGRect?
        let light:[UInt8]
        let pose:simd_quatd?
        let turning:Bool
        let anchors:[String:CGRect]
        let angles:CameraAngles?
        let gravity:SIMD3<Double>?
        let portrait:PortraitReading?
    }

    func captureOutput(_ output: AVCaptureOutput,didOutput sample:CMSampleBuffer,from connection:AVCaptureConnection){
        let now = CACurrentMediaTime()
        guard active,!busy,!analyzing,now >= settleUntil,now-lastTime > 0.12,
              let pixels = CMSampleBufferGetImageBuffer(sample) else {return}
        lastTime = now
        analyzing = true
        let epoch = analysisEpoch, placing = livePlacement != nil
        let activeTracker = tracker
        let scan = previewing && !placing && activeTracker == nil && now-lastScan >= 0.42
        let touch = previewPoint, prior = previewSeed
        let span = currentDevice.map {Camera.span($0)/$0.videoZoomFactor} ?? mainSpan
        let wide = usingWide, main = mainSpan
        if scan {lastScan = now}
        let raw=motion.deviceMotion, fresh=freshMotion(raw)
        let motionSample = activeTracker?.plan.localView == nil ? raw:fresh
        let gravity = fresh.map{SIMD3($0.gravity.x,$0.gravity.y,$0.gravity.z)}
        let pose = Camera.attitude(motionSample)
        let turning = motionSample.map {abs($0.rotationRate.x)+abs($0.rotationRate.y)+abs($0.rotationRate.z) > 0.12} ?? false
        analysis.async {
            let faces = VNDetectFaceRectanglesRequest()
            let handler = VNImageRequestHandler(cvPixelBuffer:pixels,orientation:.up)
            func top(_ b:CGRect) -> CGRect {
                CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)
            }
            var bodies = [CGRect]()
            if scan || placing || activeTracker?.plan.needsBodies == true {
                let human = VNDetectHumanRectanglesRequest()
                human.upperBodyOnly = false
                try? handler.perform([faces,human])
                bodies = HumanDetection.boxes(human,handler:handler,threshold:0.5,search:scan || activeTracker?.plan.needsBodies == true)
            } else {try? handler.perform([faces])}
            let people = (faces.results ?? []).map{top($0.boundingBox)}
            var saliency:CGRect?
            if activeTracker == nil && !placing && people.isEmpty {
                let attention = VNGenerateAttentionBasedSaliencyImageRequest()
                try? handler.perform([attention])
                saliency = attention.results?.first?.salientObjects?.first.map{top($0.boundingBox)}
            }
            let light = self.luminance(pixels)
            let recent = self.lastPet.flatMap { $0.epoch == epoch && now-$0.time < 0.65 ? $0.pet:nil }
            let pets = (scan && (prior == nil || prior?.feature.kind == .animal)) || activeTracker?.plan.visual.anchors.contains(where:{$0.kind == .animal}) == true
                ? PetDetection.detect(handler,mirrored:{ VNImageRequestHandler(cvPixelBuffer:pixels,orientation:.upMirrored) },previous:recent) : []
            if pets.count == 1 {self.lastPet = (now,epoch,pets[0])}
            else if pets.count > 1 {self.lastPet = nil}
            let measured:SubjectSeed? = {
                guard scan else {return nil}
                let scout = Scout(ultra:wide,span:span,mainSpan:main,
                    aspect:CGFloat(CVPixelBufferGetWidth(pixels))/CGFloat(CVPixelBufferGetHeight(pixels)),
                    pose:pose,luma:light)
                let hit = SubjectSeed.detect(CIImage(cvPixelBuffer:pixels),frame:scout,faces:people,
                    bodies:bodies,pets:pets,tap:prior == nil ? touch:nil,prior:prior)
                return hit.map {SubjectSeed(feature:$0,scout:scout,userSelected:prior?.userSelected ?? (touch != nil))}
            }()
            let boxes = activeTracker?.update(light:light,pose:pose,faces:people,bodies:bodies,pets:pets,image:CIImage(cvPixelBuffer:pixels)) ?? [:]
            let livePortrait:PortraitReading? = {
                guard let plan = activeTracker?.plan,plan.composition == "thirds",
                      let a = plan.visual.anchors.first,a.kind == .person || a.kind == .face,
                      let box = boxes[a.id] else {return nil}
                return PortraitReading.measure(handler,box:box,isFace:a.kind == .face)
            }()
            let angles = motionSample.map {CameraAngles(x:$0.gravity.x,y:$0.gravity.y,z:$0.gravity.z)}
            let frame = Observation(faces:people,bodies:bodies,saliency:saliency,
                light:light,pose:pose,turning:turning,anchors:boxes,angles:angles,gravity:gravity,portrait:livePortrait)
            self.queue.async {
                self.analyzing = false
                guard epoch == self.analysisEpoch,self.active,!self.busy,
                      CACurrentMediaTime()-now < 0.8 else {return}
                if scan && self.previewing {
                    let manual = touch != nil
                    if measured != nil || !manual {self.previewSeed = measured}
                    let generation = self.scanGeneration
                    DispatchQueue.main.async {
                        guard generation == self.previewGeneration,self.presentedViewController == nil,
                              self.steering == nil,self.suggest.isEnabled,
                              self.shutter.isEnabled,!self.planning else {return}
                        if !self.options.isEmpty {
                            if let measured {self.showSubject(measured)} else {self.hideFrames()}
                            return
                        }
                        guard !self.cloudInFlight else {return}
                        let changed = (self.selectedSubject == nil) != (measured == nil)
                        self.showSubject(measured)
                        self.subjectUnavailable = manual && measured == nil
                        if measured != nil && changed {self.status.text = "白框是主体 · 点画面可更换"}
                        if manual && measured == nil {
                            self.status.text = prior == nil ? "未识别主体 · 请点物体内部" : "正在寻找已选主体"
                        } else if changed && measured == nil {self.status.text = "点选主体或直接推荐构图"}
                    }
                }
                self.consume(frame,pixels:pixels,now:now)
            }
        }
    }

    func consume(_ frame:Observation,pixels:CVPixelBuffer,now:Double) {
        lastCompositionFrame=(frame,now)
        let faces = frame.faces
        let union = faces.reduce(CGRect.null){$0.union($1)}
        let person = livePlacement.flatMap{subjectLock.select(frame.bodies,target:$0.box)}
        var focus:CGRect?,current:CGRect?
        if let tracker {
            let primary = tracker.plan.visual.anchors[0]
            current = frame.anchors[primary.id]
            focus = current
            if primary.kind == .person,let subject = current {
                focus = SubjectLock.face(for:subject,in:faces) ?? SubjectLock.head(of:subject)
            }
        } else if livePlacement != nil {
            if let person {
                focus = SubjectLock.face(for:person,in:faces) ?? SubjectLock.head(of:person)
            }
            current = person
        } else {
            current = union.isNull ? frame.saliency : union
            if previewing,let selected = previewSeed?.feature {
                focus = selected.kind == .person ? (SubjectLock.face(for:selected.box,in:faces) ?? selected.box) : selected.box
            } else {focus = faces.max(by:{$0.width < $1.width}) ?? current}
        }
        let idleKind = previewing ? previewSeed?.feature.kind : nil
        let portrait = tracker?.plan.visual.anchors.first?.human ??
            (idleKind == nil ? (livePlacement != nil || !faces.isEmpty) : (idleKind == .face || idleKind == .person))
        if frame.turning || (portrait && focus == nil) {
            biasSampled = false
            adjustmentDeadline = max(adjustmentDeadline,now+0.2)
            motionPoint = nil
            motionSamples = 0
        } else {
            if let box = focus {
                let point = CGPoint(x:box.midX,y:box.midY)
                if let old = motionPoint, now-motionTime < 0.45 {
                    let speed = hypot(old.x-point.x,old.y-point.y)/max(0.05,now-motionTime)
                    motionSamples = speed > 0.12 && speed < 1.6 ? motionSamples+1 : 0
                    if motionSamples >= 2 {movingUntil = now+1.1}
                }
                motionPoint = point
                motionTime = now
            } else {motionPoint = nil;motionSamples = 0}
            meter(frame.light,at:focus,face:portrait,now:now)
        }
        let device = currentDevice
        let cameraWaits = CameraWait.active(tuningFailed:tuningFailed,biasSampled:biasSampled,settling:now < adjustmentDeadline,
            focusing:device?.isAdjustingFocus == true,exposing:device?.isAdjustingExposure == true,
            whiteBalancing:device?.isAdjustingWhiteBalance == true)
        if let id = pending {
            if now-requestedAt > 12 {
                pending = nil
                DispatchQueue.main.async {
                    guard self.revision == id else { return }
                    self.suggest.isEnabled = true
                    self.reset.setTitle("退出",for:.normal)
                    self.status.text = "画面持续变化 · 稳住后可重试"
                }
                return
            }
            guard stability.ready(frame.light,time:now,rotating:frame.turning) else { return }
            pending = nil
            DispatchQueue.main.async {
                if self.revision == id {self.status.text = "画面已稳定 · 正在比较构图…"}
            }
            rank(id,pixels:pixels,subject:current,observation:frame,forPlacement:pendingPlacement)
            return
        }
        let detected = current
        DispatchQueue.main.async {
            self.steer(detected,face:!faces.isEmpty,pose:frame.pose,cameraWaits:cameraWaits,light:frame.light,turning:frame.turning,time:now,anchors:frame.anchors,angles:frame.angles,portrait:frame.portrait)
        }
    }
    @objc func tap(){
#if DEBUG && targetEnvironment(simulator)
        if replayEnabled {replayCapture();return}
#endif
        let beforeCapture:((AVCaptureDevice,Scout.CropReadback?)->Void)?
#if DEBUG
        if let capture=fieldTest?.capture(at:CACurrentMediaTime()) {
            beforeCapture={ [unowned self] device,crop in
                let zoom=Double(crop?.actualZoom ?? device.videoZoomFactor)
                let sample=self.freshMotion(self.motion.deviceMotion)
                let angles=sample.map{CameraAngles(x:$0.gravity.x,y:$0.gravity.y,z:$0.gravity.z)}
                let viewError=self.tracker?.plan.localView?.error(at:Self.attitude(sample))
                self.fieldCapture=(capture,.init(lens:device.deviceType.rawValue,deviceZoom:zoom,
                    equivalentZoom:zoom*(self.usingWide ? 0.5:1),shutterTime:Date(),
                    requestedDeviceZoom:crop.map{Double($0.requestedZoom)},actualCropWidth:crop.map{Double($0.actualWidth)},
                    viewError:viewError,pitch:angles?.pitch,rollDegrees:angles?.roll))
            }
        } else {beforeCapture=nil}
#else
        beforeCapture=nil
#endif
        level.isHidden = true
        controls(false)
        stopReview()
        revision += 1
        queue.async { self.pending = nil }
        reset.setTitle("退出",for:.normal)
        suggest.isEnabled = true
        queue.async {
            self.pending = nil
            guard self.active,self.session.isRunning,!self.busy else {
                DispatchQueue.main.async {self.controls(true)}
                return
            }
            self.shoot(beforeCapture)
        }
    }
    func shoot(_ beforeCapture:((AVCaptureDevice,Scout.CropReadback?)->Void)?){
        do {
            try captureStill(beforeCapture)
            show("正在成片…")
        } catch {
            DispatchQueue.main.async {
                self.controls(true)
                if error as? ShutterError == .cropChanged {
                    self.clearSteering(); self.selectGuides(nil); self.positionPreview()
                }
                self.status.text = error.localizedDescription
            }
        }
    }
    enum ShutterError: LocalizedError {
        case unavailable, cropChanged
        var errorDescription:String? {
            switch self {
            case .cropChanged:return "镜头未达到推荐倍率 · 未拍摄，请重选构图"
            case .unavailable:return "相机尚未就绪或快门正忙"
            }
        }
    }
    // Capture queue: the very same readback authorizes the shutter and goes into the field report.
    func captureStill(_ beforeCapture:((AVCaptureDevice,Scout.CropReadback?)->Void)?) throws {
        guard session.isRunning,active,!busy,let device=currentDevice else {throw ShutterError.unavailable}
        var reading:Scout.CropReadback?
        if let tracker,tracker.plan.preview.type == "crop" {
            reading=Self.readCrop(tracker.plan.framing,from:tracker.shot.reference,on:device)
            guard reading != nil else {throw ShutterError.cropChanged}
        }
        analysisEpoch += 1
        busy = true
        let settings = photo.availablePhotoCodecTypes.contains(.hevc) ?
            AVCapturePhotoSettings(format:[AVVideoCodecKey:AVVideoCodecType.hevc]) : AVCapturePhotoSettings()
        settings.maxPhotoDimensions = photo.maxPhotoDimensions
        settings.photoQualityPrioritization = .quality
        activeShutterID = settings.uniqueID
#if DEBUG
        fieldCapture=nil
#endif
        beforeCapture?(device,reading)
        photo.capturePhoto(with:settings,delegate:self)
    }
    func photoOutput(_ output:AVCapturePhotoOutput,didFinishCaptureFor settings:AVCaptureResolvedPhotoSettings,error:Error?) {
        if error != nil {finish(false,id:settings.uniqueID)}
    }
    func finish(_ ok:Bool,id:Int64){
        queue.async {
            guard self.busy,self.activeShutterID == id else {return}
            self.busy = false
#if DEBUG
            self.fieldCapture=nil
#endif
            DispatchQueue.main.async {
                self.controls(true)
                self.resetAfterResume()
                self.holdHintUntil = CACurrentMediaTime()+1.6
                self.status.text = ok ? "已保存 · 轻点快门再拍" : "保存失败 · 请检查相册权限"
            }
        }
    }
    func photoOutput(_ output:AVCapturePhotoOutput,didFinishProcessingPhoto shot:AVCapturePhoto,error:Error?){
        let id = shot.resolvedSettings.uniqueID
        queue.async {
            guard self.busy,self.activeShutterID==id else {return}
            // Save the processed still directly, with native metadata and no
            // second JPEG encode or post-capture crop of the scouting window.
            guard error == nil,let data = shot.fileDataRepresentation() else {self.finish(false,id:id);return}
#if DEBUG
            let field=self.fieldCapture
#endif
            Self.saveStill(data) { ok in
#if DEBUG
                if let (capture,shutter)=field {DispatchQueue.main.async {
                    self.fieldTest?.save(capture,shutter:shutter,photo:data,savedToAlbum:ok)
                }}
#endif
                self.finish(ok,id:id)
            }
        }
    }
    static func saveStill(_ data: Data, completion: @escaping (Bool) -> Void) {
        PHPhotoLibrary.shared().performChanges({
            PHAssetCreationRequest.forAsset().addResource(with:.photo,data:data,options:nil)
        }) { ok,_ in completion(ok) }
    }
}
