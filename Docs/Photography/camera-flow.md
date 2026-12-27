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
    L --> N["recommend 保留当前镜头与倍率，等待稳定"]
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
| 输入 | 稳定帧、主体框、亮度网格、人像特征和镜头范围 | `CompositionFrame.context` 描述本帧，`sendScene` 发送完整取景帧和上下文 |
| 生成 | `LocalScene.ranked` 调用 `Framing.candidates`，检查主体留边，计算 Vision 美学分、筛选和去重 | [Composition.swift](../../Aim/Composition.swift) 的 `cards` 解析主体及摄影方案，核验本地证据、主体身份、镜头可达性和构图约束 |
| 输出 | `localList` 可先展示。等待 AI 时可以直接选本地卡片 | `publishDirect` 展示有效结果，允许切回本地。没有有效结果时提示失败 |
| 选卡 | `pickConfirmed` 递增 `revision`，防止迟到的旧结果覆盖选择 | 含 `subjectIds` 的卡片在 `pick` 中复核当前画面，场景变化时要求重算 |

开关负责配置密钥；推荐菜单单独决定每次的主体来源。「AI 构图」锁定手选或本地自动选出的 `selected` 主体；「AI 主体 + AI 构图」忽略先前白框，发送 `selection=auto`。本地构图不发送照片。相关协议见 [v3 响应结构](v3/response.schema.json)。

## 3. 白框、黄框与就绪状态

```mermaid
flowchart TD
    A["pickConfirmed → beginShot"] --> B{"实际镜头能覆盖所选取景？"}
    B -->|否| C["重算或按当前画面手动拍摄"]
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

快门只要求相机会话处于可用且空闲的状态。`AVCapturePhotoOutput` 使用当前镜头拍摄，`photoOutput` 直接保存原生处理过的照片到系统相册。推荐缩略图只用于预览。模拟器走 [Replay.swift](../../Aim/Replay.swift) 的调试分支。
