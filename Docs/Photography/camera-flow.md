# Aim 相机代码流程

[矢量图](camera-flow.svg) · [高清图片](camera-flow.png) · [项目交接](../../HANDOFF.md)

![Aim 从预览到保存的主流程](camera-flow.svg)

沿绿色箭头读普通拍摄路径。蓝色路径在用户本次选择 AI 时并行启动。橙色路径表示等待、异常或重新取景。手动快门是独立入口，用户可以跳过推荐，也可以在对齐前拍摄。

## 1. 主体如何选定

```mermaid
flowchart TD
    A["Camera.captureOutput 取得预览帧和姿态"] --> B{"正在执行已选方案？"}
    B -->|是| T["AnchorTracker.update 追踪方案锚点"]
    B -->|否且允许扫描| C["检测人脸、人体、宠物"]
    C --> D{"SubjectSeed 已存在？"}
    D -->|是| E["prediction 投影旧框，follow 核对位置和身份"]
    D -->|否| F["LocalScene.choose 自动选择或匹配点击位置"]
    F -->|无合适人或宠物| G["SubjectSeed.detect 分割物体或搜索局部"]
    E --> H{"识别成功？"}
    F -->|找到| H
    G --> H
    H -->|是| I["showSubject 显示白框"]
    H -->|手动目标丢失| J["暂停推荐，等待找回或重新点选"]
    H -->|没有手动锁定| K["允许直接推荐构图"]
    I --> L["用户点击推荐构图"]
    K --> L
    I -->|点击其他位置| M["selectSubject 清除旧方案并重新扫描"]
    J -->|重新点选| M
    M --> C
    L --> N["recommend 根据扩展视野选镜，等待稳定"]
    N -->|超过 12 秒| O["提示稳住后重试"]
    N -->|稳定| P["rank 在同一帧复核主体"]
    P -->|点选目标未找回| J
    P -->|有效| Q["本地生成方案，可选并行 AI"]
```

- [Camera.swift](../../Aim/Camera.swift) 中的 `selectSubject`、`startPreview` 和 `showSubject` 维护手动选择。自动白框是发现线索，`userSelected` 才表示用户指定了主体。
- [Photography.swift](../../Aim/Photography.swift) 中的 `HumanDetection`、`PetDetection`、`SubjectSeed` 和 `LocalScene.choose` 负责识别与匹配。画面坐标原点在左上，Vision 的矩形需要转换。
- 拍摄站位由 `planShot` 进入，稳定后走 `standingOptions`，与普通主体推荐分开。

## 2. 两种推荐如何汇合

| 阶段 | 本地路径 | 用户选择 OpenAI 时的附加路径 |
|---|---|---|
| 输入 | 稳定帧、同一次运动采样的姿态和重力、主体框、亮度网格、人像特征和镜头范围 | `CompositionFrame.context` 描述本帧，`sendScene` 将完整画面等比缩小后编码一次，三路共用图像、模型和上下文 |
| 生成 | `LocalScene.ranked` 为每个候选创建 [LocalView](../../Aim/LocalView.swift)：转向取景中心、沿重力调平，把四角限制在原图内。投影后检查主体留边和倍率，对渲染出的预览计算 Vision 美学分、排序和去重 | 一路自由选最佳，另两路尝试紧构图与环境构图；各路最多一案。`CompositionFrame.cards` 在原帧上复核主体、留边、镜头可达性和跟踪 |
| 输出 | `localList` 可先展示。等待 AI 时可以直接选本地卡片 | `CompositionBatch.receive` 按通过顺序去重追加，`publishDirect` 保持已展示卡片的序号。某路失败不影响其他路；全部失败沿用本地 |
| 选卡 | `pickConfirmed` 递增 `revision`，防止迟到的旧结果覆盖选择 | 含 `subjectIds` 的卡片在 `pick` 一开始取消剩余请求，再复核当前画面。重算、退出同样使旧请求失效 |

开关负责配置密钥；推荐菜单单独决定每次的主体来源。「AI 构图」锁定手选或本地自动选出的 `selected` 主体；「AI 主体 + AI 构图」忽略先前白框，发送 `selection=auto`。本地构图不发送照片。相关协议见 [v3 响应结构](v3/response.schema.json)。

## 3. 白框、黄框与就绪状态

```mermaid
flowchart TD
    A["pickConfirmed → beginShot"] --> B{"实际镜头能覆盖所选取景？"}
    B -->|否| C["撤下参考图，提示重选构图"]
    B -->|是| D["ShotPlan 保存参考帧、目标取景和实际视场"]
    D --> E["新帧与传感器数据"]
    E --> F["AnchorTracker.update 更新白框，consume 调整测光"]
    F --> G["steer 调用 MultiGuide.update，生成黄框及对齐误差"]
    G --> H{"当前状态"}
    H -->|moving| I["等待画面稳定"]
    H -->|lost| J["不显示丢失目标的旧白框，等待找回"]
    H -->|aligning| K["按角度、位置、大小、关系或背景给提示"]
    H -->|evaluating| L["等待场景确认、对焦或曝光"]
    H -->|replan| M["画面已变，提示重新取景"]
    H -->|ready| N["轻触反馈，用户决定何时拍摄"]
    I --> E
    J --> E
    K --> E
    L --> E
    N -->|继续取景| E
    N -->|点击快门| P["tap → shoot → photoOutput → finish"]
    X["跳过推荐或未对齐时点击快门"] --> P
```

白框代表当前测量，黄框代表方案目标。上图展示有摄影方案的主路径。没有 `multiGuide` 时，`steer` 走 [Guide.swift](../../Aim/Guide.swift) 的 `ShotPlan.frames` 和 `evaluate`。场景证据不足时不能宣告就绪。框的绘制在 `drawFrames` 和 `drawPortraitMarks`。

对必需的普通物体锚点，`AnchorTracker` 先按纹理追踪。连续三帧没有测到后，`ObjectTrack` 按手机朝向投影上一次实测位置（尚未跟到过则用方案的预测位置），在附近重新做前景实例分割；失败后每六个分析帧重试。候选须通过位置、大小和原主体的 Vision 外观特征比对。两个候选都像、外观比对失败或没有实例时不画白框。唯一可信时用新测的框和姿态重建纹理模板；用于确认身份的彩色参考始终取自原始稳定帧。每次换卡新建跟踪器。人物、猫狗以及背景纹理锚点沿用各自的检测与匹配路径。

本地卡的黄框、眼睛位置和引导线均在卡片预览的坐标系中。`MultiGuide.update` 在稳定后先核对镜头是否指向该卡的中心（x/y 每轴 4%）且手机转正（横滚 ±3°），再检查主体、背景和相机。缺少可靠姿态时等待，不把重合的白黄框当成朝向证据。AI 卡和人物站位沿用各自的角度与目标规则。

选中裁切卡后，`prepareCrop` 在已切换的设备上按原始视场和裁切宽度设置倍率。普通快门和测试快门都在 `captureStill` 中用当前格式、实际倍率再核对一次，倍率失配时不发送快门请求。未选择构图的手动快门不要求这项检查。`AVCapturePhotoOutput` 使用当前镜头拍摄，成片不另做裁切。模拟器走 [Replay.swift](../../Aim/Replay.swift) 的调试分支。

真机 Debug 的实拍开关复用正常拍摄。选卡时保留推荐用的完整取景帧和卡片；手动快门冻结选卡、引导轨迹和按下时的状态。拍摄队列将实际镜头、倍率和可用的姿态读数与同一次曝光绑定，收到成片后另存到记录库。记录不改变手动拍摄条件，也不触发额外快门；文件队列写齐一组之后保留最近十组。
