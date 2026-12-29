# Aim 源码索引

从功能入口往下读，或搜索类型名、方法名、状态变量名。
覆盖 43 个源码与脚本文件，定位到 1302 个声明。Swift 取自语法树，含扩展和模拟器条件分支；Python 收录类、函数、方法；Shell 提供文件入口。不收录函数内局部符号、照片、测试产物和索引工具自身。

[相机流程图](Photography/camera-flow.md) · [机器可读索引](code-index.json)

## 按功能跳转

箭头表示建议阅读顺序；跨帧、队列和网络的步骤不一定直接互调。

| 想看什么 | 从左到右阅读 |
| --- | --- |
| 打开相机 | [App.application](../Aim/Camera.swift#L57) → [Camera.viewDidLoad](../Aim/Camera.swift#L1692) → [Camera.setup](../Aim/Camera.swift#L1862) → [Camera.captureOutput](../Aim/Camera.swift#L1921) |
| 点选红车 / 自动发现 | [Camera.selectSubject](../Aim/Camera.swift#L1422) → [Camera.startPreview](../Aim/Camera.swift#L776) → [SubjectSeed.detect](../Aim/Photography.swift#L1149) → [Camera.showSubject](../Aim/Camera.swift#L792) |
| 稳住后推荐 | [Camera.chooseRecommendation](../Aim/Camera.swift#L368) → [Camera.recommend](../Aim/Camera.swift#L1445) → [Camera.consume](../Aim/Camera.swift#L2015) → [Camera.rank](../Aim/Camera.swift#L1494) |
| 选择模型与思考强度 | [Camera.configureOpenAI](../Aim/Camera.swift#L235) → [PhoneAI.Effort.choices](../Aim/Guide.swift#L777) → [PhoneAI.Selection.save](../Aim/Guide.swift#L796) → [Camera.prepareRequest](../Aim/Camera.swift#L147) → [PhoneAI.request](../Aim/Guide.swift#L805) |
| 并发 AI 提案到方案卡 | [CompositionFrame.context](../Aim/Composition.swift#L63) → [CompositionFrame.preferredWidth](../Aim/Composition.swift#L46) → [Camera.sendScene](../Aim/Camera.swift#L413) → [Camera.startRequests](../Aim/Camera.swift#L173) → [PhoneAI.request](../Aim/Guide.swift#L805) → [CompositionFrame.cards](../Aim/Composition.swift#L111) → [CompositionBatch.receive](../Aim/Composition.swift#L215) → [Camera.receiveScene](../Aim/Camera.swift#L468) → [Camera.renderOptions](../Aim/Camera.swift#L1635) |
| 本地推荐 / AI 复评 | [LocalScene.select](../Aim/Photography.swift#L895) → [LocalScene.ranked](../Aim/Photography.swift#L1007) → [Camera.sendReview](../Aim/Camera.swift#L528) |
| 本地转向、调平与预览 | [Camera.rank](../Aim/Camera.swift#L1494) → [LocalView.init](../Aim/LocalView.swift#L24) → [LocalView.render](../Aim/LocalView.swift#L99) → [LocalScene.plan](../Aim/Photography.swift#L929) → [MultiGuide.update](../Aim/Photography.swift#L506) → [LocalView.error](../Aim/LocalView.swift#L133) |
| 推荐人物站位 | [Camera.planShot](../Aim/Camera.swift#L603) → [Camera.standingOptions](../Aim/Camera.swift#L731) → [Placement.views](../Aim/Guide.swift#L989) |
| 选卡、变焦、跟踪 | [Camera.pickConfirmed](../Aim/Camera.swift#L1402) → [Camera.beginShot](../Aim/Camera.swift#L1001) → [Camera.prepareCrop](../Aim/Camera.swift#L976) → [Scout.cropLenses](../Aim/Guide.swift#L354) → [AnchorTracker.update](../Aim/Photography.swift#L397) → [MultiGuide.update](../Aim/Photography.swift#L506) → [Camera.steer](../Aim/Camera.swift#L1095) |
| 普通物体失跟后找回 | [AnchorTracker.update](../Aim/Photography.swift#L397) → [ObjectTrack.measure](../Aim/Photography.swift#L337) → [SubjectSeed.foregroundBoxes](../Aim/Photography.swift#L1118) → [ObjectTrack.appearance](../Aim/Photography.swift#L319) → [Camera.drawFrames](../Aim/Camera.swift#L707) |
| 快门到相册 | [Camera.tap](../Aim/Camera.swift#L2088) → [Camera.shoot](../Aim/Camera.swift#L2125) → [Camera.captureStill](../Aim/Camera.swift#L2149) → [Camera.photoOutput(_:didFinishProcessingPhoto:error:)](../Aim/Camera.swift#L2187) |
| Debug 实拍记录 | [Camera.recordFieldSelection](../Aim/Camera.swift#L1067) → [FieldTestController.selected](../Aim/FieldTest.swift#L84) → [FieldTestController.observed](../Aim/FieldTest.swift#L99) → [FieldTestController.capture](../Aim/FieldTest.swift#L121) → [Camera.tap](../Aim/Camera.swift#L2088) → [FieldTestController.save](../Aim/FieldTest.swift#L131) → [FieldLibrary.save](../Aim/FieldTrial.swift#L158) → [FieldTrial.archive](../Aim/FieldTrial.swift#L114) |
| 取消与过期回包 | [Camera.cancelSelection](../Aim/Camera.swift#L1331) → [Camera.originalView](../Aim/Camera.swift#L1346) → [Camera.revision](../Aim/Camera.swift#L1160) → [Camera.stopReview](../Aim/Camera.swift#L491) |
| 模拟器与实拍回放 | [Camera.replayRecommend](../Aim/Replay.swift#L147) → [Camera.replayTick](../Aim/Replay.swift#L206) → [ReplayTests.testDiscoveryAndManualIntent](../AimUITests/ReplayTests.swift#L122) → [DiscoveryStudy.run](../Tests/Subject/Tap/DiscoveryStudy.swift#L9) → [AIStudy.evaluate](../Tests/Subject/Tap/AIStudy.swift#L18) |

## 常用状态

| 符号 | 看它能回答什么 |
| --- | --- |
| [Camera.selectedSubject](../Aim/Camera.swift#L751) | 当前白框属于谁？ |
| [SubjectSeed.userSelected](../Aim/Photography.swift#L1101) | 这是谁选的：用户还是自动扫描？ |
| [Camera.pending](../Aim/Camera.swift#L806) | 哪次推荐正在等待稳定帧？ |
| [Camera.revision](../Aim/Camera.swift#L1160) | 这次异步结果还属于当前操作吗？ |
| [PhotoPlan.subjectIds](../Aim/Photography.swift#L110) | 这张 AI 卡要求拍哪几个主体？ |
| [Camera.steering](../Aim/Camera.swift#L1059) | 当前执行的是哪个镜头和取景目标？ |

## 按文件查声明

按文件展开；方法保留参数标签，同名回调可分别定位。

### [Aim/Camera.swift](../Aim/Camera.swift)

<details><summary>257 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 13 | class | [EffortPicker](../Aim/Camera.swift#L13) |
| 14 | var | [EffortPicker.field](../Aim/Camera.swift#L14) |
| 15 | var | [EffortPicker.model](../Aim/Camera.swift#L15) |
| 15 | var | [EffortPicker.options](../Aim/Camera.swift#L15) |
| 16 | var | [EffortPicker.drafts](../Aim/Camera.swift#L16) |
| 17 | init | [EffortPicker.init(field:model:)](../Aim/Camera.swift#L17) |
| 30 | init | [EffortPicker.init(coder:)](../Aim/Camera.swift#L30) |
| 31 | func | [EffortPicker.selection(for:)](../Aim/Camera.swift#L31) |
| 35 | func | [EffortPicker.modelEdited(_:)](../Aim/Camera.swift#L35) |
| 38 | func | [EffortPicker.show(_:)](../Aim/Camera.swift#L38) |
| 46 | func | [EffortPicker.numberOfComponents(in:)](../Aim/Camera.swift#L46) |
| 47 | func | [EffortPicker.pickerView(_:numberOfRowsInComponent:)](../Aim/Camera.swift#L47) |
| 48 | func | [EffortPicker.pickerView(_:titleForRow:forComponent:)](../Aim/Camera.swift#L48) |
| 49 | func | [EffortPicker.pickerView(_:didSelectRow:inComponent:)](../Aim/Camera.swift#L49) |
| 52 | func | [EffortPicker.textField(_:shouldChangeCharactersIn:replacementString:)](../Aim/Camera.swift#L52) |
| 55 | class | [App](../Aim/Camera.swift#L55) |
| 56 | var | [App.window](../Aim/Camera.swift#L56) |
| 57 | func | [App.application(_:didFinishLaunchingWithOptions:)](../Aim/Camera.swift#L57) |
| 65 | class | [Camera](../Aim/Camera.swift#L65) |
| 66 | let | [Camera.photo](../Aim/Camera.swift#L66) |
| 66 | let | [Camera.session](../Aim/Camera.swift#L66) |
| 67 | var | [Camera.activeShutterID](../Aim/Camera.swift#L67) |
| 68 | let | [Camera.queue](../Aim/Camera.swift#L68) |
| 69 | let | [Camera.frame](../Aim/Camera.swift#L69) |
| 69 | let | [Camera.shutter](../Aim/Camera.swift#L69) |
| 69 | let | [Camera.status](../Aim/Camera.swift#L69) |
| 71 | var | [Camera.fieldTest](../Aim/Camera.swift#L71) |
| 72 | var | [Camera.fieldCapture](../Aim/Camera.swift#L72) |
| 74 | var | [Camera.preview](../Aim/Camera.swift#L74) |
| 75 | var | [Camera.active](../Aim/Camera.swift#L75) |
| 75 | var | [Camera.busy](../Aim/Camera.swift#L75) |
| 75 | var | [Camera.lastTime](../Aim/Camera.swift#L75) |
| 76 | let | [Camera.motion](../Aim/Camera.swift#L76) |
| 77 | let | [Camera.level](../Aim/Camera.swift#L77) |
| 79 | let | [Camera.replayEnabled](../Aim/Camera.swift#L79) |
| 80 | var | [Camera.replay](../Aim/Camera.swift#L80) |
| 81 | let | [Camera.replayView](../Aim/Camera.swift#L81) |
| 83 | var | [Camera.angles](../Aim/Camera.swift#L83) |
| 84 | let | [Camera.ci](../Aim/Camera.swift#L84) |
| 85 | struct | [Camera.Option](../Aim/Camera.swift#L85) |
| 86 | let | [Camera.Option.framing](../Aim/Camera.swift#L86) |
| 87 | let | [Camera.Option.score](../Aim/Camera.swift#L87) |
| 88 | let | [Camera.Option.thumbnail](../Aim/Camera.swift#L88) |
| 89 | var | [Camera.Option.plan](../Aim/Camera.swift#L89) |
| 90 | var | [Camera.Option.estimated](../Aim/Camera.swift#L90) |
| 91 | var | [Camera.Option.placement](../Aim/Camera.swift#L91) |
| 92 | var | [Camera.Option.portrait](../Aim/Camera.swift#L92) |
| 94 | var | [Camera.Option.fieldOrigin](../Aim/Camera.swift#L94) |
| 97 | enum | [Camera.DeviceKey](../Aim/Camera.swift#L97) |
| 98 | let | [Camera.DeviceKey.query](../Aim/Camera.swift#L98) |
| 103 | func | [Camera.DeviceKey.read()](../Aim/Camera.swift#L103) |
| 110 | func | [Camera.DeviceKey.save(_:)](../Aim/Camera.swift#L110) |
| 119 | func | [Camera.DeviceKey.remove()](../Aim/Camera.swift#L119) |
| 124 | func | [Camera.makeRequest(_:_:_:gateway:token:candidateKey:selection:)](../Aim/Camera.swift#L124) |
| 142 | let | [Camera.encoding](../Aim/Camera.swift#L142) |
| 143 | var | [Camera.cloudRevision](../Aim/Camera.swift#L143) |
| 144 | var | [Camera.cloudTasks](../Aim/Camera.swift#L144) |
| 145 | var | [Camera.compositionBatch](../Aim/Camera.swift#L145) |
| 146 | var | [Camera.cloudInFlight](../Aim/Camera.swift#L146) |
| 147 | func | [Camera.prepareRequest(_:provider:mode:images:candidateKey:selection:completion:)](../Aim/Camera.swift#L147) |
| 170 | class | [Camera.NoRedirect](../Aim/Camera.swift#L170) |
| 171 | func | [Camera.NoRedirect.urlSession(_:task:willPerformHTTPRedirection:newRequest:completionHandler:)](../Aim/Camera.swift#L171) |
| 173 | func | [Camera.startRequests(_:provider:probe:model:completion:)](../Aim/Camera.swift#L173) |
| 196 | func | [Camera.failure(_:_:_:)](../Aim/Camera.swift#L196) |
| 211 | func | [Camera.enableAI(_:)](../Aim/Camera.swift#L211) |
| 216 | func | [Camera.checkConnection(candidateKey:selection:enableOnSuccess:)](../Aim/Camera.swift#L216) |
| 234 | func | [Camera.editAIKey()](../Aim/Camera.swift#L234) |
| 235 | func | [Camera.configureOpenAI(settings:)](../Aim/Camera.swift#L235) |
| 309 | let | [Camera.composeButton](../Aim/Camera.swift#L309) |
| 310 | let | [Camera.compareButton](../Aim/Camera.swift#L310) |
| 311 | let | [Camera.shotReason](../Aim/Camera.swift#L311) |
| 312 | var | [Camera.localList](../Aim/Camera.swift#L312) |
| 313 | var | [Camera.remoteList](../Aim/Camera.swift#L313) |
| 314 | var | [Camera.lastFailure](../Aim/Camera.swift#L314) |
| 315 | var | [Camera.remoteModel](../Aim/Camera.swift#L315) |
| 316 | var | [Camera.showingCloud](../Aim/Camera.swift#L316) |
| 317 | func | [Camera.clearComparison()](../Aim/Camera.swift#L317) |
| 326 | func | [Camera.toggleSource()](../Aim/Camera.swift#L326) |
| 337 | func | [Camera.setupDirect()](../Aim/Camera.swift#L337) |
| 349 | var | [Camera.hasAIKey](../Aim/Camera.swift#L349) |
| 355 | func | [Camera.changeAI()](../Aim/Camera.swift#L355) |
| 361 | func | [Camera.setAIEnabled(_:)](../Aim/Camera.swift#L361) |
| 368 | func | [Camera.chooseRecommendation()](../Aim/Camera.swift#L368) |
| 376 | func | [Camera.chooseComposition()](../Aim/Camera.swift#L376) |
| 390 | func | [Camera.publishDirect(_:model:issue:)](../Aim/Camera.swift#L390) |
| 408 | func | [Camera.showSceneStatus()](../Aim/Camera.swift#L408) |
| 413 | func | [Camera.sendScene(_:_:intent:angles:portrait:)](../Aim/Camera.swift#L413) |
| 468 | func | [Camera.receiveScene(_:focus:card:issue:intent:selection:)](../Aim/Camera.swift#L468) |
| 488 | let | [Camera.review](../Aim/Camera.swift#L488) |
| 489 | var | [Camera.pool](../Aim/Camera.swift#L489) |
| 490 | var | [Camera.gateway](../Aim/Camera.swift#L490) |
| 490 | var | [Camera.sessionToken](../Aim/Camera.swift#L490) |
| 491 | func | [Camera.stopReview()](../Aim/Camera.swift#L491) |
| 498 | func | [Camera.chooseJudge()](../Aim/Camera.swift#L498) |
| 499 | func | [Camera.chooseProvider()](../Aim/Camera.swift#L499) |
| 508 | func | [Camera.confirmJudge(_:_:)](../Aim/Camera.swift#L508) |
| 527 | struct | [Camera.Ranking](../Aim/Camera.swift#L527) |
| 527 | let | [Camera.Ranking.model](../Aim/Camera.swift#L527) |
| 527 | let | [Camera.Ranking.order](../Aim/Camera.swift#L527) |
| 528 | func | [Camera.sendReview(_:)](../Aim/Camera.swift#L528) |
| 560 | let | [Camera.ranking](../Aim/Camera.swift#L560) |
| 561 | let | [Camera.placeButton](../Aim/Camera.swift#L561) |
| 562 | let | [Camera.border](../Aim/Camera.swift#L562) |
| 562 | let | [Camera.ghost](../Aim/Camera.swift#L562) |
| 562 | let | [Camera.outline](../Aim/Camera.swift#L562) |
| 563 | var | [Camera.planning](../Aim/Camera.swift#L563) |
| 564 | var | [Camera.placement](../Aim/Camera.swift#L564) |
| 565 | var | [Camera.holdHintUntil](../Aim/Camera.swift#L565) |
| 567 | func | [Camera.silhouette(_:)](../Aim/Camera.swift#L567) |
| 578 | func | [Camera.setupPlacement()](../Aim/Camera.swift#L578) |
| 603 | func | [Camera.planShot()](../Aim/Camera.swift#L603) |
| 607 | func | [Camera.screenRect(_:)](../Aim/Camera.swift#L607) |
| 610 | var | [Camera.guideStability](../Aim/Camera.swift#L610) |
| 611 | var | [Camera.roll](../Aim/Camera.swift#L611) |
| 612 | var | [Camera.guidance](../Aim/Camera.swift#L612) |
| 613 | let | [Camera.referenceThumbnail](../Aim/Camera.swift#L613) |
| 616 | let | [Camera.guideLines](../Aim/Camera.swift#L616) |
| 616 | let | [Camera.guideShadow](../Aim/Camera.swift#L616) |
| 617 | var | [Camera.compositionGrid](../Aim/Camera.swift#L617) |
| 618 | var | [Camera.portraitReference](../Aim/Camera.swift#L618) |
| 619 | var | [Camera.guideSegments](../Aim/Camera.swift#L619) |
| 621 | func | [Camera.selectGuides(_:)](../Aim/Camera.swift#L621) |
| 633 | func | [Camera.layoutGuides()](../Aim/Camera.swift#L633) |
| 650 | let | [Camera.portraitMarks](../Aim/Camera.swift#L650) |
| 651 | func | [Camera.drawPortraitMarks(_:live:)](../Aim/Camera.swift#L651) |
| 673 | func | [Camera.hideFrames()](../Aim/Camera.swift#L673) |
| 682 | func | [Camera.corners(_:angle:continuous:)](../Aim/Camera.swift#L682) |
| 707 | func | [Camera.drawFrames(_:)](../Aim/Camera.swift#L707) |
| 731 | func | [Camera.standingOptions(_:grid:marks:scout:)](../Aim/Camera.swift#L731) |
| 751 | var | [Camera.selectedSubject](../Aim/Camera.swift#L751) |
| 752 | var | [Camera.subjectUnavailable](../Aim/Camera.swift#L752) |
| 753 | var | [Camera.previewing](../Aim/Camera.swift#L753) |
| 754 | var | [Camera.previewPoint](../Aim/Camera.swift#L754) |
| 755 | var | [Camera.previewSeed](../Aim/Camera.swift#L755) |
| 756 | var | [Camera.lastScan](../Aim/Camera.swift#L756) |
| 757 | var | [Camera.previewGeneration](../Aim/Camera.swift#L757) |
| 758 | var | [Camera.scanGeneration](../Aim/Camera.swift#L758) |
| 759 | var | [Camera.pendingSeed](../Aim/Camera.swift#L759) |
| 760 | var | [Camera.discoveryCache](../Aim/Camera.swift#L760) |
| 761 | var | [Camera.lastCompositionFrame](../Aim/Camera.swift#L761) |
| 763 | func | [Camera.sameCompositionView(_:)](../Aim/Camera.swift#L763) |
| 776 | func | [Camera.startPreview(_:)](../Aim/Camera.swift#L776) |
| 792 | func | [Camera.showSubject(_:)](../Aim/Camera.swift#L792) |
| 806 | var | [Camera.pending](../Aim/Camera.swift#L806) |
| 807 | var | [Camera.pendingPlacement](../Aim/Camera.swift#L807) |
| 808 | var | [Camera.pendingMode](../Aim/Camera.swift#L808) |
| 809 | var | [Camera.stability](../Aim/Camera.swift#L809) |
| 810 | var | [Camera.requestedAt](../Aim/Camera.swift#L810) |
| 811 | func | [Camera.luminance(_:)](../Aim/Camera.swift#L811) |
| 836 | var | [Camera.currentDevice](../Aim/Camera.swift#L836) |
| 837 | var | [Camera.mainSpan](../Aim/Camera.swift#L837) |
| 838 | var | [Camera.meteredTarget](../Aim/Camera.swift#L838) |
| 839 | var | [Camera.lastMeter](../Aim/Camera.swift#L839) |
| 840 | var | [Camera.lastLight](../Aim/Camera.swift#L840) |
| 841 | var | [Camera.lastLightTime](../Aim/Camera.swift#L841) |
| 842 | var | [Camera.biasSampled](../Aim/Camera.swift#L842) |
| 843 | var | [Camera.adjustmentDeadline](../Aim/Camera.swift#L843) |
| 844 | var | [Camera.tuningFailed](../Aim/Camera.swift#L844) |
| 846 | func | [Camera.span(_:)](../Aim/Camera.swift#L846) |
| 852 | func | [Camera.optics(_:span:)](../Aim/Camera.swift#L852) |
| 857 | func | [Camera.lensRanges(for:)](../Aim/Camera.swift#L857) |
| 862 | func | [Camera.readCrop(_:from:on:)](../Aim/Camera.swift#L862) |
| 866 | func | [Camera.attitude(_:)](../Aim/Camera.swift#L866) |
| 872 | func | [Camera.freshMotion(_:)](../Aim/Camera.swift#L872) |
| 877 | func | [Camera.setPhotoSize(_:)](../Aim/Camera.swift#L877) |
| 886 | func | [Camera.prepare(_:zoom:)](../Aim/Camera.swift#L886) |
| 913 | func | [Camera.applyMeter(_:point:)](../Aim/Camera.swift#L913) |
| 925 | func | [Camera.meter(_:at:face:now:)](../Aim/Camera.swift#L925) |
| 976 | func | [Camera.prepareCrop(_:from:)](../Aim/Camera.swift#L976) |
| 988 | func | [Camera.prepareReference(_:from:preferred:)](../Aim/Camera.swift#L988) |
| 1001 | func | [Camera.beginShot(_:)](../Aim/Camera.swift#L1001) |
| 1046 | func | [Camera.reflectLens(_:zoom:)](../Aim/Camera.swift#L1046) |
| 1057 | var | [Camera.picked](../Aim/Camera.swift#L1057) |
| 1058 | var | [Camera.scout](../Aim/Camera.swift#L1058) |
| 1059 | var | [Camera.steering](../Aim/Camera.swift#L1059) |
| 1060 | var | [Camera.multiGuide](../Aim/Camera.swift#L1060) |
| 1062 | var | [Camera.tracker](../Aim/Camera.swift#L1062) |
| 1063 | var | [Camera.tiltHint](../Aim/Camera.swift#L1063) |
| 1064 | var | [Camera.needsResumeReset](../Aim/Camera.swift#L1064) |
| 1065 | var | [Camera.shootingZoom](../Aim/Camera.swift#L1065) |
| 1067 | func | [Camera.recordFieldSelection()](../Aim/Camera.swift#L1067) |
| 1072 | func | [Camera.clearSteering()](../Aim/Camera.swift#L1072) |
| 1095 | func | [Camera.steer(_:face:pose:cameraWaits:light:turning:time:anchors:angles:portrait:)](../Aim/Camera.swift#L1095) |
| 1160 | var | [Camera.revision](../Aim/Camera.swift#L1160) |
| 1161 | var | [Camera.options](../Aim/Camera.swift#L1161) |
| 1162 | let | [Camera.actionStrip](../Aim/Camera.swift#L1162) |
| 1162 | let | [Camera.cardScroll](../Aim/Camera.swift#L1162) |
| 1163 | let | [Camera.reset](../Aim/Camera.swift#L1163) |
| 1163 | let | [Camera.suggest](../Aim/Camera.swift#L1163) |
| 1164 | let | [Camera.tiles](../Aim/Camera.swift#L1164) |
| 1166 | let | [Camera.expand](../Aim/Camera.swift#L1166) |
| 1167 | let | [Camera.expandLabel](../Aim/Camera.swift#L1167) |
| 1168 | let | [Camera.aiSwitch](../Aim/Camera.swift#L1168) |
| 1169 | let | [Camera.aiLabel](../Aim/Camera.swift#L1169) |
| 1170 | let | [Camera.lensLabel](../Aim/Camera.swift#L1170) |
| 1171 | var | [Camera.viewingWide](../Aim/Camera.swift#L1171) |
| 1172 | var | [Camera.usingWide](../Aim/Camera.swift#L1172) |
| 1173 | var | [Camera.settleUntil](../Aim/Camera.swift#L1173) |
| 1175 | func | [Camera.configureExpansion()](../Aim/Camera.swift#L1175) |
| 1208 | func | [Camera.changeExpansion()](../Aim/Camera.swift#L1208) |
| 1214 | func | [Camera.controls(_:)](../Aim/Camera.swift#L1214) |
| 1226 | func | [Camera.switchInput(_:)](../Aim/Camera.swift#L1226) |
| 1254 | func | [Camera.setLens(_:thenRank:mode:)](../Aim/Camera.swift#L1254) |
| 1282 | func | [Camera.configureStrip()](../Aim/Camera.swift#L1282) |
| 1319 | func | [Camera.positionPreview()](../Aim/Camera.swift#L1319) |
| 1331 | func | [Camera.cancelSelection()](../Aim/Camera.swift#L1331) |
| 1346 | func | [Camera.originalView()](../Aim/Camera.swift#L1346) |
| 1376 | func | [Camera.pick(_:)](../Aim/Camera.swift#L1376) |
| 1402 | func | [Camera.pickConfirmed(_:)](../Aim/Camera.swift#L1402) |
| 1422 | func | [Camera.selectSubject(_:)](../Aim/Camera.swift#L1422) |
| 1445 | func | [Camera.recommend(_:)](../Aim/Camera.swift#L1445) |
| 1494 | func | [Camera.rank(_:pixels:subject:observation:forPlacement:)](../Aim/Camera.swift#L1494) |
| 1635 | func | [Camera.renderOptions(_:forPlacement:reviewed:)](../Aim/Camera.swift#L1635) |
| 1692 | func | [Camera.viewDidLoad()](../Aim/Camera.swift#L1692) |
| 1769 | func | [Camera.viewDidLayoutSubviews()](../Aim/Camera.swift#L1769) |
| 1797 | func | [Camera.layoutOptionStrip(width:midX:y:)](../Aim/Camera.swift#L1797) |
| 1815 | func | [Camera.show(_:)](../Aim/Camera.swift#L1815) |
| 1816 | func | [Camera.start()](../Aim/Camera.swift#L1816) |
| 1823 | func | [Camera.resetAfterResume()](../Aim/Camera.swift#L1823) |
| 1828 | func | [Camera.startAngles()](../Aim/Camera.swift#L1828) |
| 1843 | func | [Camera.stop()](../Aim/Camera.swift#L1843) |
| 1862 | func | [Camera.setup()](../Aim/Camera.swift#L1862) |
| 1896 | var | [Camera.lastPet](../Aim/Camera.swift#L1896) |
| 1897 | let | [Camera.analysis](../Aim/Camera.swift#L1897) |
| 1898 | var | [Camera.analyzing](../Aim/Camera.swift#L1898) |
| 1899 | var | [Camera.analysisEpoch](../Aim/Camera.swift#L1899) |
| 1900 | var | [Camera.livePlacement](../Aim/Camera.swift#L1900) |
| 1901 | var | [Camera.subjectLock](../Aim/Camera.swift#L1901) |
| 1902 | var | [Camera.motionPoint](../Aim/Camera.swift#L1902) |
| 1903 | var | [Camera.motionTime](../Aim/Camera.swift#L1903) |
| 1904 | var | [Camera.movingUntil](../Aim/Camera.swift#L1904) |
| 1905 | var | [Camera.motionSamples](../Aim/Camera.swift#L1905) |
| 1906 | var | [Camera.shortExposure](../Aim/Camera.swift#L1906) |
| 1908 | struct | [Camera.Observation](../Aim/Camera.swift#L1908) |
| 1909 | let | [Camera.Observation.faces](../Aim/Camera.swift#L1909) |
| 1910 | let | [Camera.Observation.bodies](../Aim/Camera.swift#L1910) |
| 1911 | let | [Camera.Observation.saliency](../Aim/Camera.swift#L1911) |
| 1912 | let | [Camera.Observation.light](../Aim/Camera.swift#L1912) |
| 1913 | let | [Camera.Observation.pose](../Aim/Camera.swift#L1913) |
| 1914 | let | [Camera.Observation.turning](../Aim/Camera.swift#L1914) |
| 1915 | let | [Camera.Observation.anchors](../Aim/Camera.swift#L1915) |
| 1916 | let | [Camera.Observation.angles](../Aim/Camera.swift#L1916) |
| 1917 | let | [Camera.Observation.gravity](../Aim/Camera.swift#L1917) |
| 1918 | let | [Camera.Observation.portrait](../Aim/Camera.swift#L1918) |
| 1921 | func | [Camera.captureOutput(_:didOutput:from:)](../Aim/Camera.swift#L1921) |
| 2015 | func | [Camera.consume(_:pixels:now:)](../Aim/Camera.swift#L2015) |
| 2088 | func | [Camera.tap()](../Aim/Camera.swift#L2088) |
| 2125 | func | [Camera.shoot(_:)](../Aim/Camera.swift#L2125) |
| 2139 | enum | [Camera.ShutterError](../Aim/Camera.swift#L2139) |
| 2140 | case | [Camera.ShutterError.cropChanged](../Aim/Camera.swift#L2140) |
| 2140 | case | [Camera.ShutterError.unavailable](../Aim/Camera.swift#L2140) |
| 2141 | var | [Camera.ShutterError.errorDescription](../Aim/Camera.swift#L2141) |
| 2149 | func | [Camera.captureStill(_:)](../Aim/Camera.swift#L2149) |
| 2169 | func | [Camera.photoOutput(_:didFinishCaptureFor:error:)](../Aim/Camera.swift#L2169) |
| 2172 | func | [Camera.finish(_:id:)](../Aim/Camera.swift#L2172) |
| 2187 | func | [Camera.photoOutput(_:didFinishProcessingPhoto:error:)](../Aim/Camera.swift#L2187) |
| 2207 | func | [Camera.saveStill(_:completion:)](../Aim/Camera.swift#L2207) |

</details>

### [Aim/Composition.swift](../Aim/Composition.swift)

<details><summary>45 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 5 | enum | [RecommendationMode](../Aim/Composition.swift#L5) |
| 6 | case | [RecommendationMode.currentSubject](../Aim/Composition.swift#L6) |
| 6 | case | [RecommendationMode.discover](../Aim/Composition.swift#L6) |
| 6 | case | [RecommendationMode.local](../Aim/Composition.swift#L6) |
| 7 | var | [RecommendationMode.usesAI](../Aim/Composition.swift#L7) |
| 8 | func | [RecommendationMode.seed(_:)](../Aim/Composition.swift#L8) |
| 9 | func | [RecommendationMode.intent(scout:main:wide:subject:faces:bodies:pets:marks:)](../Aim/Composition.swift#L9) |
| 19 | struct | [CompositionFrame](../Aim/Composition.swift#L19) |
| 20 | typealias | [CompositionFrame.Feature](../Aim/Composition.swift#L20) |
| 21 | struct | [CompositionFrame.Subject](../Aim/Composition.swift#L21) |
| 21 | let | [CompositionFrame.Subject.id](../Aim/Composition.swift#L21) |
| 21 | let | [CompositionFrame.Subject.kind](../Aim/Composition.swift#L21) |
| 21 | let | [CompositionFrame.Subject.label](../Aim/Composition.swift#L21) |
| 21 | let | [CompositionFrame.Subject.sourceBox](../Aim/Composition.swift#L21) |
| 22 | struct | [CompositionFrame.Card](../Aim/Composition.swift#L22) |
| 23 | let | [CompositionFrame.Card.aesthetic](../Aim/Composition.swift#L23) |
| 23 | let | [CompositionFrame.Card.image](../Aim/Composition.swift#L23) |
| 23 | let | [CompositionFrame.Card.plan](../Aim/Composition.swift#L23) |
| 23 | let | [CompositionFrame.Card.portrait](../Aim/Composition.swift#L23) |
| 24 | var | [CompositionFrame.Card.name](../Aim/Composition.swift#L24) |
| 26 | func | [CompositionFrame.Card.duplicates(_:)](../Aim/Composition.swift#L26) |
| 34 | let | [CompositionFrame.main](../Aim/Composition.swift#L34) |
| 34 | let | [CompositionFrame.scout](../Aim/Composition.swift#L34) |
| 34 | let | [CompositionFrame.wide](../Aim/Composition.swift#L34) |
| 35 | let | [CompositionFrame.bodies](../Aim/Composition.swift#L35) |
| 35 | let | [CompositionFrame.faces](../Aim/Composition.swift#L35) |
| 35 | let | [CompositionFrame.locked](../Aim/Composition.swift#L35) |
| 35 | let | [CompositionFrame.marks](../Aim/Composition.swift#L35) |
| 35 | let | [CompositionFrame.pets](../Aim/Composition.swift#L35) |
| 36 | var | [CompositionFrame.hints](../Aim/Composition.swift#L36) |
| 41 | func | [CompositionFrame.cropLens(_:)](../Aim/Composition.swift#L41) |
| 42 | func | [CompositionFrame.feasible(_:)](../Aim/Composition.swift#L42) |
| 45 | var | [CompositionFrame.cropExamples](../Aim/Composition.swift#L45) |
| 46 | func | [CompositionFrame.preferredWidth(for:)](../Aim/Composition.swift#L46) |
| 63 | func | [CompositionFrame.context(angles:portrait:)](../Aim/Composition.swift#L63) |
| 84 | func | [CompositionFrame.overlap(_:_:)](../Aim/Composition.swift#L84) |
| 88 | func | [CompositionFrame.location(_:image:)](../Aim/Composition.swift#L88) |
| 111 | func | [CompositionFrame.cards(_:image:portrait:limit:rejected:)](../Aim/Composition.swift#L111) |
| 206 | struct | [CompositionBatch](../Aim/Composition.swift#L206) |
| 207 | typealias | [CompositionBatch.Focus](../Aim/Composition.swift#L207) |
| 208 | var | [CompositionBatch.pending](../Aim/Composition.swift#L208) |
| 209 | var | [CompositionBatch.cards](../Aim/Composition.swift#L209) |
| 210 | var | [CompositionBatch.failures](../Aim/Composition.swift#L210) |
| 211 | var | [CompositionBatch.failure](../Aim/Composition.swift#L211) |
| 215 | func | [CompositionBatch.receive(_:card:issue:)](../Aim/Composition.swift#L215) |

</details>

### [Aim/Photography.swift](../Aim/Photography.swift)

<details><summary>229 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 6 | enum | [PhotoProtocol](../Aim/Photography.swift#L6) |
| 7 | enum | [PhotoProtocol.Focus](../Aim/Photography.swift#L7) |
| 8 | case | [PhotoProtocol.Focus.best](../Aim/Photography.swift#L8) |
| 8 | case | [PhotoProtocol.Focus.environment](../Aim/Photography.swift#L8) |
| 8 | case | [PhotoProtocol.Focus.tight](../Aim/Photography.swift#L8) |
| 10 | func | [PhotoProtocol.Focus.prompt(width:)](../Aim/Photography.swift#L10) |
| 22 | let | [PhotoProtocol.prompt](../Aim/Photography.swift#L22) |
| 23 | let | [PhotoProtocol.rules](../Aim/Photography.swift#L23) |
| 50 | func | [PhotoProtocol.schema()](../Aim/Photography.swift#L50) |
| 65 | struct | [PhotoPlan](../Aim/Photography.swift#L65) |
| 66 | struct | [PhotoPlan.Preview](../Aim/Photography.swift#L66) |
| 66 | let | [PhotoPlan.Preview.size](../Aim/Photography.swift#L66) |
| 66 | let | [PhotoPlan.Preview.type](../Aim/Photography.swift#L66) |
| 66 | let | [PhotoPlan.Preview.x](../Aim/Photography.swift#L66) |
| 66 | let | [PhotoPlan.Preview.y](../Aim/Photography.swift#L66) |
| 67 | struct | [PhotoPlan.Region](../Aim/Photography.swift#L67) |
| 68 | let | [PhotoPlan.Region.height](../Aim/Photography.swift#L68) |
| 68 | let | [PhotoPlan.Region.width](../Aim/Photography.swift#L68) |
| 68 | let | [PhotoPlan.Region.x](../Aim/Photography.swift#L68) |
| 68 | let | [PhotoPlan.Region.y](../Aim/Photography.swift#L68) |
| 69 | var | [PhotoPlan.Region.rect](../Aim/Photography.swift#L69) |
| 71 | struct | [PhotoPlan.Target](../Aim/Photography.swift#L71) |
| 71 | let | [PhotoPlan.Target.cx](../Aim/Photography.swift#L71) |
| 71 | let | [PhotoPlan.Target.cy](../Aim/Photography.swift#L71) |
| 71 | let | [PhotoPlan.Target.height](../Aim/Photography.swift#L71) |
| 72 | enum | [PhotoPlan.Kind](../Aim/Photography.swift#L72) |
| 72 | case | [PhotoPlan.Kind.animal](../Aim/Photography.swift#L72) |
| 72 | case | [PhotoPlan.Kind.face](../Aim/Photography.swift#L72) |
| 72 | case | [PhotoPlan.Kind.group](../Aim/Photography.swift#L72) |
| 72 | case | [PhotoPlan.Kind.horizon](../Aim/Photography.swift#L72) |
| 72 | case | [PhotoPlan.Kind.landmark](../Aim/Photography.swift#L72) |
| 72 | case | [PhotoPlan.Kind.object](../Aim/Photography.swift#L72) |
| 72 | case | [PhotoPlan.Kind.person](../Aim/Photography.swift#L72) |
| 72 | case | [PhotoPlan.Kind.region](../Aim/Photography.swift#L72) |
| 73 | struct | [PhotoPlan.Anchor](../Aim/Photography.swift#L73) |
| 74 | let | [PhotoPlan.Anchor.id](../Aim/Photography.swift#L74) |
| 74 | let | [PhotoPlan.Anchor.label](../Aim/Photography.swift#L74) |
| 75 | let | [PhotoPlan.Anchor.kind](../Aim/Photography.swift#L75) |
| 76 | let | [PhotoPlan.Anchor.sourceBox](../Aim/Photography.swift#L76) |
| 77 | let | [PhotoPlan.Anchor.target](../Aim/Photography.swift#L77) |
| 78 | let | [PhotoPlan.Anchor.required](../Aim/Photography.swift#L78) |
| 79 | var | [PhotoPlan.Anchor.subjectId](../Aim/Photography.swift#L79) |
| 80 | var | [PhotoPlan.Anchor.species](../Aim/Photography.swift#L80) |
| 82 | var | [PhotoPlan.Anchor.trackingRegion](../Aim/Photography.swift#L82) |
| 83 | enum | [PhotoPlan.Anchor.CodingKeys](../Aim/Photography.swift#L83) |
| 83 | case | [PhotoPlan.Anchor.CodingKeys.id](../Aim/Photography.swift#L83) |
| 83 | case | [PhotoPlan.Anchor.CodingKeys.kind](../Aim/Photography.swift#L83) |
| 83 | case | [PhotoPlan.Anchor.CodingKeys.label](../Aim/Photography.swift#L83) |
| 83 | case | [PhotoPlan.Anchor.CodingKeys.required](../Aim/Photography.swift#L83) |
| 83 | case | [PhotoPlan.Anchor.CodingKeys.sourceBox](../Aim/Photography.swift#L83) |
| 83 | case | [PhotoPlan.Anchor.CodingKeys.species](../Aim/Photography.swift#L83) |
| 83 | case | [PhotoPlan.Anchor.CodingKeys.subjectId](../Aim/Photography.swift#L83) |
| 83 | case | [PhotoPlan.Anchor.CodingKeys.target](../Aim/Photography.swift#L83) |
| 84 | var | [PhotoPlan.Anchor.human](../Aim/Photography.swift#L84) |
| 86 | struct | [PhotoPlan.Relation](../Aim/Photography.swift#L86) |
| 87 | enum | [PhotoPlan.Relation.Rule](../Aim/Photography.swift#L87) |
| 87 | case | [PhotoPlan.Relation.Rule.above](../Aim/Photography.swift#L87) |
| 87 | case | [PhotoPlan.Relation.Rule.leftOf](../Aim/Photography.swift#L87) |
| 87 | case | [PhotoPlan.Relation.Rule.noOverlap](../Aim/Photography.swift#L87) |
| 88 | let | [PhotoPlan.Relation.a](../Aim/Photography.swift#L88) |
| 88 | let | [PhotoPlan.Relation.b](../Aim/Photography.swift#L88) |
| 89 | let | [PhotoPlan.Relation.rule](../Aim/Photography.swift#L89) |
| 90 | let | [PhotoPlan.Relation.gap](../Aim/Photography.swift#L90) |
| 91 | func | [PhotoPlan.Relation.holds(_:_:)](../Aim/Photography.swift#L91) |
| 100 | struct | [PhotoPlan.Visual](../Aim/Photography.swift#L100) |
| 100 | let | [PhotoPlan.Visual.anchors](../Aim/Photography.swift#L100) |
| 100 | let | [PhotoPlan.Visual.relations](../Aim/Photography.swift#L100) |
| 101 | struct | [PhotoPlan.Angle](../Aim/Photography.swift#L101) |
| 101 | let | [PhotoPlan.Angle.targetDeg](../Aim/Photography.swift#L101) |
| 101 | let | [PhotoPlan.Angle.toleranceDeg](../Aim/Photography.swift#L101) |
| 102 | struct | [PhotoPlan.Geometry](../Aim/Photography.swift#L102) |
| 102 | let | [PhotoPlan.Geometry.pitch](../Aim/Photography.swift#L102) |
| 102 | let | [PhotoPlan.Geometry.preferredZoom](../Aim/Photography.swift#L102) |
| 102 | let | [PhotoPlan.Geometry.roll](../Aim/Photography.swift#L102) |
| 103 | struct | [PhotoPlan.Movement](../Aim/Photography.swift#L103) |
| 103 | let | [PhotoPlan.Movement.direction](../Aim/Photography.swift#L103) |
| 103 | let | [PhotoPlan.Movement.estimatedDistanceCm](../Aim/Photography.swift#L103) |
| 104 | let | [PhotoPlan.composition](../Aim/Photography.swift#L104) |
| 104 | let | [PhotoPlan.id](../Aim/Photography.swift#L104) |
| 104 | let | [PhotoPlan.reason](../Aim/Photography.swift#L104) |
| 104 | let | [PhotoPlan.title](../Aim/Photography.swift#L104) |
| 105 | let | [PhotoPlan.score](../Aim/Photography.swift#L105) |
| 106 | let | [PhotoPlan.preview](../Aim/Photography.swift#L106) |
| 107 | let | [PhotoPlan.visual](../Aim/Photography.swift#L107) |
| 108 | let | [PhotoPlan.geometry](../Aim/Photography.swift#L108) |
| 109 | let | [PhotoPlan.movement](../Aim/Photography.swift#L109) |
| 110 | var | [PhotoPlan.subjectIds](../Aim/Photography.swift#L110) |
| 112 | var | [PhotoPlan.localView](../Aim/Photography.swift#L112) |
| 113 | var | [PhotoPlan.localLeadingLine](../Aim/Photography.swift#L113) |
| 114 | enum | [PhotoPlan.CodingKeys](../Aim/Photography.swift#L114) |
| 114 | case | [PhotoPlan.CodingKeys.composition](../Aim/Photography.swift#L114) |
| 114 | case | [PhotoPlan.CodingKeys.geometry](../Aim/Photography.swift#L114) |
| 114 | case | [PhotoPlan.CodingKeys.id](../Aim/Photography.swift#L114) |
| 114 | case | [PhotoPlan.CodingKeys.movement](../Aim/Photography.swift#L114) |
| 114 | case | [PhotoPlan.CodingKeys.preview](../Aim/Photography.swift#L114) |
| 114 | case | [PhotoPlan.CodingKeys.reason](../Aim/Photography.swift#L114) |
| 114 | case | [PhotoPlan.CodingKeys.score](../Aim/Photography.swift#L114) |
| 114 | case | [PhotoPlan.CodingKeys.subjectIds](../Aim/Photography.swift#L114) |
| 114 | case | [PhotoPlan.CodingKeys.title](../Aim/Photography.swift#L114) |
| 114 | case | [PhotoPlan.CodingKeys.visual](../Aim/Photography.swift#L114) |
| 115 | var | [PhotoPlan.framing](../Aim/Photography.swift#L115) |
| 116 | var | [PhotoPlan.needsBodies](../Aim/Photography.swift#L116) |
| 118 | func | [PhotoPlan.valid(face:body:)](../Aim/Photography.swift#L118) |
| 150 | func | [PhotoPlan.decode(_:face:body:)](../Aim/Photography.swift#L150) |
| 163 | struct | [CameraAngles](../Aim/Photography.swift#L163) |
| 164 | let | [CameraAngles.minimumHorizontal](../Aim/Photography.swift#L164) |
| 165 | let | [CameraAngles.pitch](../Aim/Photography.swift#L165) |
| 166 | let | [CameraAngles.roll](../Aim/Photography.swift#L166) |
| 167 | init | [CameraAngles.init(x:y:z:)](../Aim/Photography.swift#L167) |
| 175 | extension | [ShotPlan](../Aim/Photography.swift#L175) |
| 176 | func | [ShotPlan.projected(_:pose:)](../Aim/Photography.swift#L176) |
| 203 | struct | [Patch](../Aim/Photography.swift#L203) |
| 204 | let | [Patch.values](../Aim/Photography.swift#L204) |
| 205 | let | [Patch.region](../Aim/Photography.swift#L205) |
| 206 | let | [Patch.silhouetteValues](../Aim/Photography.swift#L206) |
| 207 | func | [Patch.subrect(_:in:)](../Aim/Photography.swift#L207) |
| 210 | func | [Patch.samples(_:_:)](../Aim/Photography.swift#L210) |
| 235 | init | [Patch.init(_:_:region:)](../Aim/Photography.swift#L235) |
| 242 | func | [Patch.outline(for:)](../Aim/Photography.swift#L242) |
| 247 | func | [Patch.identityScore(_:box:)](../Aim/Photography.swift#L247) |
| 251 | func | [Patch.locate(_:near:previous:)](../Aim/Photography.swift#L251) |
| 306 | struct | [ObjectTrack](../Aim/Photography.swift#L306) |
| 307 | let | [ObjectTrack.anchor](../Aim/Photography.swift#L307) |
| 307 | let | [ObjectTrack.source](../Aim/Photography.swift#L307) |
| 308 | var | [ObjectTrack.patch](../Aim/Photography.swift#L308) |
| 309 | var | [ObjectTrack.originalPrint](../Aim/Photography.swift#L309) |
| 310 | var | [ObjectTrack.basis](../Aim/Photography.swift#L310) |
| 310 | var | [ObjectTrack.last](../Aim/Photography.swift#L310) |
| 311 | var | [ObjectTrack.misses](../Aim/Photography.swift#L311) |
| 312 | let | [ObjectTrack.lostAfter](../Aim/Photography.swift#L312) |
| 312 | let | [ObjectTrack.retryEvery](../Aim/Photography.swift#L312) |
| 313 | let | [ObjectTrack.ci](../Aim/Photography.swift#L313) |
| 314 | let | [ObjectTrack.maxDistance](../Aim/Photography.swift#L314) |
| 316 | init | [ObjectTrack.init(_:source:patch:)](../Aim/Photography.swift#L316) |
| 319 | func | [ObjectTrack.appearance(_:_:)](../Aim/Photography.swift#L319) |
| 334 | func | [ObjectTrack.observation(_:in:)](../Aim/Photography.swift#L334) |
| 337 | func | [ObjectTrack.measure(in:image:expected:previous:identified:)](../Aim/Photography.swift#L337) |
| 369 | func | [ObjectTrack.rejectConflict()](../Aim/Photography.swift#L369) |
| 375 | class | [AnchorTracker](../Aim/Photography.swift#L375) |
| 376 | let | [AnchorTracker.plan](../Aim/Photography.swift#L376) |
| 377 | let | [AnchorTracker.shot](../Aim/Photography.swift#L377) |
| 378 | var | [AnchorTracker.patches](../Aim/Photography.swift#L378) |
| 379 | var | [AnchorTracker.objects](../Aim/Photography.swift#L379) |
| 380 | var | [AnchorTracker.previous](../Aim/Photography.swift#L380) |
| 381 | var | [AnchorTracker.previousCore](../Aim/Photography.swift#L381) |
| 382 | let | [AnchorTracker.peers](../Aim/Photography.swift#L382) |
| 383 | var | [AnchorTracker.identities](../Aim/Photography.swift#L383) |
| 384 | init | [AnchorTracker.init(plan:shot:)](../Aim/Photography.swift#L384) |
| 397 | func | [AnchorTracker.update(light:pose:faces:bodies:pets:image:)](../Aim/Photography.swift#L397) |
| 492 | struct | [MultiGuide](../Aim/Photography.swift#L492) |
| 493 | let | [MultiGuide.plan](../Aim/Photography.swift#L493) |
| 494 | var | [MultiGuide.still](../Aim/Photography.swift#L494) |
| 495 | var | [MultiGuide.baseline](../Aim/Photography.swift#L495) |
| 496 | var | [MultiGuide.active](../Aim/Photography.swift#L496) |
| 497 | var | [MultiGuide.suggestedMove](../Aim/Photography.swift#L497) |
| 498 | var | [MultiGuide.moveStart](../Aim/Photography.swift#L498) |
| 499 | let | [MultiGuide.portrait](../Aim/Photography.swift#L499) |
| 500 | let | [MultiGuide.style](../Aim/Photography.swift#L500) |
| 501 | init | [MultiGuide.init(_:portrait:)](../Aim/Photography.swift#L501) |
| 506 | func | [MultiGuide.update(shot:boxes:light:pose:angles:turning:time:cameraReady:live:)](../Aim/Photography.swift#L506) |
| 678 | enum | [HumanDetection](../Aim/Photography.swift#L678) |
| 681 | func | [HumanDetection.focused(_:near:following:)](../Aim/Photography.swift#L681) |
| 703 | func | [HumanDetection.focused(_:near:side:)](../Aim/Photography.swift#L703) |
| 721 | func | [HumanDetection.boxes(_:handler:threshold:search:)](../Aim/Photography.swift#L721) |
| 747 | struct | [PetDetection](../Aim/Photography.swift#L747) |
| 748 | let | [PetDetection.species](../Aim/Photography.swift#L748) |
| 749 | let | [PetDetection.box](../Aim/Photography.swift#L749) |
| 752 | var | [PetDetection.detectorBox](../Aim/Photography.swift#L752) |
| 753 | func | [PetDetection.detect(_:mirrored:previous:)](../Aim/Photography.swift#L753) |
| 850 | func | [PetDetection.includingTail(_:)](../Aim/Photography.swift#L850) |
| 865 | struct | [LocalScene](../Aim/Photography.swift#L865) |
| 866 | struct | [LocalScene.Feature](../Aim/Photography.swift#L866) |
| 867 | let | [LocalScene.Feature.kind](../Aim/Photography.swift#L867) |
| 868 | let | [LocalScene.Feature.box](../Aim/Photography.swift#L868) |
| 869 | let | [LocalScene.Feature.label](../Aim/Photography.swift#L869) |
| 870 | var | [LocalScene.Feature.species](../Aim/Photography.swift#L870) |
| 871 | var | [LocalScene.Feature.trackingRegion](../Aim/Photography.swift#L871) |
| 873 | let | [LocalScene.primary](../Aim/Photography.swift#L873) |
| 874 | let | [LocalScene.background](../Aim/Photography.swift#L874) |
| 876 | func | [LocalScene.choose(_:tap:)](../Aim/Photography.swift#L876) |
| 895 | func | [LocalScene.select(reference:faces:bodies:pets:salient:tap:locked:)](../Aim/Photography.swift#L895) |
| 929 | func | [LocalScene.plan(_:score:view:)](../Aim/Photography.swift#L929) |
| 968 | extension | [LocalScene](../Aim/Photography.swift#L968) |
| 969 | let | [LocalScene.maxRecommendations](../Aim/Photography.swift#L969) |
| 969 | let | [LocalScene.visibleCardCount](../Aim/Photography.swift#L969) |
| 970 | struct | [LocalScene.Choice](../Aim/Photography.swift#L970) |
| 971 | let | [LocalScene.Choice.framing](../Aim/Photography.swift#L971) |
| 971 | let | [LocalScene.Choice.image](../Aim/Photography.swift#L971) |
| 971 | let | [LocalScene.Choice.plan](../Aim/Photography.swift#L971) |
| 971 | let | [LocalScene.Choice.score](../Aim/Photography.swift#L971) |
| 975 | func | [LocalScene.selectCards(_:scout:tapped:)](../Aim/Photography.swift#L975) |
| 1007 | func | [LocalScene.ranked(snapshot:ci:grid:body:marks:portrait:scout:tapped:inspectCandidates:canFrame:)](../Aim/Photography.swift#L1007) |
| 1097 | struct | [SubjectSeed](../Aim/Photography.swift#L1097) |
| 1098 | typealias | [SubjectSeed.Feature](../Aim/Photography.swift#L1098) |
| 1099 | let | [SubjectSeed.feature](../Aim/Photography.swift#L1099) |
| 1100 | let | [SubjectSeed.scout](../Aim/Photography.swift#L1100) |
| 1101 | var | [SubjectSeed.userSelected](../Aim/Photography.swift#L1101) |
| 1103 | func | [SubjectSeed.prediction(in:)](../Aim/Photography.swift#L1103) |
| 1108 | func | [SubjectSeed.nearby(_:_:)](../Aim/Photography.swift#L1108) |
| 1113 | func | [SubjectSeed.searchWindow(around:expected:)](../Aim/Photography.swift#L1113) |
| 1118 | func | [SubjectSeed.foregroundBoxes(_:in:tap:)](../Aim/Photography.swift#L1118) |
| 1127 | func | [SubjectSeed.follow(in:candidates:)](../Aim/Photography.swift#L1127) |
| 1149 | func | [SubjectSeed.detect(_:frame:faces:bodies:pets:tap:prior:)](../Aim/Photography.swift#L1149) |
| 1238 | func | [SubjectSeed.corroboratedObject(_:frame:tap:)](../Aim/Photography.swift#L1238) |
| 1316 | func | [SubjectSeed.personOutline(_:hit:tap:others:)](../Aim/Photography.swift#L1316) |
| 1335 | func | [SubjectSeed.areaOfOverlap(_:_:)](../Aim/Photography.swift#L1335) |
| 1339 | func | [SubjectSeed.detailAtTap(_:tap:frame:inside:)](../Aim/Photography.swift#L1339) |
| 1359 | func | [SubjectSeed.rectangles(_:in:tap:allowClipped:)](../Aim/Photography.swift#L1359) |
| 1391 | extension | [PhotoPlan](../Aim/Photography.swift#L1391) |
| 1392 | func | [PhotoPlan.locking(_:)](../Aim/Photography.swift#L1392) |
| 1413 | struct | [PortraitReading](../Aim/Photography.swift#L1413) |
| 1414 | enum | [PortraitReading.Style](../Aim/Photography.swift#L1414) |
| 1414 | case | [PortraitReading.Style.close](../Aim/Photography.swift#L1414) |
| 1414 | case | [PortraitReading.Style.full](../Aim/Photography.swift#L1414) |
| 1414 | case | [PortraitReading.Style.half](../Aim/Photography.swift#L1414) |
| 1414 | case | [PortraitReading.Style.travel](../Aim/Photography.swift#L1414) |
| 1415 | let | [PortraitReading.box](../Aim/Photography.swift#L1415) |
| 1416 | let | [PortraitReading.isFace](../Aim/Photography.swift#L1416) |
| 1417 | var | [PortraitReading.face](../Aim/Photography.swift#L1417) |
| 1418 | var | [PortraitReading.eyes](../Aim/Photography.swift#L1418) |
| 1419 | var | [PortraitReading.shoulders](../Aim/Photography.swift#L1419) |
| 1420 | var | [PortraitReading.feetY](../Aim/Photography.swift#L1420) |
| 1422 | func | [PortraitReading.projected(in:)](../Aim/Photography.swift#L1422) |
| 1428 | var | [PortraitReading.upper](../Aim/Photography.swift#L1428) |
| 1433 | func | [PortraitReading.style(_:)](../Aim/Photography.swift#L1433) |
| 1437 | func | [PortraitReading.axis(_:)](../Aim/Photography.swift#L1437) |
| 1441 | func | [PortraitReading.accepts(_:)](../Aim/Photography.swift#L1441) |
| 1454 | func | [PortraitReading.windows(side:)](../Aim/Photography.swift#L1454) |
| 1469 | func | [PortraitReading.measure(_:box:isFace:)](../Aim/Photography.swift#L1469) |

</details>

### [Aim/LocalView.swift](../Aim/LocalView.swift)

<details><summary>35 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 7 | struct | [LocalView](../Aim/LocalView.swift#L7) |
| 8 | let | [LocalView.framing](../Aim/LocalView.swift#L8) |
| 9 | let | [LocalView.pose](../Aim/LocalView.swift#L9) |
| 9 | let | [LocalView.sourcePose](../Aim/LocalView.swift#L9) |
| 10 | let | [LocalView.relative](../Aim/LocalView.swift#L10) |
| 11 | let | [LocalView.worldUp](../Aim/LocalView.swift#L11) |
| 12 | let | [LocalView.aspect](../Aim/LocalView.swift#L12) |
| 12 | let | [LocalView.sourceSpan](../Aim/LocalView.swift#L12) |
| 12 | let | [LocalView.span](../Aim/LocalView.swift#L12) |
| 13 | let | [LocalView.sourceCorners](../Aim/LocalView.swift#L13) |
| 15 | struct | [LocalView.Record](../Aim/LocalView.swift#L15) |
| 16 | let | [LocalView.Record.sourceCorners](../Aim/LocalView.swift#L16) |
| 16 | let | [LocalView.Record.sourcePose](../Aim/LocalView.swift#L16) |
| 16 | let | [LocalView.Record.targetPose](../Aim/LocalView.swift#L16) |
| 17 | let | [LocalView.Record.aspect](../Aim/LocalView.swift#L17) |
| 17 | let | [LocalView.Record.sourceSpan](../Aim/LocalView.swift#L17) |
| 19 | var | [LocalView.record](../Aim/LocalView.swift#L19) |
| 24 | init | [LocalView.init(_:scout:)](../Aim/LocalView.swift#L24) |
| 58 | func | [LocalView.valid(_:)](../Aim/LocalView.swift#L58) |
| 61 | func | [LocalView.ray(_:span:aspect:)](../Aim/LocalView.swift#L61) |
| 64 | func | [LocalView.pixel(_:span:aspect:)](../Aim/LocalView.swift#L64) |
| 68 | let | [LocalView.unitCorners](../Aim/LocalView.swift#L68) |
| 69 | func | [LocalView.corners(_:source:target:aspect:)](../Aim/LocalView.swift#L69) |
| 78 | func | [LocalView.project(_:at:)](../Aim/LocalView.swift#L78) |
| 82 | func | [LocalView.sourceCenter(at:)](../Aim/LocalView.swift#L82) |
| 85 | func | [LocalView.project(_:at:)](../Aim/LocalView.swift#L85) |
| 93 | func | [LocalView.contains(_:)](../Aim/LocalView.swift#L93) |
| 99 | func | [LocalView.render(_:using:at:)](../Aim/LocalView.swift#L99) |
| 119 | struct | [LocalView.PoseError](../Aim/LocalView.swift#L119) |
| 120 | let | [LocalView.PoseError.rollDegrees](../Aim/LocalView.swift#L120) |
| 120 | let | [LocalView.PoseError.x](../Aim/LocalView.swift#L120) |
| 120 | let | [LocalView.PoseError.y](../Aim/LocalView.swift#L120) |
| 121 | var | [LocalView.PoseError.suggestion](../Aim/LocalView.swift#L121) |
| 132 | let | [LocalView.rollTolerance](../Aim/LocalView.swift#L132) |
| 133 | func | [LocalView.error(at:)](../Aim/LocalView.swift#L133) |

</details>

### [Aim/Guide.swift](../Aim/Guide.swift)

<details><summary>237 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 4 | struct | [Guide](../Aim/Guide.swift#L4) |
| 5 | var | [Guide.previous](../Aim/Guide.swift#L5) |
| 6 | var | [Guide.streak](../Aim/Guide.swift#L6) |
| 7 | func | [Guide.update(_:face:)](../Aim/Guide.swift#L7) |
| 20 | struct | [AngleGuide](../Aim/Guide.swift#L20) |
| 21 | var | [AngleGuide.correcting](../Aim/Guide.swift#L21) |
| 22 | var | [AngleGuide.pitched](../Aim/Guide.swift#L22) |
| 23 | func | [AngleGuide.read(x:y:z:)](../Aim/Guide.swift#L23) |
| 41 | struct | [Framing](../Aim/Guide.swift#L41) |
| 42 | let | [Framing.title](../Aim/Guide.swift#L42) |
| 43 | let | [Framing.rect](../Aim/Guide.swift#L43) |
| 44 | let | [Framing.full](../Aim/Guide.swift#L44) |
| 46 | func | [Framing.candidates(subject:face:grid:person:secondary:mainSide:portrait:)](../Aim/Guide.swift#L46) |
| 127 | func | [Framing.similar(to:)](../Aim/Guide.swift#L127) |
| 132 | func | [Framing.photoRect(_:)](../Aim/Guide.swift#L132) |
| 139 | struct | [GuideSegment](../Aim/Guide.swift#L139) |
| 140 | let | [GuideSegment.end](../Aim/Guide.swift#L140) |
| 140 | let | [GuideSegment.start](../Aim/Guide.swift#L140) |
| 141 | init | [GuideSegment.init(_:_:)](../Aim/Guide.swift#L141) |
| 143 | func | [GuideSegment.lines(for:grid:)](../Aim/Guide.swift#L143) |
| 168 | struct | [SceneGrid](../Aim/Guide.swift#L168) |
| 169 | let | [SceneGrid.h](../Aim/Guide.swift#L169) |
| 169 | let | [SceneGrid.w](../Aim/Guide.swift#L169) |
| 170 | let | [SceneGrid.pixels](../Aim/Guide.swift#L170) |
| 171 | func | [SceneGrid.value(_:_:)](../Aim/Guide.swift#L171) |
| 174 | func | [SceneGrid.hasSpace(in:subject:)](../Aim/Guide.swift#L174) |
| 197 | func | [SceneGrid.leadingSegment(in:target:)](../Aim/Guide.swift#L197) |
| 278 | extension | [SceneGrid](../Aim/Guide.swift#L278) |
| 279 | init | [SceneGrid.init(snapshot:)](../Aim/Guide.swift#L279) |
| 290 | struct | [Stillness](../Aim/Guide.swift#L290) |
| 291 | var | [Stillness.anchor](../Aim/Guide.swift#L291) |
| 292 | var | [Stillness.last](../Aim/Guide.swift#L292) |
| 292 | var | [Stillness.since](../Aim/Guide.swift#L292) |
| 293 | func | [Stillness.ready(_:time:rotating:delay:)](../Aim/Guide.swift#L293) |
| 307 | struct | [Scout](../Aim/Guide.swift#L307) |
| 308 | let | [Scout.ultra](../Aim/Guide.swift#L308) |
| 309 | let | [Scout.span](../Aim/Guide.swift#L309) |
| 310 | let | [Scout.mainSpan](../Aim/Guide.swift#L310) |
| 311 | let | [Scout.aspect](../Aim/Guide.swift#L311) |
| 312 | let | [Scout.pose](../Aim/Guide.swift#L312) |
| 313 | var | [Scout.luma](../Aim/Guide.swift#L313) |
| 314 | var | [Scout.gravity](../Aim/Guide.swift#L314) |
| 315 | var | [Scout.snapshot](../Aim/Guide.swift#L315) |
| 317 | func | [Scout.span(degrees:ultra:)](../Aim/Guide.swift#L317) |
| 321 | var | [Scout.mainSide](../Aim/Guide.swift#L321) |
| 322 | func | [Scout.needsUltra(_:)](../Aim/Guide.swift#L322) |
| 325 | struct | [Scout.LensRange](../Aim/Guide.swift#L325) |
| 326 | let | [Scout.LensRange.span](../Aim/Guide.swift#L326) |
| 327 | var | [Scout.LensRange.minimum](../Aim/Guide.swift#L327) |
| 328 | let | [Scout.LensRange.maximum](../Aim/Guide.swift#L328) |
| 329 | func | [Scout.LensRange.zoom(for:)](../Aim/Guide.swift#L329) |
| 339 | struct | [Scout.CropLens](../Aim/Guide.swift#L339) |
| 340 | let | [Scout.CropLens.liveSpan](../Aim/Guide.swift#L340) |
| 340 | let | [Scout.CropLens.ultra](../Aim/Guide.swift#L340) |
| 340 | let | [Scout.CropLens.zoom](../Aim/Guide.swift#L340) |
| 342 | struct | [Scout.CropReadback](../Aim/Guide.swift#L342) |
| 343 | let | [Scout.CropReadback.actualWidth](../Aim/Guide.swift#L343) |
| 343 | let | [Scout.CropReadback.actualZoom](../Aim/Guide.swift#L343) |
| 343 | let | [Scout.CropReadback.requestedZoom](../Aim/Guide.swift#L343) |
| 345 | func | [Scout.readCrop(_:on:actualZoom:pixels:)](../Aim/Guide.swift#L345) |
| 354 | func | [Scout.cropLenses(_:main:wide:)](../Aim/Guide.swift#L354) |
| 368 | func | [Scout.referenceZoom(requested:ultra:limit:threshold:native:)](../Aim/Guide.swift#L368) |
| 376 | struct | [ShotPlan](../Aim/Guide.swift#L376) |
| 377 | let | [ShotPlan.goal](../Aim/Guide.swift#L377) |
| 378 | let | [ShotPlan.face](../Aim/Guide.swift#L378) |
| 379 | let | [ShotPlan.ray](../Aim/Guide.swift#L379) |
| 380 | let | [ShotPlan.longAxis](../Aim/Guide.swift#L380) |
| 381 | let | [ShotPlan.aspect](../Aim/Guide.swift#L381) |
| 382 | let | [ShotPlan.wider](../Aim/Guide.swift#L382) |
| 383 | let | [ShotPlan.reference](../Aim/Guide.swift#L383) |
| 384 | let | [ShotPlan.aim](../Aim/Guide.swift#L384) |
| 385 | let | [ShotPlan.expectedWidth](../Aim/Guide.swift#L385) |
| 386 | let | [ShotPlan.expectedHeight](../Aim/Guide.swift#L386) |
| 388 | init | [ShotPlan.init(scout:frame:subject:face:liveSpan:view:)](../Aim/Guide.swift#L388) |
| 414 | enum | [ShotPlan.Evidence](../Aim/Guide.swift#L414) |
| 414 | case | [ShotPlan.Evidence.different](../Aim/Guide.swift#L414) |
| 414 | case | [ShotPlan.Evidence.similar](../Aim/Guide.swift#L414) |
| 414 | case | [ShotPlan.Evidence.uncertain](../Aim/Guide.swift#L414) |
| 415 | struct | [ShotPlan.SceneMatch](../Aim/Guide.swift#L415) |
| 416 | let | [ShotPlan.SceneMatch.score](../Aim/Guide.swift#L416) |
| 417 | var | [ShotPlan.SceneMatch.evidence](../Aim/Guide.swift#L417) |
| 426 | func | [ShotPlan.verifyScene(_:pose:excluding:registration:)](../Aim/Guide.swift#L426) |
| 429 | func | [ShotPlan.sceneMatch(_:pose:excluding:registration:)](../Aim/Guide.swift#L429) |
| 433 | func | [ShotPlan.sceneCorrelation(_:pose:excluding:registration:)](../Aim/Guide.swift#L433) |
| 473 | struct | [LightReading](../Aim/Guide.swift#L473) |
| 474 | let | [LightReading.highlights](../Aim/Guide.swift#L474) |
| 475 | let | [LightReading.average](../Aim/Guide.swift#L475) |
| 476 | let | [LightReading.faceMean](../Aim/Guide.swift#L476) |
| 477 | init | [LightReading.init(_:face:)](../Aim/Guide.swift#L477) |
| 493 | func | [LightReading.bias(portrait:)](../Aim/Guide.swift#L493) |
| 505 | extension | [Framing](../Aim/Guide.swift#L505) |
| 507 | func | [Framing.pans(_:face:existing:)](../Aim/Guide.swift#L507) |
| 527 | struct | [CompositionPatch](../Aim/Guide.swift#L527) |
| 528 | let | [CompositionPatch.samples](../Aim/Guide.swift#L528) |
| 529 | init | [CompositionPatch.init(_:_:)](../Aim/Guide.swift#L529) |
| 540 | func | [CompositionPatch.p(_:_:)](../Aim/Guide.swift#L540) |
| 541 | func | [CompositionPatch.edge(_:_:)](../Aim/Guide.swift#L541) |
| 544 | func | [CompositionPatch.line(_:_:_:_:)](../Aim/Guide.swift#L544) |
| 559 | func | [CompositionPatch.mirror(verticalAxis:)](../Aim/Guide.swift#L559) |
| 572 | func | [CompositionPatch.windingEdge()](../Aim/Guide.swift#L572) |
| 591 | func | [CompositionPatch.structures()](../Aim/Guide.swift#L591) |
| 631 | func | [CompositionPatch.minimal(_:)](../Aim/Guide.swift#L631) |
| 645 | struct | [Placement](../Aim/Guide.swift#L645) |
| 646 | let | [Placement.title](../Aim/Guide.swift#L646) |
| 647 | let | [Placement.box](../Aim/Guide.swift#L647) |
| 648 | func | [Placement.propose(_:landmarks:)](../Aim/Guide.swift#L648) |
| 688 | func | [Placement.feedback(_:)](../Aim/Guide.swift#L688) |
| 700 | struct | [SceneReply](../Aim/Guide.swift#L700) |
| 701 | struct | [SceneReply.Crop](../Aim/Guide.swift#L701) |
| 701 | let | [SceneReply.Crop.size](../Aim/Guide.swift#L701) |
| 701 | let | [SceneReply.Crop.title](../Aim/Guide.swift#L701) |
| 701 | let | [SceneReply.Crop.x](../Aim/Guide.swift#L701) |
| 701 | let | [SceneReply.Crop.y](../Aim/Guide.swift#L701) |
| 702 | let | [SceneReply.crops](../Aim/Guide.swift#L702) |
| 703 | let | [SceneReply.model](../Aim/Guide.swift#L703) |
| 704 | func | [SceneReply.valid(face:body:)](../Aim/Guide.swift#L704) |
| 721 | struct | [AimFailure](../Aim/Guide.swift#L721) |
| 722 | let | [AimFailure.upstream](../Aim/Guide.swift#L722) |
| 723 | let | [AimFailure.error](../Aim/Guide.swift#L723) |
| 724 | func | [AimFailure.describe(status:data:)](../Aim/Guide.swift#L724) |
| 761 | enum | [PhoneAI](../Aim/Guide.swift#L761) |
| 762 | let | [PhoneAI.model](../Aim/Guide.swift#L762) |
| 763 | enum | [PhoneAI.Effort](../Aim/Guide.swift#L763) |
| 764 | case | [PhoneAI.Effort.automatic](../Aim/Guide.swift#L764) |
| 764 | case | [PhoneAI.Effort.high](../Aim/Guide.swift#L764) |
| 764 | case | [PhoneAI.Effort.low](../Aim/Guide.swift#L764) |
| 764 | case | [PhoneAI.Effort.maximum](../Aim/Guide.swift#L764) |
| 764 | case | [PhoneAI.Effort.medium](../Aim/Guide.swift#L764) |
| 764 | case | [PhoneAI.Effort.minimal](../Aim/Guide.swift#L764) |
| 764 | case | [PhoneAI.Effort.off](../Aim/Guide.swift#L764) |
| 764 | case | [PhoneAI.Effort.xhigh](../Aim/Guide.swift#L764) |
| 765 | var | [PhoneAI.Effort.title](../Aim/Guide.swift#L765) |
| 777 | func | [PhoneAI.Effort.choices(for:)](../Aim/Guide.swift#L777) |
| 786 | struct | [PhoneAI.Selection](../Aim/Guide.swift#L786) |
| 787 | let | [PhoneAI.Selection.effort](../Aim/Guide.swift#L787) |
| 787 | let | [PhoneAI.Selection.model](../Aim/Guide.swift#L787) |
| 788 | init | [PhoneAI.Selection.init(model:effort:)](../Aim/Guide.swift#L788) |
| 791 | func | [PhoneAI.Selection.saved(for:in:)](../Aim/Guide.swift#L791) |
| 796 | func | [PhoneAI.Selection.save(in:)](../Aim/Guide.swift#L796) |
| 802 | func | [PhoneAI.validModel(_:)](../Aim/Guide.swift#L802) |
| 805 | func | [PhoneAI.request(key:mode:images:mainSide:context:selection:focus:preferredWidth:)](../Aim/Guide.swift#L805) |
| 840 | func | [PhoneAI.decode(_:status:probe:model:)](../Aim/Guide.swift#L840) |
| 877 | struct | [SubjectLock](../Aim/Guide.swift#L877) |
| 878 | var | [SubjectLock.previous](../Aim/Guide.swift#L878) |
| 879 | var | [SubjectLock.candidate](../Aim/Guide.swift#L879) |
| 880 | var | [SubjectLock.confirmations](../Aim/Guide.swift#L880) |
| 881 | var | [SubjectLock.misses](../Aim/Guide.swift#L881) |
| 883 | func | [SubjectLock.valid(_:)](../Aim/Guide.swift#L883) |
| 888 | func | [SubjectLock.cost(_:_:)](../Aim/Guide.swift#L888) |
| 894 | func | [SubjectLock.near(_:_:)](../Aim/Guide.swift#L894) |
| 900 | func | [SubjectLock.select(_:target:)](../Aim/Guide.swift#L900) |
| 932 | func | [SubjectLock.head(of:)](../Aim/Guide.swift#L932) |
| 938 | func | [SubjectLock.face(for:in:)](../Aim/Guide.swift#L938) |
| 952 | struct | [ExposurePolicy](../Aim/Guide.swift#L952) |
| 953 | enum | [ExposurePolicy.Mode](../Aim/Guide.swift#L953) |
| 953 | case | [ExposurePolicy.Mode.action](../Aim/Guide.swift#L953) |
| 953 | case | [ExposurePolicy.Mode.backlit](../Aim/Guide.swift#L953) |
| 953 | case | [ExposurePolicy.Mode.dim](../Aim/Guide.swift#L953) |
| 953 | case | [ExposurePolicy.Mode.standard](../Aim/Guide.swift#L953) |
| 954 | let | [ExposurePolicy.mode](../Aim/Guide.swift#L954) |
| 955 | init | [ExposurePolicy.init(reading:moving:iso:seconds:)](../Aim/Guide.swift#L955) |
| 961 | var | [ExposurePolicy.limit](../Aim/Guide.swift#L961) |
| 962 | func | [ExposurePolicy.bias(_:portrait:)](../Aim/Guide.swift#L962) |
| 970 | struct | [MeterTarget](../Aim/Guide.swift#L970) |
| 971 | let | [MeterTarget.point](../Aim/Guide.swift#L971) |
| 972 | let | [MeterTarget.height](../Aim/Guide.swift#L972) |
| 973 | let | [MeterTarget.portrait](../Aim/Guide.swift#L973) |
| 974 | init | [MeterTarget.init(_:portrait:)](../Aim/Guide.swift#L974) |
| 979 | func | [MeterTarget.differs(from:)](../Aim/Guide.swift#L979) |
| 986 | extension | [Placement](../Aim/Guide.swift#L986) |
| 989 | func | [Placement.views(_:landmarks:scout:)](../Aim/Guide.swift#L989) |
| 1018 | enum | [LumaGrid](../Aim/Guide.swift#L1018) |
| 1021 | func | [LumaGrid.flipRows(_:)](../Aim/Guide.swift#L1021) |
| 1026 | func | [LumaGrid.read(_:width:height:stride:videoRange:)](../Aim/Guide.swift#L1026) |
| 1052 | struct | [GuideFrames](../Aim/Guide.swift#L1052) |
| 1053 | let | [GuideFrames.current](../Aim/Guide.swift#L1053) |
| 1054 | let | [GuideFrames.target](../Aim/Guide.swift#L1054) |
| 1055 | let | [GuideFrames.sightLine](../Aim/Guide.swift#L1055) |
| 1057 | func | [GuideFrames.centered(_:_:)](../Aim/Guide.swift#L1057) |
| 1062 | extension | [ShotPlan](../Aim/Guide.swift#L1062) |
| 1063 | func | [ShotPlan.offset(_:)](../Aim/Guide.swift#L1063) |
| 1070 | func | [ShotPlan.frames(pose:box:isFace:placement:)](../Aim/Guide.swift#L1070) |
| 1089 | struct | [GuideStability](../Aim/Guide.swift#L1089) |
| 1090 | var | [GuideStability.still](../Aim/Guide.swift#L1090) |
| 1091 | var | [GuideStability.anchor](../Aim/Guide.swift#L1091) |
| 1092 | func | [GuideStability.ready(_:box:turning:time:)](../Aim/Guide.swift#L1092) |
| 1104 | struct | [GuideBox](../Aim/Guide.swift#L1104) |
| 1105 | let | [GuideBox.height](../Aim/Guide.swift#L1105) |
| 1105 | let | [GuideBox.width](../Aim/Guide.swift#L1105) |
| 1105 | let | [GuideBox.x](../Aim/Guide.swift#L1105) |
| 1105 | let | [GuideBox.y](../Aim/Guide.swift#L1105) |
| 1106 | init | [GuideBox.init(_:)](../Aim/Guide.swift#L1106) |
| 1107 | var | [GuideBox.rect](../Aim/Guide.swift#L1107) |
| 1110 | struct | [VisualMatch](../Aim/Guide.swift#L1110) |
| 1111 | let | [VisualMatch.positionTolerance](../Aim/Guide.swift#L1111) |
| 1112 | let | [VisualMatch.anchorId](../Aim/Guide.swift#L1112) |
| 1113 | let | [VisualMatch.currentBox](../Aim/Guide.swift#L1113) |
| 1114 | let | [VisualMatch.targetBox](../Aim/Guide.swift#L1114) |
| 1115 | let | [VisualMatch.matchScore](../Aim/Guide.swift#L1115) |
| 1116 | let | [VisualMatch.aligned](../Aim/Guide.swift#L1116) |
| 1118 | init | [VisualMatch.init(_:id:fullBody:ignoreSize:verified:)](../Aim/Guide.swift#L1118) |
| 1140 | struct | [Suggestion](../Aim/Guide.swift#L1140) |
| 1141 | let | [Suggestion.action](../Aim/Guide.swift#L1141) |
| 1142 | let | [Suggestion.direction](../Aim/Guide.swift#L1142) |
| 1143 | let | [Suggestion.required](../Aim/Guide.swift#L1143) |
| 1144 | var | [Suggestion.text](../Aim/Guide.swift#L1144) |
| 1161 | enum | [CameraWait](../Aim/Guide.swift#L1161) |
| 1162 | case | [CameraWait.adjustingExposure](../Aim/Guide.swift#L1162) |
| 1162 | case | [CameraWait.adjustingFocus](../Aim/Guide.swift#L1162) |
| 1162 | case | [CameraWait.adjustingWhiteBalance](../Aim/Guide.swift#L1162) |
| 1162 | case | [CameraWait.adjustmentSettling](../Aim/Guide.swift#L1162) |
| 1162 | case | [CameraWait.awaitingMeteringSample](../Aim/Guide.swift#L1162) |
| 1162 | case | [CameraWait.tuningFailed](../Aim/Guide.swift#L1162) |
| 1164 | func | [CameraWait.active(tuningFailed:biasSampled:settling:focusing:exposing:whiteBalancing:)](../Aim/Guide.swift#L1164) |
| 1177 | struct | [Guidance](../Aim/Guide.swift#L1177) |
| 1178 | enum | [Guidance.State](../Aim/Guide.swift#L1178) |
| 1178 | case | [Guidance.State.aligning](../Aim/Guide.swift#L1178) |
| 1178 | case | [Guidance.State.evaluating](../Aim/Guide.swift#L1178) |
| 1178 | case | [Guidance.State.lost](../Aim/Guide.swift#L1178) |
| 1178 | case | [Guidance.State.moving](../Aim/Guide.swift#L1178) |
| 1178 | case | [Guidance.State.ready](../Aim/Guide.swift#L1178) |
| 1178 | case | [Guidance.State.replan](../Aim/Guide.swift#L1178) |
| 1179 | let | [Guidance.state](../Aim/Guide.swift#L1179) |
| 1180 | let | [Guidance.matches](../Aim/Guide.swift#L1180) |
| 1181 | var | [Guidance.suggestion](../Aim/Guide.swift#L1181) |
| 1182 | var | [Guidance.detail](../Aim/Guide.swift#L1182) |
| 1183 | var | [Guidance.ready](../Aim/Guide.swift#L1183) |
| 1185 | var | [Guidance.finalScene](../Aim/Guide.swift#L1185) |
| 1186 | var | [Guidance.localViewError](../Aim/Guide.swift#L1186) |
| 1187 | enum | [Guidance.CodingKeys](../Aim/Guide.swift#L1187) |
| 1187 | case | [Guidance.CodingKeys.detail](../Aim/Guide.swift#L1187) |
| 1187 | case | [Guidance.CodingKeys.matches](../Aim/Guide.swift#L1187) |
| 1187 | case | [Guidance.CodingKeys.state](../Aim/Guide.swift#L1187) |
| 1187 | case | [Guidance.CodingKeys.suggestion](../Aim/Guide.swift#L1187) |
| 1188 | func | [Guidance.atFinalGate(_:cameraReady:scene:)](../Aim/Guide.swift#L1188) |
| 1194 | extension | [ShotPlan](../Aim/Guide.swift#L1194) |
| 1195 | func | [ShotPlan.evaluate(pair:placement:pose:live:stable:level:cameraReady:roll:)](../Aim/Guide.swift#L1195) |

</details>

### [Aim/Replay.swift](../Aim/Replay.swift)

<details><summary>29 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 7 | extension | [VisualMatch](../Aim/Replay.swift#L7) |
| 8 | var | [VisualMatch.replayTurn](../Aim/Replay.swift#L8) |
| 16 | struct | [ReplayCamera](../Aim/Replay.swift#L16) |
| 17 | let | [ReplayCamera.origin](../Aim/Replay.swift#L17) |
| 18 | var | [ReplayCamera.pose](../Aim/Replay.swift#L18) |
| 19 | var | [ReplayCamera.span](../Aim/Replay.swift#L19) |
| 20 | var | [ReplayCamera.lensZoom](../Aim/Replay.swift#L20) |
| 21 | var | [ReplayCamera.usingUltra](../Aim/Replay.swift#L21) |
| 22 | var | [ReplayCamera.changed](../Aim/Replay.swift#L22) |
| 23 | var | [ReplayCamera.simulatePair](../Aim/Replay.swift#L23) |
| 24 | var | [ReplayCamera.movedSubject](../Aim/Replay.swift#L24) |
| 25 | var | [ReplayCamera.body](../Aim/Replay.swift#L25) |
| 26 | let | [ReplayCamera.pairJSON](../Aim/Replay.swift#L26) |
| 39 | func | [ReplayCamera.pairedPlan()](../Aim/Replay.swift#L39) |
| 46 | func | [ReplayCamera.proposals()](../Aim/Replay.swift#L46) |
| 54 | var | [ReplayCamera.pixels](../Aim/Replay.swift#L54) |
| 81 | var | [ReplayCamera.scout](../Aim/Replay.swift#L81) |
| 83 | func | [ReplayCamera.select(_:from:)](../Aim/Replay.swift#L83) |
| 90 | func | [ReplayCamera.follow(_:)](../Aim/Replay.swift#L90) |
| 105 | extension | [Camera](../Aim/Replay.swift#L105) |
| 106 | func | [Camera.replayImage(_:)](../Aim/Replay.swift#L106) |
| 113 | func | [Camera.setupReplay()](../Aim/Replay.swift#L113) |
| 125 | func | [Camera.replaySubject(_:)](../Aim/Replay.swift#L125) |
| 132 | func | [Camera.resetReplay()](../Aim/Replay.swift#L132) |
| 147 | func | [Camera.replayRecommend(_:)](../Aim/Replay.swift#L147) |
| 191 | func | [Camera.replayPick(_:)](../Aim/Replay.swift#L191) |
| 200 | func | [Camera.replayStep()](../Aim/Replay.swift#L200) |
| 206 | func | [Camera.replayTick()](../Aim/Replay.swift#L206) |
| 219 | func | [Camera.replayCapture()](../Aim/Replay.swift#L219) |

</details>

### [Aim/FieldTest.swift](../Aim/FieldTest.swift)

<details><summary>34 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 8 | class | [FieldTestController](../Aim/FieldTest.swift#L8) |
| 9 | struct | [FieldTestController.Capture](../Aim/FieldTest.swift#L9) |
| 10 | var | [FieldTestController.Capture.report](../Aim/FieldTest.swift#L10) |
| 11 | let | [FieldTestController.Capture.preview](../Aim/FieldTest.swift#L11) |
| 11 | let | [FieldTestController.Capture.scene](../Aim/FieldTest.swift#L11) |
| 13 | struct | [FieldTestController.Draft](../Aim/FieldTest.swift#L13) |
| 14 | var | [FieldTestController.Draft.capture](../Aim/FieldTest.swift#L14) |
| 15 | let | [FieldTestController.Draft.startedAt](../Aim/FieldTest.swift#L15) |
| 16 | var | [FieldTestController.Draft.lastSampleAt](../Aim/FieldTest.swift#L16) |
| 19 | let | [FieldTestController.camera](../Aim/FieldTest.swift#L19) |
| 20 | let | [FieldTestController.library](../Aim/FieldTest.swift#L20) |
| 21 | let | [FieldTestController.io](../Aim/FieldTest.swift#L21) |
| 22 | let | [FieldTestController.button](../Aim/FieldTest.swift#L22) |
| 23 | var | [FieldTestController.draft](../Aim/FieldTest.swift#L23) |
| 24 | var | [FieldTestController.groups](../Aim/FieldTest.swift#L24) |
| 24 | var | [FieldTestController.previewURLs](../Aim/FieldTest.swift#L24) |
| 25 | var | [FieldTestController.lastError](../Aim/FieldTest.swift#L25) |
| 26 | var | [FieldTestController.enabled](../Aim/FieldTest.swift#L26) |
| 28 | init | [FieldTestController.init(camera:)](../Aim/FieldTest.swift#L28) |
| 42 | func | [FieldTestController.layout()](../Aim/FieldTest.swift#L42) |
| 49 | func | [FieldTestController.refresh()](../Aim/FieldTest.swift#L49) |
| 82 | func | [FieldTestController.resetSelection()](../Aim/FieldTest.swift#L82) |
| 84 | func | [FieldTestController.selected(_:index:scout:tapped:reviewed:)](../Aim/FieldTest.swift#L84) |
| 99 | func | [FieldTestController.observed(_:at:cameraWaits:)](../Aim/FieldTest.swift#L99) |
| 121 | func | [FieldTestController.capture(at:)](../Aim/FieldTest.swift#L121) |
| 131 | func | [FieldTestController.save(_:shutter:photo:savedToAlbum:)](../Aim/FieldTest.swift#L131) |
| 143 | func | [FieldTestController.updateLibrary(_:)](../Aim/FieldTest.swift#L143) |
| 156 | func | [FieldTestController.preview(_:)](../Aim/FieldTest.swift#L156) |
| 169 | func | [FieldTestController.numberOfPreviewItems(in:)](../Aim/FieldTest.swift#L169) |
| 170 | func | [FieldTestController.previewController(_:previewItemAt:)](../Aim/FieldTest.swift#L170) |
| 172 | func | [FieldTestController.share(_:)](../Aim/FieldTest.swift#L172) |
| 187 | func | [FieldTestController.confirmDelete(_:)](../Aim/FieldTest.swift#L187) |
| 202 | func | [FieldTestController.alert(_:)](../Aim/FieldTest.swift#L202) |
| 207 | func | [FieldTestController.anchor(_:)](../Aim/FieldTest.swift#L207) |

</details>

### [Aim/FieldTrial.swift](../Aim/FieldTrial.swift)

<details><summary>92 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 6 | struct | [FieldTrial](../Aim/FieldTrial.swift#L6) |
| 7 | struct | [FieldTrial.Card](../Aim/FieldTrial.swift#L7) |
| 8 | let | [FieldTrial.Card.title](../Aim/FieldTrial.swift#L8) |
| 9 | let | [FieldTrial.Card.window](../Aim/FieldTrial.swift#L9) |
| 10 | let | [FieldTrial.Card.score](../Aim/FieldTrial.swift#L10) |
| 11 | var | [FieldTrial.Card.view](../Aim/FieldTrial.swift#L11) |
| 12 | var | [FieldTrial.Card.reason](../Aim/FieldTrial.swift#L12) |
| 13 | var | [FieldTrial.Card.subjects](../Aim/FieldTrial.swift#L13) |
| 14 | var | [FieldTrial.Card.previewType](../Aim/FieldTrial.swift#L14) |
| 16 | struct | [FieldTrial.Origin](../Aim/FieldTrial.swift#L16) |
| 17 | let | [FieldTrial.Origin.mode](../Aim/FieldTrial.swift#L17) |
| 18 | var | [FieldTrial.Origin.effort](../Aim/FieldTrial.swift#L18) |
| 18 | var | [FieldTrial.Origin.focus](../Aim/FieldTrial.swift#L18) |
| 18 | var | [FieldTrial.Origin.model](../Aim/FieldTrial.swift#L18) |
| 20 | struct | [FieldTrial.Scene](../Aim/FieldTrial.swift#L20) |
| 21 | let | [FieldTrial.Scene.ultraWide](../Aim/FieldTrial.swift#L21) |
| 22 | let | [FieldTrial.Scene.aspect](../Aim/FieldTrial.swift#L22) |
| 22 | let | [FieldTrial.Scene.span](../Aim/FieldTrial.swift#L22) |
| 24 | struct | [FieldTrial.Shutter](../Aim/FieldTrial.swift#L24) |
| 25 | let | [FieldTrial.Shutter.lens](../Aim/FieldTrial.swift#L25) |
| 26 | let | [FieldTrial.Shutter.deviceZoom](../Aim/FieldTrial.swift#L26) |
| 26 | let | [FieldTrial.Shutter.equivalentZoom](../Aim/FieldTrial.swift#L26) |
| 27 | let | [FieldTrial.Shutter.shutterTime](../Aim/FieldTrial.swift#L27) |
| 28 | var | [FieldTrial.Shutter.actualCropWidth](../Aim/FieldTrial.swift#L28) |
| 28 | var | [FieldTrial.Shutter.requestedDeviceZoom](../Aim/FieldTrial.swift#L28) |
| 29 | var | [FieldTrial.Shutter.viewError](../Aim/FieldTrial.swift#L29) |
| 30 | var | [FieldTrial.Shutter.pitch](../Aim/FieldTrial.swift#L30) |
| 30 | var | [FieldTrial.Shutter.rollDegrees](../Aim/FieldTrial.swift#L30) |
| 32 | struct | [FieldTrial.Photo](../Aim/FieldTrial.swift#L32) |
| 33 | let | [FieldTrial.Photo.file](../Aim/FieldTrial.swift#L33) |
| 33 | let | [FieldTrial.Photo.lens](../Aim/FieldTrial.swift#L33) |
| 34 | let | [FieldTrial.Photo.deviceZoom](../Aim/FieldTrial.swift#L34) |
| 34 | let | [FieldTrial.Photo.equivalentZoom](../Aim/FieldTrial.swift#L34) |
| 35 | let | [FieldTrial.Photo.shutterTime](../Aim/FieldTrial.swift#L35) |
| 36 | var | [FieldTrial.Photo.savedToAlbum](../Aim/FieldTrial.swift#L36) |
| 37 | var | [FieldTrial.Photo.actualCropWidth](../Aim/FieldTrial.swift#L37) |
| 37 | var | [FieldTrial.Photo.requestedDeviceZoom](../Aim/FieldTrial.swift#L37) |
| 38 | var | [FieldTrial.Photo.viewError](../Aim/FieldTrial.swift#L38) |
| 39 | var | [FieldTrial.Photo.pitch](../Aim/FieldTrial.swift#L39) |
| 39 | var | [FieldTrial.Photo.rollDegrees](../Aim/FieldTrial.swift#L39) |
| 41 | init | [FieldTrial.Photo.init(file:shutter:savedToAlbum:)](../Aim/FieldTrial.swift#L41) |
| 49 | struct | [FieldTrial.Event](../Aim/FieldTrial.swift#L49) |
| 49 | let | [FieldTrial.Event.message](../Aim/FieldTrial.swift#L49) |
| 49 | let | [FieldTrial.Event.seconds](../Aim/FieldTrial.swift#L49) |
| 50 | struct | [FieldTrial.FinalGateSample](../Aim/FieldTrial.swift#L50) |
| 51 | let | [FieldTrial.FinalGateSample.seconds](../Aim/FieldTrial.swift#L51) |
| 52 | let | [FieldTrial.FinalGateSample.cameraWaits](../Aim/FieldTrial.swift#L52) |
| 53 | let | [FieldTrial.FinalGateSample.backgroundEvidence](../Aim/FieldTrial.swift#L53) |
| 53 | let | [FieldTrial.FinalGateSample.backgroundScore](../Aim/FieldTrial.swift#L53) |
| 54 | let | [FieldTrial.FinalGateSample.ready](../Aim/FieldTrial.swift#L54) |
| 55 | var | [FieldTrial.FinalGateSample.viewError](../Aim/FieldTrial.swift#L55) |
| 57 | func | [FieldTrial.FinalGateSample.encode(to:)](../Aim/FieldTrial.swift#L57) |
| 68 | var | [FieldTrial.id](../Aim/FieldTrial.swift#L68) |
| 69 | let | [FieldTrial.started](../Aim/FieldTrial.swift#L69) |
| 70 | let | [FieldTrial.requestedRank](../Aim/FieldTrial.swift#L70) |
| 70 | let | [FieldTrial.tapped](../Aim/FieldTrial.swift#L70) |
| 71 | var | [FieldTrial.baseline](../Aim/FieldTrial.swift#L71) |
| 71 | var | [FieldTrial.cards](../Aim/FieldTrial.swift#L71) |
| 71 | var | [FieldTrial.final](../Aim/FieldTrial.swift#L71) |
| 72 | var | [FieldTrial.guidanceSeconds](../Aim/FieldTrial.swift#L72) |
| 72 | var | [FieldTrial.origin](../Aim/FieldTrial.swift#L72) |
| 72 | var | [FieldTrial.scene](../Aim/FieldTrial.swift#L72) |
| 73 | var | [FieldTrial.events](../Aim/FieldTrial.swift#L73) |
| 73 | var | [FieldTrial.finalGateSamples](../Aim/FieldTrial.swift#L73) |
| 74 | var | [FieldTrial.guideAtTap](../Aim/FieldTrial.swift#L74) |
| 75 | var | [FieldTrial.sortTime](../Aim/FieldTrial.swift#L75) |
| 76 | var | [FieldTrial.title](../Aim/FieldTrial.swift#L76) |
| 80 | struct | [FieldTrial.Observation](../Aim/FieldTrial.swift#L80) |
| 81 | let | [FieldTrial.Observation.seconds](../Aim/FieldTrial.swift#L81) |
| 82 | let | [FieldTrial.Observation.state](../Aim/FieldTrial.swift#L82) |
| 83 | let | [FieldTrial.Observation.detail](../Aim/FieldTrial.swift#L83) |
| 83 | let | [FieldTrial.Observation.suggestion](../Aim/FieldTrial.swift#L83) |
| 84 | let | [FieldTrial.Observation.cameraWaits](../Aim/FieldTrial.swift#L84) |
| 85 | let | [FieldTrial.Observation.viewError](../Aim/FieldTrial.swift#L85) |
| 87 | let | [FieldTrial.previewFile](../Aim/FieldTrial.swift#L87) |
| 88 | let | [FieldTrial.sceneFile](../Aim/FieldTrial.swift#L88) |
| 90 | func | [FieldTrial.write(in:)](../Aim/FieldTrial.swift#L90) |
| 101 | func | [FieldTrial.read(in:)](../Aim/FieldTrial.swift#L101) |
| 114 | func | [FieldTrial.archive(_:to:)](../Aim/FieldTrial.swift#L114) |
| 124 | struct | [FieldLibrary](../Aim/FieldTrial.swift#L124) |
| 125 | let | [FieldLibrary.limit](../Aim/FieldTrial.swift#L125) |
| 126 | let | [FieldLibrary.stagingPrefix](../Aim/FieldTrial.swift#L126) |
| 127 | let | [FieldLibrary.root](../Aim/FieldTrial.swift#L127) |
| 128 | let | [FieldLibrary.files](../Aim/FieldTrial.swift#L128) |
| 130 | func | [FieldLibrary.folder(_:)](../Aim/FieldTrial.swift#L130) |
| 131 | func | [FieldLibrary.groups()](../Aim/FieldTrial.swift#L131) |
| 143 | func | [FieldLibrary.trim()](../Aim/FieldTrial.swift#L143) |
| 148 | func | [FieldLibrary.restore()](../Aim/FieldTrial.swift#L148) |
| 158 | func | [FieldLibrary.save(_:scene:preview:photo:)](../Aim/FieldTrial.swift#L158) |
| 175 | func | [FieldLibrary.delete(_:)](../Aim/FieldTrial.swift#L175) |
| 176 | func | [FieldLibrary.deleteAll()](../Aim/FieldTrial.swift#L176) |
| 181 | func | [FieldLibrary.photoName(_:)](../Aim/FieldTrial.swift#L181) |

</details>

### [AimUITests/ReplayTests.swift](../AimUITests/ReplayTests.swift)

<details><summary>11 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 2 | class | [ReplayTests](../AimUITests/ReplayTests.swift#L2) |
| 3 | func | [ReplayTests.start(changed:pair:)](../AimUITests/ReplayTests.swift#L3) |
| 12 | func | [ReplayTests.record(_:)](../AimUITests/ReplayTests.swift#L12) |
| 18 | func | [ReplayTests.testAICompositionSwitch()](../AimUITests/ReplayTests.swift#L18) |
| 48 | func | [ReplayTests.testReasoningEffortSettings()](../AimUITests/ReplayTests.swift#L48) |
| 77 | func | [ReplayTests.testManualCapture()](../AimUITests/ReplayTests.swift#L77) |
| 98 | func | [ReplayTests.testLocalCardsScrollWithoutMovingActions()](../AimUITests/ReplayTests.swift#L98) |
| 122 | func | [ReplayTests.testDiscoveryAndManualIntent()](../AimUITests/ReplayTests.swift#L122) |
| 149 | func | [ReplayTests.testMultiAnchor()](../AimUITests/ReplayTests.swift#L149) |
| 159 | func | [ReplayTests.testCancelKeySetupKeepsLocalAvailable()](../AimUITests/ReplayTests.swift#L159) |
| 173 | func | [ReplayTests.testChangedBackground()](../AimUITests/ReplayTests.swift#L173) |

</details>

### [Cloud/Start.command](../Cloud/Start.command)

从文件顶部读顺序执行的脚本或测试入口。

### [Cloud/mac.py](../Cloud/mac.py)

<details><summary>5 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 8 | def | [address](../Cloud/mac.py#L8) |
| 22 | def | [identity](../Cloud/mac.py#L22) |
| 43 | class | [Local](../Cloud/mac.py#L43) |
| 44 | def | [Local.setup](../Cloud/mac.py#L44) |
| 49 | def | [main](../Cloud/mac.py#L49) |

</details>

### [Cloud/server.py](../Cloud/server.py)

<details><summary>11 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 14 | def | [build](../Cloud/server.py#L14) |
| 60 | def | [validate_crops](../Cloud/server.py#L60) |
| 82 | def | [upstream_failure](../Cloud/server.py#L82) |
| 97 | def | [parse](../Cloud/server.py#L97) |
| 116 | class | [NoRedirect](../Cloud/server.py#L116) |
| 117 | def | [NoRedirect.redirect_request](../Cloud/server.py#L117) |
| 119 | def | [rank](../Cloud/server.py#L119) |
| 129 | class | [Handler](../Cloud/server.py#L129) |
| 130 | def | [Handler.log_message](../Cloud/server.py#L130) |
| 131 | def | [Handler.reply](../Cloud/server.py#L131) |
| 140 | def | [Handler.do_POST](../Cloud/server.py#L140) |

</details>

### [Cloud/test_mac.py](../Cloud/test_mac.py)

<details><summary>2 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 5 | class | [Pair](../Cloud/test_mac.py#L5) |
| 6 | def | [Pair.test_cert](../Cloud/test_mac.py#L6) |

</details>

### [Cloud/test_server.py](../Cloud/test_server.py)

<details><summary>7 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 5 | class | [Check](../Cloud/test_server.py#L5) |
| 6 | def | [Check.test_contracts](../Cloud/test_server.py#L6) |
| 25 | def | [Check.test_bad_orders](../Cloud/test_server.py#L25) |
| 29 | def | [Check.test_bad_images](../Cloud/test_server.py#L29) |
| 32 | def | [Check.test_direct](../Cloud/test_server.py#L32) |
| 56 | def | [Check.test_known_failures](../Cloud/test_server.py#L56) |
| 64 | def | [Check.test_probe](../Cloud/test_server.py#L64) |

</details>

### [Docs/Photography/v1/test_contract.py](../Docs/Photography/v1/test_contract.py)

<details><summary>11 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 9 | def | [load](../Docs/Photography/v1/test_contract.py#L9) |
| 13 | def | [validate](../Docs/Photography/v1/test_contract.py#L13) |
| 19 | def | [require](../Docs/Photography/v1/test_contract.py#L19) |
| 24 | def | [bounds](../Docs/Photography/v1/test_contract.py#L24) |
| 29 | def | [check](../Docs/Photography/v1/test_contract.py#L29) |
| 69 | class | [Contract](../Docs/Photography/v1/test_contract.py#L69) |
| 70 | def | [Contract.setUp](../Docs/Photography/v1/test_contract.py#L70) |
| 76 | def | [Contract.test_both_providers](../Docs/Photography/v1/test_contract.py#L76) |
| 80 | def | [Contract.test_image_without_sensors](../Docs/Photography/v1/test_contract.py#L80) |
| 84 | def | [Contract.test_empty](../Docs/Photography/v1/test_contract.py#L84) |
| 88 | def | [Contract.test_invalid_changes](../Docs/Photography/v1/test_contract.py#L88) |

</details>

### [Docs/Photography/v2/test_contract.py](../Docs/Photography/v2/test_contract.py)

<details><summary>14 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 9 | def | [load](../Docs/Photography/v2/test_contract.py#L9) |
| 13 | def | [validate](../Docs/Photography/v2/test_contract.py#L13) |
| 19 | def | [require](../Docs/Photography/v2/test_contract.py#L19) |
| 24 | def | [bounds](../Docs/Photography/v2/test_contract.py#L24) |
| 29 | def | [check](../Docs/Photography/v2/test_contract.py#L29) |
| 83 | class | [Contract](../Docs/Photography/v2/test_contract.py#L83) |
| 84 | def | [Contract.setUp](../Docs/Photography/v2/test_contract.py#L84) |
| 90 | def | [Contract.test_both_providers](../Docs/Photography/v2/test_contract.py#L90) |
| 94 | def | [Contract.test_image_without_sensors](../Docs/Photography/v2/test_contract.py#L94) |
| 98 | def | [Contract.test_ready_without_moving](../Docs/Photography/v2/test_contract.py#L98) |
| 112 | def | [Contract.test_metric_hint](../Docs/Photography/v2/test_contract.py#L112) |
| 118 | def | [Contract.test_legacy_rejected](../Docs/Photography/v2/test_contract.py#L118) |
| 123 | def | [Contract.test_empty](../Docs/Photography/v2/test_contract.py#L123) |
| 127 | def | [Contract.test_invalid_changes](../Docs/Photography/v2/test_contract.py#L127) |

</details>

### [Tests/ClosedLoop/main.swift](../Tests/ClosedLoop/main.swift)

<details><summary>48 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 5 | let | [directory](../Tests/ClosedLoop/main.swift#L5) |
| 6 | let | [url](../Tests/ClosedLoop/main.swift#L6) |
| 7 | let | [raw](../Tests/ClosedLoop/main.swift#L7) |
| 8 | let | [photo](../Tests/ClosedLoop/main.swift#L8) |
| 9 | let | [extent](../Tests/ClosedLoop/main.swift#L9) |
| 10 | struct | [Sample](../Tests/ClosedLoop/main.swift#L10) |
| 11 | let | [Sample.grid](../Tests/ClosedLoop/main.swift#L11) |
| 12 | let | [Sample.people](../Tests/ClosedLoop/main.swift#L12) |
| 13 | let | [Sample.portrait](../Tests/ClosedLoop/main.swift#L13) |
| 14 | init | [Sample.init(_:)](../Tests/ClosedLoop/main.swift#L14) |
| 32 | var | [Sample.luma](../Tests/ClosedLoop/main.swift#L32) |
| 34 | let | [source](../Tests/ClosedLoop/main.swift#L34) |
| 35 | let | [ref](../Tests/ClosedLoop/main.swift#L35) |
| 37 | let | [subject](../Tests/ClosedLoop/main.swift#L37) |
| 38 | let | [scene](../Tests/ClosedLoop/main.swift#L38) |
| 39 | let | [candidates](../Tests/ClosedLoop/main.swift#L39) |
| 44 | struct | [Measurement](../Tests/ClosedLoop/main.swift#L44) |
| 45 | let | [Measurement.axisError](../Tests/ClosedLoop/main.swift#L45) |
| 45 | let | [Measurement.footroom](../Tests/ClosedLoop/main.swift#L45) |
| 45 | let | [Measurement.headroom](../Tests/ClosedLoop/main.swift#L45) |
| 45 | let | [Measurement.verticalError](../Tests/ClosedLoop/main.swift#L45) |
| 46 | init | [Measurement.init(_:goal:)](../Tests/ClosedLoop/main.swift#L46) |
| 52 | var | [Measurement.valid](../Tests/ClosedLoop/main.swift#L52) |
| 54 | struct | [Step](../Tests/ClosedLoop/main.swift#L54) |
| 55 | let | [Step.rect](../Tests/ClosedLoop/main.swift#L55) |
| 56 | let | [Step.direction](../Tests/ClosedLoop/main.swift#L56) |
| 56 | let | [Step.state](../Tests/ClosedLoop/main.swift#L56) |
| 57 | let | [Step.measured](../Tests/ClosedLoop/main.swift#L57) |
| 59 | struct | [Scenario](../Tests/ClosedLoop/main.swift#L59) |
| 60 | let | [Scenario.id](../Tests/ClosedLoop/main.swift#L60) |
| 60 | let | [Scenario.name](../Tests/ClosedLoop/main.swift#L60) |
| 61 | let | [Scenario.dx](../Tests/ClosedLoop/main.swift#L61) |
| 61 | let | [Scenario.dy](../Tests/ClosedLoop/main.swift#L61) |
| 61 | let | [Scenario.side](../Tests/ClosedLoop/main.swift#L61) |
| 62 | let | [Scenario.expected](../Tests/ClosedLoop/main.swift#L62) |
| 63 | let | [Scenario.reverse](../Tests/ClosedLoop/main.swift#L63) |
| 65 | struct | [Trial](../Tests/ClosedLoop/main.swift#L65) |
| 66 | let | [Trial.scenario](../Tests/ClosedLoop/main.swift#L66) |
| 67 | var | [Trial.steps](../Tests/ClosedLoop/main.swift#L67) |
| 68 | var | [Trial.outcome](../Tests/ClosedLoop/main.swift#L68) |
| 69 | var | [Trial.passed](../Tests/ClosedLoop/main.swift#L69) |
| 70 | var | [Trial.cues](../Tests/ClosedLoop/main.swift#L70) |
| 72 | func | [simulate(_:)](../Tests/ClosedLoop/main.swift#L72) |
| 117 | let | [file](../Tests/ClosedLoop/main.swift#L117) |
| 118 | let | [scenarios](../Tests/ClosedLoop/main.swift#L118) |
| 120 | let | [trials](../Tests/ClosedLoop/main.swift#L120) |
| 127 | let | [report](../Tests/ClosedLoop/main.swift#L127) |
| 128 | let | [encoder](../Tests/ClosedLoop/main.swift#L128) |

</details>

### [Tests/Discovery/main.swift](../Tests/Discovery/main.swift)

<details><summary>17 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 5 | func | [top(_:)](../Tests/Discovery/main.swift#L5) |
| 6 | func | [xy(_:)](../Tests/Discovery/main.swift#L6) |
| 8 | struct | [Frame](../Tests/Discovery/main.swift#L8) |
| 9 | let | [Frame.bodies](../Tests/Discovery/main.swift#L9) |
| 9 | let | [Frame.faces](../Tests/Discovery/main.swift#L9) |
| 9 | let | [Frame.grid](../Tests/Discovery/main.swift#L9) |
| 9 | let | [Frame.pets](../Tests/Discovery/main.swift#L9) |
| 10 | let | [Frame.handler](../Tests/Discovery/main.swift#L10) |
| 11 | var | [Frame.light](../Tests/Discovery/main.swift#L11) |
| 12 | init | [Frame.init(_:)](../Tests/Discovery/main.swift#L12) |
| 30 | func | [score(_:)](../Tests/Discovery/main.swift#L30) |
| 36 | struct | [Choice](../Tests/Discovery/main.swift#L36) |
| 37 | let | [Choice.frame](../Tests/Discovery/main.swift#L37) |
| 37 | let | [Choice.plan](../Tests/Discovery/main.swift#L37) |
| 37 | let | [Choice.value](../Tests/Discovery/main.swift#L37) |
| 39 | func | [test(_:)](../Tests/Discovery/main.swift#L39) |
| 145 | var | [data](../Tests/Discovery/main.swift#L145) |

</details>

### [Tests/Discovery/report.py](../Tests/Discovery/report.py)

<details><summary>4 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 16 | def | [inside](../Tests/Discovery/report.py#L16) |
| 22 | def | [area](../Tests/Discovery/report.py#L22) |
| 27 | def | [metrics](../Tests/Discovery/report.py#L27) |
| 43 | def | [card](../Tests/Discovery/report.py#L43) |

</details>

### [Tests/FieldTrial/main.swift](../Tests/FieldTrial/main.swift)

<details><summary>37 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 5 | let | [fm](../Tests/FieldTrial/main.swift#L5) |
| 6 | let | [tmp](../Tests/FieldTrial/main.swift#L6) |
| 9 | let | [library](../Tests/FieldTrial/main.swift#L9) |
| 10 | let | [scene](../Tests/FieldTrial/main.swift#L10) |
| 11 | let | [preview](../Tests/FieldTrial/main.swift#L11) |
| 12 | let | [photo](../Tests/FieldTrial/main.swift#L12) |
| 13 | let | [base](../Tests/FieldTrial/main.swift#L13) |
| 14 | let | [pose](../Tests/FieldTrial/main.swift#L14) |
| 15 | let | [scout](../Tests/FieldTrial/main.swift#L15) |
| 16 | let | [framing](../Tests/FieldTrial/main.swift#L16) |
| 17 | let | [view](../Tests/FieldTrial/main.swift#L17) |
| 18 | let | [zoom](../Tests/FieldTrial/main.swift#L18) |
| 19 | let | [offLevel](../Tests/FieldTrial/main.swift#L19) |
| 22 | func | [record(_:ai:)](../Tests/FieldTrial/main.swift#L22) |
| 40 | let | [initial](../Tests/FieldTrial/main.swift#L40) |
| 42 | let | [history](../Tests/FieldTrial/main.swift#L42) |
| 47 | let | [recent](../Tests/FieldTrial/main.swift#L47) |
| 51 | let | [local](../Tests/FieldTrial/main.swift#L51) |
| 60 | let | [failed](../Tests/FieldTrial/main.swift#L60) |
| 65 | let | [afterFailure](../Tests/FieldTrial/main.swift#L65) |
| 68 | let | [archiveURL](../Tests/FieldTrial/main.swift#L68) |
| 68 | let | [extracted](../Tests/FieldTrial/main.swift#L68) |
| 72 | let | [afterDelete](../Tests/FieldTrial/main.swift#L72) |
| 74 | let | [unzip](../Tests/FieldTrial/main.swift#L74) |
| 79 | let | [members](../Tests/FieldTrial/main.swift#L79) |
| 80 | let | [manifest](../Tests/FieldTrial/main.swift#L80) |
| 81 | let | [folder](../Tests/FieldTrial/main.swift#L81) |
| 82 | let | [exported](../Tests/FieldTrial/main.swift#L82) |
| 88 | let | [json](../Tests/FieldTrial/main.swift#L88) |
| 92 | let | [legacy](../Tests/FieldTrial/main.swift#L92) |
| 92 | let | [legacyID](../Tests/FieldTrial/main.swift#L92) |
| 94 | let | [historical](../Tests/FieldTrial/main.swift#L94) |
| 97 | let | [stale](../Tests/FieldTrial/main.swift#L97) |
| 99 | let | [restored](../Tests/FieldTrial/main.swift#L99) |
| 102 | let | [cleared](../Tests/FieldTrial/main.swift#L102) |
| 105 | let | [afterClear](../Tests/FieldTrial/main.swift#L105) |
| 105 | let | [next](../Tests/FieldTrial/main.swift#L105) |

</details>

### [Tests/Media/main.swift](../Tests/Media/main.swift)

<details><summary>5 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 4 | let | [h](../Tests/Media/main.swift#L4) |
| 4 | let | [w](../Tests/Media/main.swift#L4) |
| 46 | var | [accurate](../Tests/Media/main.swift#L46) |
| 46 | var | [found](../Tests/Media/main.swift#L46) |
| 46 | var | [total](../Tests/Media/main.swift#L46) |

</details>

### [Tests/Replay/main.swift](../Tests/Replay/main.swift)

<details><summary>3 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 4 | let | [options](../Tests/Replay/main.swift#L4) |
| 6 | var | [stable](../Tests/Replay/main.swift#L6) |
| 7 | let | [base](../Tests/Replay/main.swift#L7) |

</details>

### [Tests/Special/inputs.py](../Tests/Special/inputs.py)

从文件顶部读顺序执行的脚本或测试入口。

### [Tests/Special/main.swift](../Tests/Special/main.swift)

<details><summary>11 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 8 | struct | [Input](../Tests/Special/main.swift#L8) |
| 9 | let | [Input.kind](../Tests/Special/main.swift#L9) |
| 9 | let | [Input.path](../Tests/Special/main.swift#L9) |
| 10 | let | [Input.points](../Tests/Special/main.swift#L10) |
| 11 | let | [Input.video](../Tests/Special/main.swift#L11) |
| 13 | func | [rect(_:)](../Tests/Special/main.swift#L13) |
| 14 | func | [flip(_:)](../Tests/Special/main.swift#L14) |
| 15 | func | [process(_:)](../Tests/Special/main.swift#L15) |
| 105 | let | [inputs](../Tests/Special/main.swift#L105) |
| 106 | var | [results](../Tests/Special/main.swift#L106) |
| 113 | func | [recovery(_:other:)](../Tests/Special/main.swift#L113) |

</details>

### [Tests/Special/run.py](../Tests/Special/run.py)

<details><summary>3 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 18 | def | [iou](../Tests/Special/run.py#L18) |
| 25 | def | [measure](../Tests/Special/run.py#L25) |
| 63 | def | [fmt](../Tests/Special/run.py#L63) |

</details>

### [Tests/Special/verify_geometry.py](../Tests/Special/verify_geometry.py)

<details><summary>1 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 9 | def | [check](../Tests/Special/verify_geometry.py#L9) |

</details>

### [Tests/StyleStudy/report.py](../Tests/StyleStudy/report.py)

<details><summary>9 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 13 | def | [crop](../Tests/StyleStudy/report.py#L13) |
| 18 | def | [preview](../Tests/StyleStudy/report.py#L18) |
| 31 | def | [img](../Tests/StyleStudy/report.py#L31) |
| 38 | def | [rank](../Tests/StyleStudy/report.py#L38) |
| 41 | def | [tally](../Tests/StyleStudy/report.py#L41) |
| 46 | def | [outcome](../Tests/StyleStudy/report.py#L46) |
| 53 | def | [counts](../Tests/StyleStudy/report.py#L53) |
| 56 | def | [annotated](../Tests/StyleStudy/report.py#L56) |
| 110 | def | [pack](../Tests/StyleStudy/report.py#L110) |

</details>

### [Tests/Subject/AI/report.py](../Tests/Subject/AI/report.py)

<details><summary>2 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 15 | def | [allplans](../Tests/Subject/AI/report.py#L15) |
| 43 | def | [count](../Tests/Subject/AI/report.py#L43) |

</details>

### [Tests/Subject/AI/send.py](../Tests/Subject/AI/send.py)

<details><summary>3 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 11 | class | [NoRedirect](../Tests/Subject/AI/send.py#L11) |
| 12 | def | [NoRedirect.redirect_request](../Tests/Subject/AI/send.py#L12) |
| 15 | def | [run](../Tests/Subject/AI/send.py#L15) |

</details>

### [Tests/Subject/Modes/report.py](../Tests/Subject/Modes/report.py)

<details><summary>2 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 19 | def | [reason](../Tests/Subject/Modes/report.py#L19) |
| 53 | def | [fraction](../Tests/Subject/Modes/report.py#L53) |

</details>

### [Tests/Subject/Tap/AIStudy.swift](../Tests/Subject/Tap/AIStudy.swift)

<details><summary>7 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 5 | enum | [AIPhase](../Tests/Subject/Tap/AIStudy.swift#L5) |
| 5 | case | [AIPhase.evaluate](../Tests/Subject/Tap/AIStudy.swift#L5) |
| 5 | case | [AIPhase.prepare](../Tests/Subject/Tap/AIStudy.swift#L5) |
| 9 | enum | [AIStudy](../Tests/Subject/Tap/AIStudy.swift#L9) |
| 10 | func | [AIStudy.prepare(dir:prefix:frame:portrait:)](../Tests/Subject/Tap/AIStudy.swift#L10) |
| 18 | func | [AIStudy.evaluate(dir:prefix:row:photo:locked:portrait:frame:replay:)](../Tests/Subject/Tap/AIStudy.swift#L18) |
| 87 | func | [AIStudy.run(_:)](../Tests/Subject/Tap/AIStudy.swift#L87) |

</details>

### [Tests/Subject/Tap/DiscoveryStudy.swift](../Tests/Subject/Tap/DiscoveryStudy.swift)

<details><summary>5 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 5 | enum | [DiscoveryStudy](../Tests/Subject/Tap/DiscoveryStudy.swift#L5) |
| 7 | let | [DiscoveryStudy.cases](../Tests/Subject/Tap/DiscoveryStudy.swift#L7) |
| 9 | func | [DiscoveryStudy.run(_:)](../Tests/Subject/Tap/DiscoveryStudy.swift#L9) |
| 64 | enum | [SwiftTapFixtures](../Tests/Subject/Tap/DiscoveryStudy.swift#L64) |
| 64 | let | [SwiftTapFixtures.all](../Tests/Subject/Tap/DiscoveryStudy.swift#L64) |

</details>

### [Tests/Subject/Tap/ModeStudy.swift](../Tests/Subject/Tap/ModeStudy.swift)

<details><summary>16 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 5 | let | [tapModes](../Tests/Subject/Tap/ModeStudy.swift#L5) |
| 7 | let | [outdoorCases](../Tests/Subject/Tap/ModeStudy.swift#L7) |
| 28 | struct | [ModeReference](../Tests/Subject/Tap/ModeStudy.swift#L28) |
| 29 | let | [ModeReference.frame](../Tests/Subject/Tap/ModeStudy.swift#L29) |
| 29 | let | [ModeReference.note](../Tests/Subject/Tap/ModeStudy.swift#L29) |
| 29 | let | [ModeReference.title](../Tests/Subject/Tap/ModeStudy.swift#L29) |
| 30 | init | [ModeReference.init(_:_:_:_:_:)](../Tests/Subject/Tap/ModeStudy.swift#L30) |
| 37 | let | [referenceWindows](../Tests/Subject/Tap/ModeStudy.swift#L37) |
| 59 | struct | [ModeSelection](../Tests/Subject/Tap/ModeStudy.swift#L59) |
| 60 | let | [ModeSelection.note](../Tests/Subject/Tap/ModeStudy.swift#L60) |
| 60 | let | [ModeSelection.rank](../Tests/Subject/Tap/ModeStudy.swift#L60) |
| 60 | let | [ModeSelection.source](../Tests/Subject/Tap/ModeStudy.swift#L60) |
| 60 | let | [ModeSelection.title](../Tests/Subject/Tap/ModeStudy.swift#L60) |
| 61 | let | [ModeSelection.choice](../Tests/Subject/Tap/ModeStudy.swift#L61) |
| 63 | func | [modeSelections(_:scene:shown:eligible:proposals:photo:scout:lens:)](../Tests/Subject/Tap/ModeStudy.swift#L63) |
| 96 | func | [runModes()](../Tests/Subject/Tap/ModeStudy.swift#L96) |

</details>

### [Tests/Subject/Tap/ShotEvaluation.swift](../Tests/Subject/Tap/ShotEvaluation.swift)

<details><summary>7 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 10 | func | [xy(_:)](../Tests/Subject/Tap/ShotEvaluation.swift#L10) |
| 11 | func | [area(_:)](../Tests/Subject/Tap/ShotEvaluation.swift#L11) |
| 12 | func | [iou(_:_:)](../Tests/Subject/Tap/ShotEvaluation.swift#L12) |
| 16 | func | [crop(_:_:)](../Tests/Subject/Tap/ShotEvaluation.swift#L16) |
| 19 | func | [jpeg(_:_:)](../Tests/Subject/Tap/ShotEvaluation.swift#L19) |
| 24 | func | [trial(_:_:_:allModes:ai:)](../Tests/Subject/Tap/ShotEvaluation.swift#L24) |
| 215 | func | [runShots()](../Tests/Subject/Tap/ShotEvaluation.swift#L215) |

</details>

### [Tests/Subject/Tap/StyleStudy.swift](../Tests/Subject/Tap/StyleStudy.swift)

<details><summary>9 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 6 | enum | [StyleStudy](../Tests/Subject/Tap/StyleStudy.swift#L6) |
| 7 | struct | [StyleStudy.Input](../Tests/Subject/Tap/StyleStudy.swift#L7) |
| 7 | let | [StyleStudy.Input.file](../Tests/Subject/Tap/StyleStudy.swift#L7) |
| 7 | let | [StyleStudy.Input.name](../Tests/Subject/Tap/StyleStudy.swift#L7) |
| 7 | let | [StyleStudy.Input.style](../Tests/Subject/Tap/StyleStudy.swift#L7) |
| 7 | let | [StyleStudy.Input.tap](../Tests/Subject/Tap/StyleStudy.swift#L7) |
| 7 | let | [StyleStudy.Input.why](../Tests/Subject/Tap/StyleStudy.swift#L7) |
| 7 | let | [StyleStudy.Input.window](../Tests/Subject/Tap/StyleStudy.swift#L7) |
| 8 | func | [StyleStudy.run()](../Tests/Subject/Tap/StyleStudy.swift#L8) |

</details>

### [Tests/Subject/Tap/main.swift](../Tests/Subject/Tap/main.swift)

<details><summary>24 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 9 | struct | [TapCase](../Tests/Subject/Tap/main.swift#L9) |
| 10 | let | [TapCase.file](../Tests/Subject/Tap/main.swift#L10) |
| 10 | let | [TapCase.kind](../Tests/Subject/Tap/main.swift#L10) |
| 10 | let | [TapCase.name](../Tests/Subject/Tap/main.swift#L10) |
| 11 | let | [TapCase.point](../Tests/Subject/Tap/main.swift#L11) |
| 12 | let | [TapCase.expected](../Tests/Subject/Tap/main.swift#L12) |
| 13 | let | [TapCase.minimum](../Tests/Subject/Tap/main.swift#L13) |
| 15 | init | [TapCase.init(_:_:_:_:_:_:_:_:_:_:)](../Tests/Subject/Tap/main.swift#L15) |
| 25 | let | [cases](../Tests/Subject/Tap/main.swift#L25) |
| 36 | let | [validationCases](../Tests/Subject/Tap/main.swift#L36) |
| 40 | let | [deskCases](../Tests/Subject/Tap/main.swift#L40) |
| 45 | let | [ci](../Tests/Subject/Tap/main.swift#L45) |
| 46 | func | [load(_:)](../Tests/Subject/Tap/main.swift#L46) |
| 54 | struct | [TapFrame](../Tests/Subject/Tap/main.swift#L54) |
| 55 | let | [TapFrame.handler](../Tests/Subject/Tap/main.swift#L55) |
| 55 | let | [TapFrame.image](../Tests/Subject/Tap/main.swift#L55) |
| 55 | let | [TapFrame.scout](../Tests/Subject/Tap/main.swift#L55) |
| 58 | var | [TapFrame.levelScout](../Tests/Subject/Tap/main.swift#L58) |
| 62 | let | [TapFrame.bodies](../Tests/Subject/Tap/main.swift#L62) |
| 62 | let | [TapFrame.faces](../Tests/Subject/Tap/main.swift#L62) |
| 62 | let | [TapFrame.pets](../Tests/Subject/Tap/main.swift#L62) |
| 63 | init | [TapFrame.init(_:bodyThreshold:)](../Tests/Subject/Tap/main.swift#L63) |
| 79 | func | [TapFrame.pick(_:prior:)](../Tests/Subject/Tap/main.swift#L79) |
| 104 | var | [passed](../Tests/Subject/Tap/main.swift#L104) |

</details>

### [Tests/Subject/Tap/review.py](../Tests/Subject/Tap/review.py)

<details><summary>2 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 16 | def | [photo](../Tests/Subject/Tap/review.py#L16) |
| 35 | def | [counts](../Tests/Subject/Tap/review.py#L35) |

</details>

### [Tests/Subject/main.swift](../Tests/Subject/main.swift)

<details><summary>23 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 5 | var | [failures](../Tests/Subject/main.swift#L5) |
| 6 | func | [check(_:_:)](../Tests/Subject/main.swift#L6) |
| 10 | func | [rect(_:_:_:_:)](../Tests/Subject/main.swift#L10) |
| 13 | func | [flip(_:)](../Tests/Subject/main.swift#L13) |
| 14 | func | [sample(_:_:_:preview:)](../Tests/Subject/main.swift#L14) |
| 42 | let | [scout](../Tests/Subject/main.swift#L42) |
| 43 | let | [cat](../Tests/Subject/main.swift#L43) |
| 44 | let | [body](../Tests/Subject/main.swift#L44) |
| 45 | let | [tap](../Tests/Subject/main.swift#L45) |
| 46 | func | [pick(_:_:_:)](../Tests/Subject/main.swift#L46) |
| 52 | let | [other](../Tests/Subject/main.swift#L52) |
| 54 | let | [selected](../Tests/Subject/main.swift#L54) |
| 56 | let | [solo](../Tests/Subject/main.swift#L56) |
| 57 | let | [crop](../Tests/Subject/main.swift#L57) |
| 58 | let | [shot](../Tests/Subject/main.swift#L58) |
| 59 | let | [tracker](../Tests/Subject/main.swift#L59) |
| 60 | let | [live](../Tests/Subject/main.swift#L60) |
| 61 | func | [track(_:)](../Tests/Subject/main.swift#L61) |
| 68 | let | [face](../Tests/Subject/main.swift#L68) |
| 71 | let | [locked](../Tests/Subject/main.swift#L71) |
| 74 | let | [blank](../Tests/Subject/main.swift#L74) |
| 76 | let | [tall](../Tests/Subject/main.swift#L76) |
| 77 | let | [moving](../Tests/Subject/main.swift#L77) |

</details>

### [Tests/discovery.sh](../Tests/discovery.sh)

从文件顶部读顺序执行的脚本或测试入口。

### [Tests/main.swift](../Tests/main.swift)

<details><summary>45 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 12 | var | [a](../Tests/main.swift#L12) |
| 22 | let | [flat](../Tests/main.swift#L22) |
| 23 | let | [middle](../Tests/main.swift#L23) |
| 24 | let | [center](../Tests/main.swift#L24) |
| 29 | let | [left](../Tests/main.swift#L29) |
| 30 | let | [options](../Tests/main.swift#L30) |
| 33 | var | [image](../Tests/main.swift#L33) |
| 35 | let | [line](../Tests/main.swift#L35) |
| 38 | var | [st](../Tests/main.swift#L38) |
| 45 | let | [pans](../Tests/main.swift#L45) |
| 47 | let | [identity](../Tests/main.swift#L47) |
| 48 | let | [wideScout](../Tests/main.swift#L48) |
| 49 | let | [normalScout](../Tests/main.swift#L49) |
| 50 | let | [mainWindow](../Tests/main.swift#L50) |
| 124 | extension | [ShotPlan](../Tests/main.swift#L124) |
| 125 | func | [ShotPlan.sample(pose:box:isFace:live:)](../Tests/main.swift#L125) |
| 130 | let | [shot](../Tests/main.swift#L130) |
| 133 | let | [turned](../Tests/main.swift#L133) |
| 135 | let | [backToWide](../Tests/main.swift#L135) |
| 143 | let | [portrait](../Tests/main.swift#L143) |
| 146 | let | [fixed](../Tests/main.swift#L146) |
| 149 | let | [scenePlan](../Tests/main.swift#L149) |
| 155 | func | [scene(_:)](../Tests/main.swift#L155) |
| 160 | var | [failed](../Tests/main.swift#L160) |
| 161 | func | [check(_:_:_:person:secondary:)](../Tests/main.swift#L161) |
| 181 | let | [body](../Tests/main.swift#L181) |
| 182 | let | [head](../Tests/main.swift#L182) |
| 187 | let | [diagonal](../Tests/main.swift#L187) |
| 189 | let | [mountain](../Tests/main.swift#L189) |
| 190 | let | [leftScene](../Tests/main.swift#L190) |
| 191 | let | [rightScene](../Tests/main.swift#L191) |
| 211 | let | [replyJSON](../Tests/main.swift#L211) |
| 212 | let | [response](../Tests/main.swift#L212) |
| 214 | let | [protected](../Tests/main.swift#L214) |
| 216 | let | [imageCrop](../Tests/main.swift#L216) |
| 225 | let | [testProbe](../Tests/main.swift#L225) |
| 227 | let | [modelData](../Tests/main.swift#L227) |
| 229 | let | [customID](../Tests/main.swift#L229) |
| 230 | let | [customProbe](../Tests/main.swift#L230) |
| 232 | let | [customData](../Tests/main.swift#L232) |
| 373 | let | [primaryFace](../Tests/main.swift#L373) |
| 374 | var | [backlit](../Tests/main.swift#L374) |
| 376 | let | [reading](../Tests/main.swift#L376) |
| 379 | let | [reversePose](../Tests/main.swift#L379) |
| 382 | let | [requestWithLens](../Tests/main.swift#L382) |

</details>

### [Tests/media.sh](../Tests/media.sh)

从文件顶部读顺序执行的脚本或测试入口。

### [Tests/run.sh](../Tests/run.sh)

从文件顶部读顺序执行的脚本或测试入口。

### [Tests/special.sh](../Tests/special.sh)

从文件顶部读顺序执行的脚本或测试入口。

## 更新

在仓库根目录执行：

```sh
python3 Tools/CodeIndex/build.py
python3 Tools/CodeIndex/build.py --check
```
