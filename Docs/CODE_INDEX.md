# Aim 源码索引

从功能入口往下读，或搜索类型名、方法名、状态变量名。
覆盖 39 个源码与脚本文件，定位到 963 个声明。Swift 取自语法树，含扩展和模拟器条件分支；Python 收录类、函数、方法；Shell 提供文件入口。不收录函数内局部符号、照片、测试产物和索引工具自身。

[相机流程图](Photography/camera-flow.md) · [机器可读索引](code-index.json)

## 按功能跳转

箭头表示建议阅读顺序；跨帧、队列和网络的步骤不一定直接互调。

| 想看什么 | 从左到右阅读 |
| --- | --- |
| 打开相机 | [App.application](../Aim/Camera.swift#L13) → [Camera.viewDidLoad](../Aim/Camera.swift#L1540) → [Camera.setup](../Aim/Camera.swift#L1698) → [Camera.captureOutput](../Aim/Camera.swift#L1756) |
| 点选红车 / 自动发现 | [Camera.selectSubject](../Aim/Camera.swift#L1266) → [Camera.startPreview](../Aim/Camera.swift#L667) → [SubjectSeed.detect](../Aim/Photography.swift#L1002) → [Camera.showSubject](../Aim/Camera.swift#L683) |
| 稳住后推荐 | [Camera.chooseRecommendation](../Aim/Camera.swift#L309) → [Camera.recommend](../Aim/Camera.swift#L1289) → [Camera.consume](../Aim/Camera.swift#L1848) → [Camera.rank](../Aim/Camera.swift#L1338) |
| AI 提案到方案卡 | [CompositionFrame.context](../Aim/Composition.swift#L34) → [Camera.sendScene](../Aim/Camera.swift#L347) → [PhoneAI.request](../Aim/Guide.swift#L726) → [PhoneAI.decode](../Aim/Guide.swift#L756) → [CompositionFrame.cards](../Aim/Composition.swift#L83) → [Camera.renderOptions](../Aim/Camera.swift#L1483) |
| 本地推荐 / AI 复评 | [LocalScene.select](../Aim/Photography.swift#L784) → [LocalScene.ranked](../Aim/Photography.swift#L886) → [Camera.sendReview](../Aim/Camera.swift#L419) |
| 推荐人物站位 | [Camera.planShot](../Aim/Camera.swift#L494) → [Camera.standingOptions](../Aim/Camera.swift#L622) → [Placement.views](../Aim/Guide.swift#L901) |
| 选卡、变焦、跟踪 | [Camera.pickConfirmed](../Aim/Camera.swift#L1246) → [Camera.beginShot](../Aim/Camera.swift#L846) → [Scout.zoom](../Aim/Guide.swift#L339) → [AnchorTracker.update](../Aim/Photography.swift#L303) → [MultiGuide.update](../Aim/Photography.swift#L404) → [Camera.steer](../Aim/Camera.swift#L947) |
| 快门到相册 | [Camera.tap](../Aim/Camera.swift#L1921) → [Camera.shoot](../Aim/Camera.swift#L1941) → [Camera.photoOutput(_:didFinishProcessingPhoto:error:)](../Aim/Camera.swift#L1967) |
| 取消与过期回包 | [Camera.cancelSelection](../Aim/Camera.swift#L1179) → [Camera.originalView](../Aim/Camera.swift#L1194) → [Camera.revision](../Aim/Camera.swift#L1009) → [Camera.stopReview](../Aim/Camera.swift#L383) |
| 模拟器与实拍回放 | [Camera.replayRecommend](../Aim/Replay.swift#L141) → [Camera.replayTick](../Aim/Replay.swift#L199) → [ReplayTests.testDiscoveryAndManualIntent](../AimUITests/ReplayTests.swift#L93) → [DiscoveryStudy.run](../Tests/Subject/Tap/DiscoveryStudy.swift#L9) → [AIStudy.evaluate](../Tests/Subject/Tap/AIStudy.swift#L18) |

## 常用状态

| 符号 | 看它能回答什么 |
| --- | --- |
| [Camera.selectedSubject](../Aim/Camera.swift#L642) | 当前白框属于谁？ |
| [SubjectSeed.userSelected](../Aim/Photography.swift#L967) | 这是谁选的：用户还是自动扫描？ |
| [Camera.pending](../Aim/Camera.swift#L697) | 哪次推荐正在等待稳定帧？ |
| [Camera.revision](../Aim/Camera.swift#L1009) | 这次异步结果还属于当前操作吗？ |
| [PhotoPlan.subjectIds](../Aim/Photography.swift#L95) | 这张 AI 卡要求拍哪几个主体？ |
| [Camera.steering](../Aim/Camera.swift#L919) | 当前执行的是哪个镜头和取景目标？ |

## 按文件查声明

按文件展开；方法保留参数标签，同名回调可分别定位。

### [Aim/Camera.swift](../Aim/Camera.swift)

<details><summary>223 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 11 | class | [App](../Aim/Camera.swift#L11) |
| 12 | var | [App.window](../Aim/Camera.swift#L12) |
| 13 | func | [App.application(_:didFinishLaunchingWithOptions:)](../Aim/Camera.swift#L13) |
| 21 | class | [Camera](../Aim/Camera.swift#L21) |
| 22 | let | [Camera.photo](../Aim/Camera.swift#L22) |
| 22 | let | [Camera.session](../Aim/Camera.swift#L22) |
| 23 | let | [Camera.queue](../Aim/Camera.swift#L23) |
| 24 | let | [Camera.frame](../Aim/Camera.swift#L24) |
| 24 | let | [Camera.shutter](../Aim/Camera.swift#L24) |
| 24 | let | [Camera.status](../Aim/Camera.swift#L24) |
| 25 | var | [Camera.preview](../Aim/Camera.swift#L25) |
| 26 | var | [Camera.active](../Aim/Camera.swift#L26) |
| 26 | var | [Camera.busy](../Aim/Camera.swift#L26) |
| 26 | var | [Camera.lastTime](../Aim/Camera.swift#L26) |
| 27 | let | [Camera.motion](../Aim/Camera.swift#L27) |
| 28 | let | [Camera.level](../Aim/Camera.swift#L28) |
| 30 | let | [Camera.replayEnabled](../Aim/Camera.swift#L30) |
| 31 | var | [Camera.replay](../Aim/Camera.swift#L31) |
| 32 | let | [Camera.replayView](../Aim/Camera.swift#L32) |
| 34 | var | [Camera.angles](../Aim/Camera.swift#L34) |
| 35 | let | [Camera.ci](../Aim/Camera.swift#L35) |
| 36 | struct | [Camera.Option](../Aim/Camera.swift#L36) |
| 37 | let | [Camera.Option.framing](../Aim/Camera.swift#L37) |
| 38 | let | [Camera.Option.score](../Aim/Camera.swift#L38) |
| 39 | let | [Camera.Option.thumbnail](../Aim/Camera.swift#L39) |
| 40 | var | [Camera.Option.plan](../Aim/Camera.swift#L40) |
| 41 | var | [Camera.Option.estimated](../Aim/Camera.swift#L41) |
| 42 | var | [Camera.Option.placement](../Aim/Camera.swift#L42) |
| 43 | var | [Camera.Option.portrait](../Aim/Camera.swift#L43) |
| 45 | enum | [Camera.DeviceKey](../Aim/Camera.swift#L45) |
| 46 | let | [Camera.DeviceKey.query](../Aim/Camera.swift#L46) |
| 51 | func | [Camera.DeviceKey.read()](../Aim/Camera.swift#L51) |
| 58 | func | [Camera.DeviceKey.save(_:)](../Aim/Camera.swift#L58) |
| 67 | func | [Camera.DeviceKey.remove()](../Aim/Camera.swift#L67) |
| 72 | func | [Camera.makeRequest(_:_:_:mainSide:context:gateway:token:candidateKey:model:)](../Aim/Camera.swift#L72) |
| 90 | let | [Camera.encoding](../Aim/Camera.swift#L90) |
| 91 | var | [Camera.cloudRevision](../Aim/Camera.swift#L91) |
| 92 | var | [Camera.cloudInFlight](../Aim/Camera.swift#L92) |
| 93 | func | [Camera.prepareRequest(_:provider:mode:images:candidateKey:candidateModel:completion:)](../Aim/Camera.swift#L93) |
| 122 | class | [Camera.NoRedirect](../Aim/Camera.swift#L122) |
| 123 | func | [Camera.NoRedirect.urlSession(_:task:willPerformHTTPRedirection:newRequest:completionHandler:)](../Aim/Camera.swift#L123) |
| 125 | func | [Camera.startRequest(_:provider:probe:model:completion:)](../Aim/Camera.swift#L125) |
| 145 | func | [Camera.failure(_:_:_:)](../Aim/Camera.swift#L145) |
| 160 | var | [Camera.selectedModel](../Aim/Camera.swift#L160) |
| 161 | func | [Camera.enableAI(model:)](../Aim/Camera.swift#L161) |
| 166 | func | [Camera.checkConnection(candidateKey:model:enableOnSuccess:)](../Aim/Camera.swift#L166) |
| 184 | func | [Camera.editAIKey()](../Aim/Camera.swift#L184) |
| 185 | func | [Camera.configureOpenAI(settings:)](../Aim/Camera.swift#L185) |
| 250 | let | [Camera.composeButton](../Aim/Camera.swift#L250) |
| 251 | let | [Camera.compareButton](../Aim/Camera.swift#L251) |
| 252 | let | [Camera.shotReason](../Aim/Camera.swift#L252) |
| 253 | var | [Camera.localList](../Aim/Camera.swift#L253) |
| 254 | var | [Camera.remoteList](../Aim/Camera.swift#L254) |
| 255 | var | [Camera.lastFailure](../Aim/Camera.swift#L255) |
| 256 | var | [Camera.remoteModel](../Aim/Camera.swift#L256) |
| 257 | var | [Camera.showingCloud](../Aim/Camera.swift#L257) |
| 258 | func | [Camera.clearComparison()](../Aim/Camera.swift#L258) |
| 267 | func | [Camera.toggleSource()](../Aim/Camera.swift#L267) |
| 278 | func | [Camera.setupDirect()](../Aim/Camera.swift#L278) |
| 290 | var | [Camera.hasAIKey](../Aim/Camera.swift#L290) |
| 296 | func | [Camera.changeAI()](../Aim/Camera.swift#L296) |
| 302 | func | [Camera.setAIEnabled(_:)](../Aim/Camera.swift#L302) |
| 309 | func | [Camera.chooseRecommendation()](../Aim/Camera.swift#L309) |
| 317 | func | [Camera.chooseComposition()](../Aim/Camera.swift#L317) |
| 331 | func | [Camera.publishDirect(_:model:issue:)](../Aim/Camera.swift#L331) |
| 347 | func | [Camera.sendScene(_:_:intent:)](../Aim/Camera.swift#L347) |
| 379 | let | [Camera.review](../Aim/Camera.swift#L379) |
| 380 | var | [Camera.pool](../Aim/Camera.swift#L380) |
| 381 | var | [Camera.gateway](../Aim/Camera.swift#L381) |
| 381 | var | [Camera.sessionToken](../Aim/Camera.swift#L381) |
| 382 | var | [Camera.reviewTask](../Aim/Camera.swift#L382) |
| 383 | func | [Camera.stopReview()](../Aim/Camera.swift#L383) |
| 389 | func | [Camera.chooseJudge()](../Aim/Camera.swift#L389) |
| 390 | func | [Camera.chooseProvider()](../Aim/Camera.swift#L390) |
| 399 | func | [Camera.confirmJudge(_:_:)](../Aim/Camera.swift#L399) |
| 418 | struct | [Camera.Ranking](../Aim/Camera.swift#L418) |
| 418 | let | [Camera.Ranking.model](../Aim/Camera.swift#L418) |
| 418 | let | [Camera.Ranking.order](../Aim/Camera.swift#L418) |
| 419 | func | [Camera.sendReview(_:)](../Aim/Camera.swift#L419) |
| 451 | let | [Camera.ranking](../Aim/Camera.swift#L451) |
| 452 | let | [Camera.placeButton](../Aim/Camera.swift#L452) |
| 453 | let | [Camera.border](../Aim/Camera.swift#L453) |
| 453 | let | [Camera.ghost](../Aim/Camera.swift#L453) |
| 453 | let | [Camera.outline](../Aim/Camera.swift#L453) |
| 454 | var | [Camera.planning](../Aim/Camera.swift#L454) |
| 455 | var | [Camera.placement](../Aim/Camera.swift#L455) |
| 456 | var | [Camera.holdHintUntil](../Aim/Camera.swift#L456) |
| 458 | func | [Camera.silhouette(_:)](../Aim/Camera.swift#L458) |
| 469 | func | [Camera.setupPlacement()](../Aim/Camera.swift#L469) |
| 494 | func | [Camera.planShot()](../Aim/Camera.swift#L494) |
| 498 | func | [Camera.screenRect(_:)](../Aim/Camera.swift#L498) |
| 501 | var | [Camera.guideStability](../Aim/Camera.swift#L501) |
| 502 | var | [Camera.roll](../Aim/Camera.swift#L502) |
| 503 | var | [Camera.guidance](../Aim/Camera.swift#L503) |
| 504 | let | [Camera.referenceThumbnail](../Aim/Camera.swift#L504) |
| 507 | let | [Camera.guideLines](../Aim/Camera.swift#L507) |
| 507 | let | [Camera.guideShadow](../Aim/Camera.swift#L507) |
| 508 | var | [Camera.compositionGrid](../Aim/Camera.swift#L508) |
| 509 | var | [Camera.portraitReference](../Aim/Camera.swift#L509) |
| 510 | var | [Camera.guideSegments](../Aim/Camera.swift#L510) |
| 512 | func | [Camera.selectGuides(_:)](../Aim/Camera.swift#L512) |
| 524 | func | [Camera.layoutGuides()](../Aim/Camera.swift#L524) |
| 541 | let | [Camera.portraitMarks](../Aim/Camera.swift#L541) |
| 542 | func | [Camera.drawPortraitMarks(_:live:)](../Aim/Camera.swift#L542) |
| 564 | func | [Camera.hideFrames()](../Aim/Camera.swift#L564) |
| 573 | func | [Camera.corners(_:angle:continuous:)](../Aim/Camera.swift#L573) |
| 598 | func | [Camera.drawFrames(_:)](../Aim/Camera.swift#L598) |
| 622 | func | [Camera.standingOptions(_:grid:marks:scout:)](../Aim/Camera.swift#L622) |
| 642 | var | [Camera.selectedSubject](../Aim/Camera.swift#L642) |
| 643 | var | [Camera.subjectUnavailable](../Aim/Camera.swift#L643) |
| 644 | var | [Camera.previewing](../Aim/Camera.swift#L644) |
| 645 | var | [Camera.previewPoint](../Aim/Camera.swift#L645) |
| 646 | var | [Camera.previewSeed](../Aim/Camera.swift#L646) |
| 647 | var | [Camera.lastScan](../Aim/Camera.swift#L647) |
| 648 | var | [Camera.previewGeneration](../Aim/Camera.swift#L648) |
| 649 | var | [Camera.scanGeneration](../Aim/Camera.swift#L649) |
| 650 | var | [Camera.pendingSeed](../Aim/Camera.swift#L650) |
| 651 | var | [Camera.discoveryCache](../Aim/Camera.swift#L651) |
| 652 | var | [Camera.lastCompositionFrame](../Aim/Camera.swift#L652) |
| 654 | func | [Camera.sameCompositionView(_:)](../Aim/Camera.swift#L654) |
| 667 | func | [Camera.startPreview(_:)](../Aim/Camera.swift#L667) |
| 683 | func | [Camera.showSubject(_:)](../Aim/Camera.swift#L683) |
| 697 | var | [Camera.pending](../Aim/Camera.swift#L697) |
| 698 | var | [Camera.pendingPlacement](../Aim/Camera.swift#L698) |
| 699 | var | [Camera.pendingMode](../Aim/Camera.swift#L699) |
| 700 | var | [Camera.stability](../Aim/Camera.swift#L700) |
| 701 | var | [Camera.requestedAt](../Aim/Camera.swift#L701) |
| 702 | func | [Camera.luminance(_:)](../Aim/Camera.swift#L702) |
| 727 | var | [Camera.currentDevice](../Aim/Camera.swift#L727) |
| 728 | var | [Camera.mainSpan](../Aim/Camera.swift#L728) |
| 729 | var | [Camera.meteredTarget](../Aim/Camera.swift#L729) |
| 730 | var | [Camera.lastMeter](../Aim/Camera.swift#L730) |
| 731 | var | [Camera.lastLight](../Aim/Camera.swift#L731) |
| 732 | var | [Camera.lastLightTime](../Aim/Camera.swift#L732) |
| 733 | var | [Camera.biasSampled](../Aim/Camera.swift#L733) |
| 734 | var | [Camera.adjustmentDeadline](../Aim/Camera.swift#L734) |
| 735 | var | [Camera.tuningFailed](../Aim/Camera.swift#L735) |
| 737 | func | [Camera.span(_:)](../Aim/Camera.swift#L737) |
| 743 | func | [Camera.attitude(_:)](../Aim/Camera.swift#L743) |
| 747 | func | [Camera.setPhotoSize(_:)](../Aim/Camera.swift#L747) |
| 756 | func | [Camera.prepare(_:zoom:)](../Aim/Camera.swift#L756) |
| 783 | func | [Camera.applyMeter(_:point:)](../Aim/Camera.swift#L783) |
| 795 | func | [Camera.meter(_:at:face:now:)](../Aim/Camera.swift#L795) |
| 846 | func | [Camera.beginShot(_:)](../Aim/Camera.swift#L846) |
| 906 | func | [Camera.reflectLens(_:zoom:)](../Aim/Camera.swift#L906) |
| 917 | var | [Camera.picked](../Aim/Camera.swift#L917) |
| 918 | var | [Camera.scout](../Aim/Camera.swift#L918) |
| 919 | var | [Camera.steering](../Aim/Camera.swift#L919) |
| 920 | var | [Camera.scoutContext](../Aim/Camera.swift#L920) |
| 921 | var | [Camera.multiGuide](../Aim/Camera.swift#L921) |
| 923 | var | [Camera.tracker](../Aim/Camera.swift#L923) |
| 924 | var | [Camera.tiltHint](../Aim/Camera.swift#L924) |
| 925 | var | [Camera.needsResumeReset](../Aim/Camera.swift#L925) |
| 926 | var | [Camera.shootingZoom](../Aim/Camera.swift#L926) |
| 927 | func | [Camera.clearSteering()](../Aim/Camera.swift#L927) |
| 947 | func | [Camera.steer(_:face:pose:adjusting:failed:light:turning:time:anchors:angles:portrait:)](../Aim/Camera.swift#L947) |
| 1009 | var | [Camera.revision](../Aim/Camera.swift#L1009) |
| 1010 | var | [Camera.options](../Aim/Camera.swift#L1010) |
| 1011 | let | [Camera.actionStrip](../Aim/Camera.swift#L1011) |
| 1011 | let | [Camera.cardScroll](../Aim/Camera.swift#L1011) |
| 1012 | let | [Camera.reset](../Aim/Camera.swift#L1012) |
| 1012 | let | [Camera.suggest](../Aim/Camera.swift#L1012) |
| 1013 | let | [Camera.tiles](../Aim/Camera.swift#L1013) |
| 1015 | let | [Camera.expand](../Aim/Camera.swift#L1015) |
| 1016 | let | [Camera.expandLabel](../Aim/Camera.swift#L1016) |
| 1017 | let | [Camera.aiSwitch](../Aim/Camera.swift#L1017) |
| 1018 | let | [Camera.aiLabel](../Aim/Camera.swift#L1018) |
| 1019 | let | [Camera.lensLabel](../Aim/Camera.swift#L1019) |
| 1020 | var | [Camera.viewingWide](../Aim/Camera.swift#L1020) |
| 1021 | var | [Camera.usingWide](../Aim/Camera.swift#L1021) |
| 1022 | var | [Camera.settleUntil](../Aim/Camera.swift#L1022) |
| 1024 | func | [Camera.configureExpansion()](../Aim/Camera.swift#L1024) |
| 1056 | func | [Camera.changeExpansion()](../Aim/Camera.swift#L1056) |
| 1062 | func | [Camera.controls(_:)](../Aim/Camera.swift#L1062) |
| 1074 | func | [Camera.switchInput(_:)](../Aim/Camera.swift#L1074) |
| 1102 | func | [Camera.setLens(_:thenRank:mode:)](../Aim/Camera.swift#L1102) |
| 1130 | func | [Camera.configureStrip()](../Aim/Camera.swift#L1130) |
| 1167 | func | [Camera.positionPreview()](../Aim/Camera.swift#L1167) |
| 1179 | func | [Camera.cancelSelection()](../Aim/Camera.swift#L1179) |
| 1194 | func | [Camera.originalView()](../Aim/Camera.swift#L1194) |
| 1224 | func | [Camera.pick(_:)](../Aim/Camera.swift#L1224) |
| 1246 | func | [Camera.pickConfirmed(_:)](../Aim/Camera.swift#L1246) |
| 1266 | func | [Camera.selectSubject(_:)](../Aim/Camera.swift#L1266) |
| 1289 | func | [Camera.recommend(_:)](../Aim/Camera.swift#L1289) |
| 1338 | func | [Camera.rank(_:pixels:subject:observation:forPlacement:)](../Aim/Camera.swift#L1338) |
| 1483 | func | [Camera.renderOptions(_:forPlacement:reviewed:)](../Aim/Camera.swift#L1483) |
| 1540 | func | [Camera.viewDidLoad()](../Aim/Camera.swift#L1540) |
| 1614 | func | [Camera.viewDidLayoutSubviews()](../Aim/Camera.swift#L1614) |
| 1639 | func | [Camera.layoutOptionStrip(width:midX:y:)](../Aim/Camera.swift#L1639) |
| 1654 | func | [Camera.show(_:)](../Aim/Camera.swift#L1654) |
| 1655 | func | [Camera.start()](../Aim/Camera.swift#L1655) |
| 1662 | func | [Camera.resetAfterResume()](../Aim/Camera.swift#L1662) |
| 1667 | func | [Camera.startAngles()](../Aim/Camera.swift#L1667) |
| 1682 | func | [Camera.stop()](../Aim/Camera.swift#L1682) |
| 1698 | func | [Camera.setup()](../Aim/Camera.swift#L1698) |
| 1732 | var | [Camera.lastPet](../Aim/Camera.swift#L1732) |
| 1733 | let | [Camera.analysis](../Aim/Camera.swift#L1733) |
| 1734 | var | [Camera.analyzing](../Aim/Camera.swift#L1734) |
| 1735 | var | [Camera.analysisEpoch](../Aim/Camera.swift#L1735) |
| 1736 | var | [Camera.livePlacement](../Aim/Camera.swift#L1736) |
| 1737 | var | [Camera.subjectLock](../Aim/Camera.swift#L1737) |
| 1738 | var | [Camera.motionPoint](../Aim/Camera.swift#L1738) |
| 1739 | var | [Camera.motionTime](../Aim/Camera.swift#L1739) |
| 1740 | var | [Camera.movingUntil](../Aim/Camera.swift#L1740) |
| 1741 | var | [Camera.motionSamples](../Aim/Camera.swift#L1741) |
| 1742 | var | [Camera.shortExposure](../Aim/Camera.swift#L1742) |
| 1744 | struct | [Camera.Observation](../Aim/Camera.swift#L1744) |
| 1745 | let | [Camera.Observation.faces](../Aim/Camera.swift#L1745) |
| 1746 | let | [Camera.Observation.bodies](../Aim/Camera.swift#L1746) |
| 1747 | let | [Camera.Observation.saliency](../Aim/Camera.swift#L1747) |
| 1748 | let | [Camera.Observation.light](../Aim/Camera.swift#L1748) |
| 1749 | let | [Camera.Observation.pose](../Aim/Camera.swift#L1749) |
| 1750 | let | [Camera.Observation.turning](../Aim/Camera.swift#L1750) |
| 1751 | let | [Camera.Observation.anchors](../Aim/Camera.swift#L1751) |
| 1752 | let | [Camera.Observation.angles](../Aim/Camera.swift#L1752) |
| 1753 | let | [Camera.Observation.portrait](../Aim/Camera.swift#L1753) |
| 1756 | func | [Camera.captureOutput(_:didOutput:from:)](../Aim/Camera.swift#L1756) |
| 1848 | func | [Camera.consume(_:pixels:now:)](../Aim/Camera.swift#L1848) |
| 1921 | func | [Camera.tap()](../Aim/Camera.swift#L1921) |
| 1941 | func | [Camera.shoot()](../Aim/Camera.swift#L1941) |
| 1952 | func | [Camera.photoOutput(_:didFinishCaptureFor:error:)](../Aim/Camera.swift#L1952) |
| 1955 | func | [Camera.finish(_:)](../Aim/Camera.swift#L1955) |
| 1967 | func | [Camera.photoOutput(_:didFinishProcessingPhoto:error:)](../Aim/Camera.swift#L1967) |

</details>

### [Aim/Composition.swift](../Aim/Composition.swift)

<details><summary>34 个声明</summary>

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
| 26 | let | [CompositionFrame.main](../Aim/Composition.swift#L26) |
| 26 | let | [CompositionFrame.scout](../Aim/Composition.swift#L26) |
| 26 | let | [CompositionFrame.wide](../Aim/Composition.swift#L26) |
| 27 | let | [CompositionFrame.bodies](../Aim/Composition.swift#L27) |
| 27 | let | [CompositionFrame.faces](../Aim/Composition.swift#L27) |
| 27 | let | [CompositionFrame.locked](../Aim/Composition.swift#L27) |
| 27 | let | [CompositionFrame.marks](../Aim/Composition.swift#L27) |
| 27 | let | [CompositionFrame.pets](../Aim/Composition.swift#L27) |
| 28 | var | [CompositionFrame.hints](../Aim/Composition.swift#L28) |
| 33 | func | [CompositionFrame.side(_:)](../Aim/Composition.swift#L33) |
| 34 | func | [CompositionFrame.context(angles:portrait:)](../Aim/Composition.swift#L34) |
| 56 | func | [CompositionFrame.overlap(_:_:)](../Aim/Composition.swift#L56) |
| 60 | func | [CompositionFrame.location(_:image:)](../Aim/Composition.swift#L60) |
| 83 | func | [CompositionFrame.cards(_:image:portrait:rejected:)](../Aim/Composition.swift#L83) |

</details>

### [Aim/Photography.swift](../Aim/Photography.swift)

<details><summary>187 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 6 | enum | [PhotoProtocol](../Aim/Photography.swift#L6) |
| 7 | let | [PhotoProtocol.prompt](../Aim/Photography.swift#L7) |
| 35 | func | [PhotoProtocol.schema()](../Aim/Photography.swift#L35) |
| 50 | struct | [PhotoPlan](../Aim/Photography.swift#L50) |
| 51 | struct | [PhotoPlan.Preview](../Aim/Photography.swift#L51) |
| 51 | let | [PhotoPlan.Preview.size](../Aim/Photography.swift#L51) |
| 51 | let | [PhotoPlan.Preview.type](../Aim/Photography.swift#L51) |
| 51 | let | [PhotoPlan.Preview.x](../Aim/Photography.swift#L51) |
| 51 | let | [PhotoPlan.Preview.y](../Aim/Photography.swift#L51) |
| 52 | struct | [PhotoPlan.Region](../Aim/Photography.swift#L52) |
| 53 | let | [PhotoPlan.Region.height](../Aim/Photography.swift#L53) |
| 53 | let | [PhotoPlan.Region.width](../Aim/Photography.swift#L53) |
| 53 | let | [PhotoPlan.Region.x](../Aim/Photography.swift#L53) |
| 53 | let | [PhotoPlan.Region.y](../Aim/Photography.swift#L53) |
| 54 | var | [PhotoPlan.Region.rect](../Aim/Photography.swift#L54) |
| 56 | struct | [PhotoPlan.Target](../Aim/Photography.swift#L56) |
| 56 | let | [PhotoPlan.Target.cx](../Aim/Photography.swift#L56) |
| 56 | let | [PhotoPlan.Target.cy](../Aim/Photography.swift#L56) |
| 56 | let | [PhotoPlan.Target.height](../Aim/Photography.swift#L56) |
| 57 | enum | [PhotoPlan.Kind](../Aim/Photography.swift#L57) |
| 57 | case | [PhotoPlan.Kind.animal](../Aim/Photography.swift#L57) |
| 57 | case | [PhotoPlan.Kind.face](../Aim/Photography.swift#L57) |
| 57 | case | [PhotoPlan.Kind.group](../Aim/Photography.swift#L57) |
| 57 | case | [PhotoPlan.Kind.horizon](../Aim/Photography.swift#L57) |
| 57 | case | [PhotoPlan.Kind.landmark](../Aim/Photography.swift#L57) |
| 57 | case | [PhotoPlan.Kind.object](../Aim/Photography.swift#L57) |
| 57 | case | [PhotoPlan.Kind.person](../Aim/Photography.swift#L57) |
| 57 | case | [PhotoPlan.Kind.region](../Aim/Photography.swift#L57) |
| 58 | struct | [PhotoPlan.Anchor](../Aim/Photography.swift#L58) |
| 59 | let | [PhotoPlan.Anchor.id](../Aim/Photography.swift#L59) |
| 59 | let | [PhotoPlan.Anchor.label](../Aim/Photography.swift#L59) |
| 60 | let | [PhotoPlan.Anchor.kind](../Aim/Photography.swift#L60) |
| 61 | let | [PhotoPlan.Anchor.sourceBox](../Aim/Photography.swift#L61) |
| 62 | let | [PhotoPlan.Anchor.target](../Aim/Photography.swift#L62) |
| 63 | let | [PhotoPlan.Anchor.required](../Aim/Photography.swift#L63) |
| 64 | var | [PhotoPlan.Anchor.subjectId](../Aim/Photography.swift#L64) |
| 65 | var | [PhotoPlan.Anchor.species](../Aim/Photography.swift#L65) |
| 67 | var | [PhotoPlan.Anchor.trackingRegion](../Aim/Photography.swift#L67) |
| 68 | enum | [PhotoPlan.Anchor.CodingKeys](../Aim/Photography.swift#L68) |
| 68 | case | [PhotoPlan.Anchor.CodingKeys.id](../Aim/Photography.swift#L68) |
| 68 | case | [PhotoPlan.Anchor.CodingKeys.kind](../Aim/Photography.swift#L68) |
| 68 | case | [PhotoPlan.Anchor.CodingKeys.label](../Aim/Photography.swift#L68) |
| 68 | case | [PhotoPlan.Anchor.CodingKeys.required](../Aim/Photography.swift#L68) |
| 68 | case | [PhotoPlan.Anchor.CodingKeys.sourceBox](../Aim/Photography.swift#L68) |
| 68 | case | [PhotoPlan.Anchor.CodingKeys.species](../Aim/Photography.swift#L68) |
| 68 | case | [PhotoPlan.Anchor.CodingKeys.subjectId](../Aim/Photography.swift#L68) |
| 68 | case | [PhotoPlan.Anchor.CodingKeys.target](../Aim/Photography.swift#L68) |
| 69 | var | [PhotoPlan.Anchor.human](../Aim/Photography.swift#L69) |
| 71 | struct | [PhotoPlan.Relation](../Aim/Photography.swift#L71) |
| 72 | enum | [PhotoPlan.Relation.Rule](../Aim/Photography.swift#L72) |
| 72 | case | [PhotoPlan.Relation.Rule.above](../Aim/Photography.swift#L72) |
| 72 | case | [PhotoPlan.Relation.Rule.leftOf](../Aim/Photography.swift#L72) |
| 72 | case | [PhotoPlan.Relation.Rule.noOverlap](../Aim/Photography.swift#L72) |
| 73 | let | [PhotoPlan.Relation.a](../Aim/Photography.swift#L73) |
| 73 | let | [PhotoPlan.Relation.b](../Aim/Photography.swift#L73) |
| 74 | let | [PhotoPlan.Relation.rule](../Aim/Photography.swift#L74) |
| 75 | let | [PhotoPlan.Relation.gap](../Aim/Photography.swift#L75) |
| 76 | func | [PhotoPlan.Relation.holds(_:_:)](../Aim/Photography.swift#L76) |
| 85 | struct | [PhotoPlan.Visual](../Aim/Photography.swift#L85) |
| 85 | let | [PhotoPlan.Visual.anchors](../Aim/Photography.swift#L85) |
| 85 | let | [PhotoPlan.Visual.relations](../Aim/Photography.swift#L85) |
| 86 | struct | [PhotoPlan.Angle](../Aim/Photography.swift#L86) |
| 86 | let | [PhotoPlan.Angle.targetDeg](../Aim/Photography.swift#L86) |
| 86 | let | [PhotoPlan.Angle.toleranceDeg](../Aim/Photography.swift#L86) |
| 87 | struct | [PhotoPlan.Geometry](../Aim/Photography.swift#L87) |
| 87 | let | [PhotoPlan.Geometry.pitch](../Aim/Photography.swift#L87) |
| 87 | let | [PhotoPlan.Geometry.preferredZoom](../Aim/Photography.swift#L87) |
| 87 | let | [PhotoPlan.Geometry.roll](../Aim/Photography.swift#L87) |
| 88 | struct | [PhotoPlan.Movement](../Aim/Photography.swift#L88) |
| 88 | let | [PhotoPlan.Movement.direction](../Aim/Photography.swift#L88) |
| 88 | let | [PhotoPlan.Movement.estimatedDistanceCm](../Aim/Photography.swift#L88) |
| 89 | let | [PhotoPlan.composition](../Aim/Photography.swift#L89) |
| 89 | let | [PhotoPlan.id](../Aim/Photography.swift#L89) |
| 89 | let | [PhotoPlan.reason](../Aim/Photography.swift#L89) |
| 89 | let | [PhotoPlan.title](../Aim/Photography.swift#L89) |
| 90 | let | [PhotoPlan.score](../Aim/Photography.swift#L90) |
| 91 | let | [PhotoPlan.preview](../Aim/Photography.swift#L91) |
| 92 | let | [PhotoPlan.visual](../Aim/Photography.swift#L92) |
| 93 | let | [PhotoPlan.geometry](../Aim/Photography.swift#L93) |
| 94 | let | [PhotoPlan.movement](../Aim/Photography.swift#L94) |
| 95 | var | [PhotoPlan.subjectIds](../Aim/Photography.swift#L95) |
| 96 | var | [PhotoPlan.framing](../Aim/Photography.swift#L96) |
| 97 | var | [PhotoPlan.needsBodies](../Aim/Photography.swift#L97) |
| 99 | func | [PhotoPlan.valid(face:body:)](../Aim/Photography.swift#L99) |
| 131 | func | [PhotoPlan.decode(_:face:body:)](../Aim/Photography.swift#L131) |
| 144 | struct | [CameraAngles](../Aim/Photography.swift#L144) |
| 145 | let | [CameraAngles.pitch](../Aim/Photography.swift#L145) |
| 146 | let | [CameraAngles.roll](../Aim/Photography.swift#L146) |
| 147 | init | [CameraAngles.init(x:y:z:)](../Aim/Photography.swift#L147) |
| 155 | extension | [ShotPlan](../Aim/Photography.swift#L155) |
| 156 | func | [ShotPlan.projected(_:pose:)](../Aim/Photography.swift#L156) |
| 183 | struct | [Patch](../Aim/Photography.swift#L183) |
| 184 | let | [Patch.values](../Aim/Photography.swift#L184) |
| 185 | let | [Patch.region](../Aim/Photography.swift#L185) |
| 186 | let | [Patch.silhouetteValues](../Aim/Photography.swift#L186) |
| 187 | func | [Patch.subrect(_:in:)](../Aim/Photography.swift#L187) |
| 190 | func | [Patch.samples(_:_:)](../Aim/Photography.swift#L190) |
| 215 | init | [Patch.init(_:_:region:)](../Aim/Photography.swift#L215) |
| 222 | func | [Patch.outline(for:)](../Aim/Photography.swift#L222) |
| 227 | func | [Patch.identityScore(_:box:)](../Aim/Photography.swift#L227) |
| 231 | func | [Patch.locate(_:near:previous:)](../Aim/Photography.swift#L231) |
| 285 | class | [AnchorTracker](../Aim/Photography.swift#L285) |
| 286 | let | [AnchorTracker.plan](../Aim/Photography.swift#L286) |
| 287 | let | [AnchorTracker.shot](../Aim/Photography.swift#L287) |
| 288 | var | [AnchorTracker.patches](../Aim/Photography.swift#L288) |
| 289 | var | [AnchorTracker.previous](../Aim/Photography.swift#L289) |
| 290 | var | [AnchorTracker.previousCore](../Aim/Photography.swift#L290) |
| 291 | let | [AnchorTracker.peers](../Aim/Photography.swift#L291) |
| 292 | var | [AnchorTracker.identities](../Aim/Photography.swift#L292) |
| 293 | init | [AnchorTracker.init(plan:shot:)](../Aim/Photography.swift#L293) |
| 303 | func | [AnchorTracker.update(light:pose:faces:bodies:pets:image:)](../Aim/Photography.swift#L303) |
| 390 | struct | [MultiGuide](../Aim/Photography.swift#L390) |
| 391 | let | [MultiGuide.plan](../Aim/Photography.swift#L391) |
| 392 | var | [MultiGuide.still](../Aim/Photography.swift#L392) |
| 393 | var | [MultiGuide.baseline](../Aim/Photography.swift#L393) |
| 394 | var | [MultiGuide.active](../Aim/Photography.swift#L394) |
| 395 | var | [MultiGuide.suggestedMove](../Aim/Photography.swift#L395) |
| 396 | var | [MultiGuide.moveStart](../Aim/Photography.swift#L396) |
| 397 | let | [MultiGuide.portrait](../Aim/Photography.swift#L397) |
| 398 | let | [MultiGuide.style](../Aim/Photography.swift#L398) |
| 399 | init | [MultiGuide.init(_:portrait:)](../Aim/Photography.swift#L399) |
| 404 | func | [MultiGuide.update(shot:boxes:light:pose:angles:turning:time:cameraReady:live:)](../Aim/Photography.swift#L404) |
| 567 | enum | [HumanDetection](../Aim/Photography.swift#L567) |
| 570 | func | [HumanDetection.focused(_:near:following:)](../Aim/Photography.swift#L570) |
| 592 | func | [HumanDetection.focused(_:near:side:)](../Aim/Photography.swift#L592) |
| 610 | func | [HumanDetection.boxes(_:handler:threshold:search:)](../Aim/Photography.swift#L610) |
| 636 | struct | [PetDetection](../Aim/Photography.swift#L636) |
| 637 | let | [PetDetection.species](../Aim/Photography.swift#L637) |
| 638 | let | [PetDetection.box](../Aim/Photography.swift#L638) |
| 641 | var | [PetDetection.detectorBox](../Aim/Photography.swift#L641) |
| 642 | func | [PetDetection.detect(_:mirrored:previous:)](../Aim/Photography.swift#L642) |
| 739 | func | [PetDetection.includingTail(_:)](../Aim/Photography.swift#L739) |
| 754 | struct | [LocalScene](../Aim/Photography.swift#L754) |
| 755 | struct | [LocalScene.Feature](../Aim/Photography.swift#L755) |
| 756 | let | [LocalScene.Feature.kind](../Aim/Photography.swift#L756) |
| 757 | let | [LocalScene.Feature.box](../Aim/Photography.swift#L757) |
| 758 | let | [LocalScene.Feature.label](../Aim/Photography.swift#L758) |
| 759 | var | [LocalScene.Feature.species](../Aim/Photography.swift#L759) |
| 760 | var | [LocalScene.Feature.trackingRegion](../Aim/Photography.swift#L760) |
| 762 | let | [LocalScene.primary](../Aim/Photography.swift#L762) |
| 763 | let | [LocalScene.background](../Aim/Photography.swift#L763) |
| 765 | func | [LocalScene.choose(_:tap:)](../Aim/Photography.swift#L765) |
| 784 | func | [LocalScene.select(reference:faces:bodies:pets:salient:tap:locked:)](../Aim/Photography.swift#L784) |
| 818 | func | [LocalScene.plan(_:score:)](../Aim/Photography.swift#L818) |
| 847 | extension | [LocalScene](../Aim/Photography.swift#L847) |
| 848 | let | [LocalScene.maxRecommendations](../Aim/Photography.swift#L848) |
| 848 | let | [LocalScene.visibleCardCount](../Aim/Photography.swift#L848) |
| 849 | struct | [LocalScene.Choice](../Aim/Photography.swift#L849) |
| 850 | let | [LocalScene.Choice.framing](../Aim/Photography.swift#L850) |
| 850 | let | [LocalScene.Choice.image](../Aim/Photography.swift#L850) |
| 850 | let | [LocalScene.Choice.plan](../Aim/Photography.swift#L850) |
| 850 | let | [LocalScene.Choice.score](../Aim/Photography.swift#L850) |
| 854 | func | [LocalScene.selectCards(_:scout:tapped:)](../Aim/Photography.swift#L854) |
| 886 | func | [LocalScene.ranked(snapshot:ci:grid:body:marks:portrait:scout:tapped:inspectCandidates:availableSide:)](../Aim/Photography.swift#L886) |
| 963 | struct | [SubjectSeed](../Aim/Photography.swift#L963) |
| 964 | typealias | [SubjectSeed.Feature](../Aim/Photography.swift#L964) |
| 965 | let | [SubjectSeed.feature](../Aim/Photography.swift#L965) |
| 966 | let | [SubjectSeed.scout](../Aim/Photography.swift#L966) |
| 967 | var | [SubjectSeed.userSelected](../Aim/Photography.swift#L967) |
| 969 | func | [SubjectSeed.prediction(in:)](../Aim/Photography.swift#L969) |
| 974 | func | [SubjectSeed.follow(in:candidates:)](../Aim/Photography.swift#L974) |
| 1002 | func | [SubjectSeed.detect(_:frame:faces:bodies:pets:tap:prior:)](../Aim/Photography.swift#L1002) |
| 1098 | func | [SubjectSeed.corroboratedObject(_:frame:tap:)](../Aim/Photography.swift#L1098) |
| 1176 | func | [SubjectSeed.personOutline(_:hit:tap:others:)](../Aim/Photography.swift#L1176) |
| 1195 | func | [SubjectSeed.areaOfOverlap(_:_:)](../Aim/Photography.swift#L1195) |
| 1199 | func | [SubjectSeed.detailAtTap(_:tap:frame:inside:)](../Aim/Photography.swift#L1199) |
| 1219 | func | [SubjectSeed.rectangles(_:in:tap:allowClipped:)](../Aim/Photography.swift#L1219) |
| 1251 | extension | [PhotoPlan](../Aim/Photography.swift#L1251) |
| 1252 | func | [PhotoPlan.locking(_:)](../Aim/Photography.swift#L1252) |
| 1273 | struct | [PortraitReading](../Aim/Photography.swift#L1273) |
| 1274 | enum | [PortraitReading.Style](../Aim/Photography.swift#L1274) |
| 1274 | case | [PortraitReading.Style.close](../Aim/Photography.swift#L1274) |
| 1274 | case | [PortraitReading.Style.full](../Aim/Photography.swift#L1274) |
| 1274 | case | [PortraitReading.Style.half](../Aim/Photography.swift#L1274) |
| 1274 | case | [PortraitReading.Style.travel](../Aim/Photography.swift#L1274) |
| 1275 | let | [PortraitReading.box](../Aim/Photography.swift#L1275) |
| 1276 | let | [PortraitReading.isFace](../Aim/Photography.swift#L1276) |
| 1277 | var | [PortraitReading.face](../Aim/Photography.swift#L1277) |
| 1278 | var | [PortraitReading.eyes](../Aim/Photography.swift#L1278) |
| 1279 | var | [PortraitReading.shoulders](../Aim/Photography.swift#L1279) |
| 1280 | var | [PortraitReading.feetY](../Aim/Photography.swift#L1280) |
| 1282 | var | [PortraitReading.upper](../Aim/Photography.swift#L1282) |
| 1287 | func | [PortraitReading.style(_:)](../Aim/Photography.swift#L1287) |
| 1291 | func | [PortraitReading.axis(_:)](../Aim/Photography.swift#L1291) |
| 1295 | func | [PortraitReading.accepts(_:)](../Aim/Photography.swift#L1295) |
| 1308 | func | [PortraitReading.windows(side:)](../Aim/Photography.swift#L1308) |
| 1323 | func | [PortraitReading.measure(_:box:isFace:)](../Aim/Photography.swift#L1323) |

</details>

### [Aim/Guide.swift](../Aim/Guide.swift)

<details><summary>188 个声明</summary>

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
| 45 | func | [Framing.matchesFieldOfView(_:)](../Aim/Guide.swift#L45) |
| 49 | func | [Framing.candidates(subject:face:grid:person:secondary:mainSide:portrait:)](../Aim/Guide.swift#L49) |
| 130 | func | [Framing.similar(to:)](../Aim/Guide.swift#L130) |
| 135 | func | [Framing.photoRect(_:)](../Aim/Guide.swift#L135) |
| 142 | struct | [GuideSegment](../Aim/Guide.swift#L142) |
| 143 | let | [GuideSegment.end](../Aim/Guide.swift#L143) |
| 143 | let | [GuideSegment.start](../Aim/Guide.swift#L143) |
| 144 | init | [GuideSegment.init(_:_:)](../Aim/Guide.swift#L144) |
| 146 | func | [GuideSegment.lines(for:grid:)](../Aim/Guide.swift#L146) |
| 170 | struct | [SceneGrid](../Aim/Guide.swift#L170) |
| 171 | let | [SceneGrid.h](../Aim/Guide.swift#L171) |
| 171 | let | [SceneGrid.w](../Aim/Guide.swift#L171) |
| 172 | let | [SceneGrid.pixels](../Aim/Guide.swift#L172) |
| 173 | func | [SceneGrid.value(_:_:)](../Aim/Guide.swift#L173) |
| 176 | func | [SceneGrid.hasSpace(in:subject:)](../Aim/Guide.swift#L176) |
| 199 | func | [SceneGrid.leadingSegment(in:target:)](../Aim/Guide.swift#L199) |
| 280 | extension | [SceneGrid](../Aim/Guide.swift#L280) |
| 281 | init | [SceneGrid.init(snapshot:)](../Aim/Guide.swift#L281) |
| 292 | struct | [Stillness](../Aim/Guide.swift#L292) |
| 293 | var | [Stillness.anchor](../Aim/Guide.swift#L293) |
| 294 | var | [Stillness.last](../Aim/Guide.swift#L294) |
| 294 | var | [Stillness.since](../Aim/Guide.swift#L294) |
| 295 | func | [Stillness.ready(_:time:rotating:delay:)](../Aim/Guide.swift#L295) |
| 309 | struct | [Scout](../Aim/Guide.swift#L309) |
| 310 | let | [Scout.ultra](../Aim/Guide.swift#L310) |
| 311 | let | [Scout.span](../Aim/Guide.swift#L311) |
| 312 | let | [Scout.mainSpan](../Aim/Guide.swift#L312) |
| 313 | let | [Scout.aspect](../Aim/Guide.swift#L313) |
| 314 | let | [Scout.pose](../Aim/Guide.swift#L314) |
| 315 | var | [Scout.luma](../Aim/Guide.swift#L315) |
| 317 | func | [Scout.span(degrees:ultra:)](../Aim/Guide.swift#L317) |
| 321 | var | [Scout.mainSide](../Aim/Guide.swift#L321) |
| 322 | func | [Scout.needsUltra(_:)](../Aim/Guide.swift#L322) |
| 325 | struct | [Scout.LensRange](../Aim/Guide.swift#L325) |
| 326 | let | [Scout.LensRange.limit](../Aim/Guide.swift#L326) |
| 326 | let | [Scout.LensRange.threshold](../Aim/Guide.swift#L326) |
| 327 | let | [Scout.LensRange.native](../Aim/Guide.swift#L327) |
| 329 | func | [Scout.achievableSide(_:main:wide:)](../Aim/Guide.swift#L329) |
| 339 | func | [Scout.zoom(requested:ultra:limit:threshold:native:)](../Aim/Guide.swift#L339) |
| 347 | struct | [ShotPlan](../Aim/Guide.swift#L347) |
| 348 | let | [ShotPlan.goal](../Aim/Guide.swift#L348) |
| 349 | let | [ShotPlan.face](../Aim/Guide.swift#L349) |
| 350 | let | [ShotPlan.ray](../Aim/Guide.swift#L350) |
| 351 | let | [ShotPlan.longAxis](../Aim/Guide.swift#L351) |
| 352 | let | [ShotPlan.aspect](../Aim/Guide.swift#L352) |
| 353 | let | [ShotPlan.wider](../Aim/Guide.swift#L353) |
| 354 | let | [ShotPlan.reference](../Aim/Guide.swift#L354) |
| 355 | let | [ShotPlan.aim](../Aim/Guide.swift#L355) |
| 356 | let | [ShotPlan.expectedWidth](../Aim/Guide.swift#L356) |
| 357 | let | [ShotPlan.expectedHeight](../Aim/Guide.swift#L357) |
| 359 | init | [ShotPlan.init(scout:frame:subject:face:liveSpan:)](../Aim/Guide.swift#L359) |
| 383 | enum | [ShotPlan.Evidence](../Aim/Guide.swift#L383) |
| 383 | case | [ShotPlan.Evidence.different](../Aim/Guide.swift#L383) |
| 383 | case | [ShotPlan.Evidence.similar](../Aim/Guide.swift#L383) |
| 383 | case | [ShotPlan.Evidence.uncertain](../Aim/Guide.swift#L383) |
| 388 | func | [ShotPlan.verifyScene(_:pose:excluding:registration:)](../Aim/Guide.swift#L388) |
| 393 | func | [ShotPlan.sceneCorrelation(_:pose:excluding:registration:)](../Aim/Guide.swift#L393) |
| 433 | struct | [LightReading](../Aim/Guide.swift#L433) |
| 434 | let | [LightReading.highlights](../Aim/Guide.swift#L434) |
| 435 | let | [LightReading.average](../Aim/Guide.swift#L435) |
| 436 | let | [LightReading.faceMean](../Aim/Guide.swift#L436) |
| 437 | init | [LightReading.init(_:face:)](../Aim/Guide.swift#L437) |
| 453 | func | [LightReading.bias(portrait:)](../Aim/Guide.swift#L453) |
| 465 | extension | [Framing](../Aim/Guide.swift#L465) |
| 467 | func | [Framing.pans(_:face:existing:)](../Aim/Guide.swift#L467) |
| 487 | struct | [CompositionPatch](../Aim/Guide.swift#L487) |
| 488 | let | [CompositionPatch.samples](../Aim/Guide.swift#L488) |
| 489 | init | [CompositionPatch.init(_:_:)](../Aim/Guide.swift#L489) |
| 500 | func | [CompositionPatch.p(_:_:)](../Aim/Guide.swift#L500) |
| 501 | func | [CompositionPatch.edge(_:_:)](../Aim/Guide.swift#L501) |
| 504 | func | [CompositionPatch.line(_:_:_:_:)](../Aim/Guide.swift#L504) |
| 519 | func | [CompositionPatch.mirror(verticalAxis:)](../Aim/Guide.swift#L519) |
| 532 | func | [CompositionPatch.windingEdge()](../Aim/Guide.swift#L532) |
| 551 | func | [CompositionPatch.structures()](../Aim/Guide.swift#L551) |
| 591 | func | [CompositionPatch.minimal(_:)](../Aim/Guide.swift#L591) |
| 605 | struct | [Placement](../Aim/Guide.swift#L605) |
| 606 | let | [Placement.title](../Aim/Guide.swift#L606) |
| 607 | let | [Placement.box](../Aim/Guide.swift#L607) |
| 608 | func | [Placement.propose(_:landmarks:)](../Aim/Guide.swift#L608) |
| 648 | func | [Placement.feedback(_:)](../Aim/Guide.swift#L648) |
| 660 | struct | [SceneReply](../Aim/Guide.swift#L660) |
| 661 | struct | [SceneReply.Crop](../Aim/Guide.swift#L661) |
| 661 | let | [SceneReply.Crop.size](../Aim/Guide.swift#L661) |
| 661 | let | [SceneReply.Crop.title](../Aim/Guide.swift#L661) |
| 661 | let | [SceneReply.Crop.x](../Aim/Guide.swift#L661) |
| 661 | let | [SceneReply.Crop.y](../Aim/Guide.swift#L661) |
| 662 | let | [SceneReply.crops](../Aim/Guide.swift#L662) |
| 663 | let | [SceneReply.model](../Aim/Guide.swift#L663) |
| 664 | func | [SceneReply.valid(face:body:)](../Aim/Guide.swift#L664) |
| 681 | struct | [AimFailure](../Aim/Guide.swift#L681) |
| 682 | let | [AimFailure.upstream](../Aim/Guide.swift#L682) |
| 683 | let | [AimFailure.error](../Aim/Guide.swift#L683) |
| 684 | func | [AimFailure.describe(status:data:)](../Aim/Guide.swift#L684) |
| 721 | enum | [PhoneAI](../Aim/Guide.swift#L721) |
| 722 | let | [PhoneAI.model](../Aim/Guide.swift#L722) |
| 723 | func | [PhoneAI.validModel(_:)](../Aim/Guide.swift#L723) |
| 726 | func | [PhoneAI.request(key:mode:images:mainSide:context:model:)](../Aim/Guide.swift#L726) |
| 756 | func | [PhoneAI.decode(_:status:probe:model:)](../Aim/Guide.swift#L756) |
| 789 | struct | [SubjectLock](../Aim/Guide.swift#L789) |
| 790 | var | [SubjectLock.previous](../Aim/Guide.swift#L790) |
| 791 | var | [SubjectLock.candidate](../Aim/Guide.swift#L791) |
| 792 | var | [SubjectLock.confirmations](../Aim/Guide.swift#L792) |
| 793 | var | [SubjectLock.misses](../Aim/Guide.swift#L793) |
| 795 | func | [SubjectLock.valid(_:)](../Aim/Guide.swift#L795) |
| 800 | func | [SubjectLock.cost(_:_:)](../Aim/Guide.swift#L800) |
| 806 | func | [SubjectLock.near(_:_:)](../Aim/Guide.swift#L806) |
| 812 | func | [SubjectLock.select(_:target:)](../Aim/Guide.swift#L812) |
| 844 | func | [SubjectLock.head(of:)](../Aim/Guide.swift#L844) |
| 850 | func | [SubjectLock.face(for:in:)](../Aim/Guide.swift#L850) |
| 864 | struct | [ExposurePolicy](../Aim/Guide.swift#L864) |
| 865 | enum | [ExposurePolicy.Mode](../Aim/Guide.swift#L865) |
| 865 | case | [ExposurePolicy.Mode.action](../Aim/Guide.swift#L865) |
| 865 | case | [ExposurePolicy.Mode.backlit](../Aim/Guide.swift#L865) |
| 865 | case | [ExposurePolicy.Mode.dim](../Aim/Guide.swift#L865) |
| 865 | case | [ExposurePolicy.Mode.standard](../Aim/Guide.swift#L865) |
| 866 | let | [ExposurePolicy.mode](../Aim/Guide.swift#L866) |
| 867 | init | [ExposurePolicy.init(reading:moving:iso:seconds:)](../Aim/Guide.swift#L867) |
| 873 | var | [ExposurePolicy.limit](../Aim/Guide.swift#L873) |
| 874 | func | [ExposurePolicy.bias(_:portrait:)](../Aim/Guide.swift#L874) |
| 882 | struct | [MeterTarget](../Aim/Guide.swift#L882) |
| 883 | let | [MeterTarget.point](../Aim/Guide.swift#L883) |
| 884 | let | [MeterTarget.height](../Aim/Guide.swift#L884) |
| 885 | let | [MeterTarget.portrait](../Aim/Guide.swift#L885) |
| 886 | init | [MeterTarget.init(_:portrait:)](../Aim/Guide.swift#L886) |
| 891 | func | [MeterTarget.differs(from:)](../Aim/Guide.swift#L891) |
| 898 | extension | [Placement](../Aim/Guide.swift#L898) |
| 901 | func | [Placement.views(_:landmarks:scout:)](../Aim/Guide.swift#L901) |
| 930 | enum | [LumaGrid](../Aim/Guide.swift#L930) |
| 933 | func | [LumaGrid.flipRows(_:)](../Aim/Guide.swift#L933) |
| 938 | func | [LumaGrid.read(_:width:height:stride:videoRange:)](../Aim/Guide.swift#L938) |
| 964 | struct | [GuideFrames](../Aim/Guide.swift#L964) |
| 965 | let | [GuideFrames.current](../Aim/Guide.swift#L965) |
| 966 | let | [GuideFrames.target](../Aim/Guide.swift#L966) |
| 967 | let | [GuideFrames.sightLine](../Aim/Guide.swift#L967) |
| 969 | func | [GuideFrames.centered(_:_:)](../Aim/Guide.swift#L969) |
| 974 | extension | [ShotPlan](../Aim/Guide.swift#L974) |
| 975 | func | [ShotPlan.offset(_:)](../Aim/Guide.swift#L975) |
| 982 | func | [ShotPlan.frames(pose:box:isFace:placement:)](../Aim/Guide.swift#L982) |
| 1001 | struct | [GuideStability](../Aim/Guide.swift#L1001) |
| 1002 | var | [GuideStability.still](../Aim/Guide.swift#L1002) |
| 1003 | var | [GuideStability.anchor](../Aim/Guide.swift#L1003) |
| 1004 | func | [GuideStability.ready(_:box:turning:time:)](../Aim/Guide.swift#L1004) |
| 1016 | struct | [GuideBox](../Aim/Guide.swift#L1016) |
| 1017 | let | [GuideBox.height](../Aim/Guide.swift#L1017) |
| 1017 | let | [GuideBox.width](../Aim/Guide.swift#L1017) |
| 1017 | let | [GuideBox.x](../Aim/Guide.swift#L1017) |
| 1017 | let | [GuideBox.y](../Aim/Guide.swift#L1017) |
| 1018 | init | [GuideBox.init(_:)](../Aim/Guide.swift#L1018) |
| 1019 | var | [GuideBox.rect](../Aim/Guide.swift#L1019) |
| 1022 | struct | [VisualMatch](../Aim/Guide.swift#L1022) |
| 1023 | let | [VisualMatch.anchorId](../Aim/Guide.swift#L1023) |
| 1024 | let | [VisualMatch.currentBox](../Aim/Guide.swift#L1024) |
| 1025 | let | [VisualMatch.targetBox](../Aim/Guide.swift#L1025) |
| 1026 | let | [VisualMatch.matchScore](../Aim/Guide.swift#L1026) |
| 1027 | let | [VisualMatch.aligned](../Aim/Guide.swift#L1027) |
| 1029 | init | [VisualMatch.init(_:id:fullBody:ignoreSize:verified:)](../Aim/Guide.swift#L1029) |
| 1051 | struct | [Suggestion](../Aim/Guide.swift#L1051) |
| 1052 | let | [Suggestion.action](../Aim/Guide.swift#L1052) |
| 1053 | let | [Suggestion.direction](../Aim/Guide.swift#L1053) |
| 1054 | let | [Suggestion.required](../Aim/Guide.swift#L1054) |
| 1055 | var | [Suggestion.text](../Aim/Guide.swift#L1055) |
| 1069 | struct | [Guidance](../Aim/Guide.swift#L1069) |
| 1070 | enum | [Guidance.State](../Aim/Guide.swift#L1070) |
| 1070 | case | [Guidance.State.aligning](../Aim/Guide.swift#L1070) |
| 1070 | case | [Guidance.State.evaluating](../Aim/Guide.swift#L1070) |
| 1070 | case | [Guidance.State.lost](../Aim/Guide.swift#L1070) |
| 1070 | case | [Guidance.State.moving](../Aim/Guide.swift#L1070) |
| 1070 | case | [Guidance.State.ready](../Aim/Guide.swift#L1070) |
| 1070 | case | [Guidance.State.replan](../Aim/Guide.swift#L1070) |
| 1071 | let | [Guidance.state](../Aim/Guide.swift#L1071) |
| 1072 | let | [Guidance.matches](../Aim/Guide.swift#L1072) |
| 1073 | var | [Guidance.suggestion](../Aim/Guide.swift#L1073) |
| 1074 | var | [Guidance.detail](../Aim/Guide.swift#L1074) |
| 1075 | var | [Guidance.ready](../Aim/Guide.swift#L1075) |
| 1078 | extension | [ShotPlan](../Aim/Guide.swift#L1078) |
| 1079 | func | [ShotPlan.evaluate(pair:placement:pose:live:stable:level:cameraReady:roll:)](../Aim/Guide.swift#L1079) |

</details>

### [Aim/Replay.swift](../Aim/Replay.swift)

<details><summary>27 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 7 | extension | [VisualMatch](../Aim/Replay.swift#L7) |
| 8 | var | [VisualMatch.replayTurn](../Aim/Replay.swift#L8) |
| 16 | struct | [ReplayCamera](../Aim/Replay.swift#L16) |
| 17 | let | [ReplayCamera.origin](../Aim/Replay.swift#L17) |
| 18 | var | [ReplayCamera.pose](../Aim/Replay.swift#L18) |
| 19 | var | [ReplayCamera.span](../Aim/Replay.swift#L19) |
| 20 | var | [ReplayCamera.changed](../Aim/Replay.swift#L20) |
| 21 | var | [ReplayCamera.simulatePair](../Aim/Replay.swift#L21) |
| 22 | var | [ReplayCamera.movedSubject](../Aim/Replay.swift#L22) |
| 23 | var | [ReplayCamera.body](../Aim/Replay.swift#L23) |
| 24 | let | [ReplayCamera.pairJSON](../Aim/Replay.swift#L24) |
| 37 | func | [ReplayCamera.pairedPlan()](../Aim/Replay.swift#L37) |
| 44 | func | [ReplayCamera.proposals()](../Aim/Replay.swift#L44) |
| 52 | var | [ReplayCamera.pixels](../Aim/Replay.swift#L52) |
| 79 | var | [ReplayCamera.scout](../Aim/Replay.swift#L79) |
| 80 | func | [ReplayCamera.select(_:from:)](../Aim/Replay.swift#L80) |
| 84 | func | [ReplayCamera.follow(_:)](../Aim/Replay.swift#L84) |
| 99 | extension | [Camera](../Aim/Replay.swift#L99) |
| 100 | func | [Camera.replayImage(_:)](../Aim/Replay.swift#L100) |
| 107 | func | [Camera.setupReplay()](../Aim/Replay.swift#L107) |
| 119 | func | [Camera.replaySubject(_:)](../Aim/Replay.swift#L119) |
| 126 | func | [Camera.resetReplay()](../Aim/Replay.swift#L126) |
| 141 | func | [Camera.replayRecommend(_:)](../Aim/Replay.swift#L141) |
| 185 | func | [Camera.replayPick(_:)](../Aim/Replay.swift#L185) |
| 193 | func | [Camera.replayStep()](../Aim/Replay.swift#L193) |
| 199 | func | [Camera.replayTick()](../Aim/Replay.swift#L199) |
| 212 | func | [Camera.replayCapture()](../Aim/Replay.swift#L212) |

</details>

### [AimUITests/ReplayTests.swift](../AimUITests/ReplayTests.swift)

<details><summary>10 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 2 | class | [ReplayTests](../AimUITests/ReplayTests.swift#L2) |
| 3 | func | [ReplayTests.start(changed:pair:)](../AimUITests/ReplayTests.swift#L3) |
| 12 | func | [ReplayTests.record(_:)](../AimUITests/ReplayTests.swift#L12) |
| 18 | func | [ReplayTests.testAICompositionSwitch()](../AimUITests/ReplayTests.swift#L18) |
| 48 | func | [ReplayTests.testManualCapture()](../AimUITests/ReplayTests.swift#L48) |
| 69 | func | [ReplayTests.testLocalCardsScrollWithoutMovingActions()](../AimUITests/ReplayTests.swift#L69) |
| 93 | func | [ReplayTests.testDiscoveryAndManualIntent()](../AimUITests/ReplayTests.swift#L93) |
| 120 | func | [ReplayTests.testMultiAnchor()](../AimUITests/ReplayTests.swift#L120) |
| 130 | func | [ReplayTests.testCancelKeySetupKeepsLocalAvailable()](../AimUITests/ReplayTests.swift#L130) |
| 144 | func | [ReplayTests.testChangedBackground()](../AimUITests/ReplayTests.swift#L144) |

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
| 3 | let | [options](../Tests/Replay/main.swift#L3) |
| 5 | var | [stable](../Tests/Replay/main.swift#L5) |
| 6 | let | [base](../Tests/Replay/main.swift#L6) |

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

<details><summary>8 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 13 | def | [crop](../Tests/StyleStudy/report.py#L13) |
| 18 | def | [img](../Tests/StyleStudy/report.py#L18) |
| 25 | def | [rank](../Tests/StyleStudy/report.py#L25) |
| 28 | def | [tally](../Tests/StyleStudy/report.py#L28) |
| 33 | def | [outcome](../Tests/StyleStudy/report.py#L33) |
| 40 | def | [counts](../Tests/StyleStudy/report.py#L40) |
| 43 | def | [annotated](../Tests/StyleStudy/report.py#L43) |
| 97 | def | [pack](../Tests/StyleStudy/report.py#L97) |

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
| 8 | func | [xy(_:)](../Tests/Subject/Tap/ShotEvaluation.swift#L8) |
| 9 | func | [area(_:)](../Tests/Subject/Tap/ShotEvaluation.swift#L9) |
| 10 | func | [iou(_:_:)](../Tests/Subject/Tap/ShotEvaluation.swift#L10) |
| 14 | func | [crop(_:_:)](../Tests/Subject/Tap/ShotEvaluation.swift#L14) |
| 17 | func | [jpeg(_:_:)](../Tests/Subject/Tap/ShotEvaluation.swift#L17) |
| 22 | func | [trial(_:_:_:allModes:ai:)](../Tests/Subject/Tap/ShotEvaluation.swift#L22) |
| 173 | func | [runShots()](../Tests/Subject/Tap/ShotEvaluation.swift#L173) |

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

<details><summary>23 个声明</summary>

| 行 | 类型 | 声明 |
| ---: | --- | --- |
| 8 | struct | [TapCase](../Tests/Subject/Tap/main.swift#L8) |
| 9 | let | [TapCase.file](../Tests/Subject/Tap/main.swift#L9) |
| 9 | let | [TapCase.kind](../Tests/Subject/Tap/main.swift#L9) |
| 9 | let | [TapCase.name](../Tests/Subject/Tap/main.swift#L9) |
| 10 | let | [TapCase.point](../Tests/Subject/Tap/main.swift#L10) |
| 11 | let | [TapCase.expected](../Tests/Subject/Tap/main.swift#L11) |
| 12 | let | [TapCase.minimum](../Tests/Subject/Tap/main.swift#L12) |
| 14 | init | [TapCase.init(_:_:_:_:_:_:_:_:_:_:)](../Tests/Subject/Tap/main.swift#L14) |
| 24 | let | [cases](../Tests/Subject/Tap/main.swift#L24) |
| 35 | let | [validationCases](../Tests/Subject/Tap/main.swift#L35) |
| 39 | let | [deskCases](../Tests/Subject/Tap/main.swift#L39) |
| 44 | let | [ci](../Tests/Subject/Tap/main.swift#L44) |
| 45 | func | [load(_:)](../Tests/Subject/Tap/main.swift#L45) |
| 53 | struct | [TapFrame](../Tests/Subject/Tap/main.swift#L53) |
| 54 | let | [TapFrame.handler](../Tests/Subject/Tap/main.swift#L54) |
| 54 | let | [TapFrame.image](../Tests/Subject/Tap/main.swift#L54) |
| 54 | let | [TapFrame.scout](../Tests/Subject/Tap/main.swift#L54) |
| 55 | let | [TapFrame.bodies](../Tests/Subject/Tap/main.swift#L55) |
| 55 | let | [TapFrame.faces](../Tests/Subject/Tap/main.swift#L55) |
| 55 | let | [TapFrame.pets](../Tests/Subject/Tap/main.swift#L55) |
| 56 | init | [TapFrame.init(_:bodyThreshold:)](../Tests/Subject/Tap/main.swift#L56) |
| 72 | func | [TapFrame.pick(_:prior:)](../Tests/Subject/Tap/main.swift#L72) |
| 97 | var | [passed](../Tests/Subject/Tap/main.swift#L97) |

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
| 11 | var | [a](../Tests/main.swift#L11) |
| 21 | let | [flat](../Tests/main.swift#L21) |
| 22 | let | [middle](../Tests/main.swift#L22) |
| 23 | let | [center](../Tests/main.swift#L23) |
| 28 | let | [left](../Tests/main.swift#L28) |
| 29 | let | [options](../Tests/main.swift#L29) |
| 32 | var | [image](../Tests/main.swift#L32) |
| 34 | let | [line](../Tests/main.swift#L34) |
| 37 | var | [st](../Tests/main.swift#L37) |
| 44 | let | [pans](../Tests/main.swift#L44) |
| 46 | let | [identity](../Tests/main.swift#L46) |
| 47 | let | [wideScout](../Tests/main.swift#L47) |
| 48 | let | [normalScout](../Tests/main.swift#L48) |
| 49 | let | [mainWindow](../Tests/main.swift#L49) |
| 81 | extension | [ShotPlan](../Tests/main.swift#L81) |
| 82 | func | [ShotPlan.sample(pose:box:isFace:live:)](../Tests/main.swift#L82) |
| 87 | let | [shot](../Tests/main.swift#L87) |
| 90 | let | [turned](../Tests/main.swift#L90) |
| 92 | let | [backToWide](../Tests/main.swift#L92) |
| 100 | let | [portrait](../Tests/main.swift#L100) |
| 103 | let | [fixed](../Tests/main.swift#L103) |
| 106 | let | [scenePlan](../Tests/main.swift#L106) |
| 112 | func | [scene(_:)](../Tests/main.swift#L112) |
| 117 | var | [failed](../Tests/main.swift#L117) |
| 118 | func | [check(_:_:_:person:secondary:)](../Tests/main.swift#L118) |
| 138 | let | [body](../Tests/main.swift#L138) |
| 139 | let | [head](../Tests/main.swift#L139) |
| 144 | let | [diagonal](../Tests/main.swift#L144) |
| 146 | let | [mountain](../Tests/main.swift#L146) |
| 147 | let | [leftScene](../Tests/main.swift#L147) |
| 148 | let | [rightScene](../Tests/main.swift#L148) |
| 168 | let | [replyJSON](../Tests/main.swift#L168) |
| 169 | let | [response](../Tests/main.swift#L169) |
| 171 | let | [protected](../Tests/main.swift#L171) |
| 173 | let | [imageCrop](../Tests/main.swift#L173) |
| 182 | let | [testProbe](../Tests/main.swift#L182) |
| 184 | let | [modelData](../Tests/main.swift#L184) |
| 186 | let | [customID](../Tests/main.swift#L186) |
| 187 | let | [customProbe](../Tests/main.swift#L187) |
| 189 | let | [customData](../Tests/main.swift#L189) |
| 250 | let | [primaryFace](../Tests/main.swift#L250) |
| 251 | var | [backlit](../Tests/main.swift#L251) |
| 253 | let | [reading](../Tests/main.swift#L253) |
| 256 | let | [reversePose](../Tests/main.swift#L256) |
| 259 | let | [requestWithLens](../Tests/main.swift#L259) |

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
