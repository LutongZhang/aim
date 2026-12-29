# Aim 摄影方案 API 2.0

手机直连 OpenAI 的主动构图已接入多锚点。模型生成 plans，App 使用选中方案的锚点、关系、角度和镜头偏好。请求中的相机参数作为说明随 JPEG 一起传入。App 内取景反馈与文档中的完整跨进程消息分开，当前没有额外的手机端 JSON 服务。本地与自有网关的候选取景框也会转换成 PhotoPlan，使用相同的 AnchorTracker 和 MultiGuide。独立的站位模式继续使用人体站位框。

v1 原样保留。v2 将 camera 拆为 geometry 和 movement，并把 anchors、relations 收到 visual 下。删除 height 身体部位枚举和 confirmHeight 操作。target.height 仍表示画面占比。

## 调用约定

1. 手机用同一张转正、去镜像、清除位置元数据的完整图片分别调用本地规划器或用户授权的云端规划器。propose(imageBytes, request) 返回 response。只传图片时由适配器补齐元数据，context 为 null。
2. 模型只生成 plans。版本、请求 ID、帧 ID 和来源由适配器填写。手机验证结构、跨字段约束和设备能力。按来源分别展示，用户用 (requestId, frameId, provider, planId) 选择其中一项。
3. 手机保留原帧、特征、姿态与镜头信息。update(observation) 融合实时画面、同一时刻的传感器、跟踪和相机状态，向 UI 返回 Guidance。选中方案在一次执行中只读，切换时清除旧跟踪并忽略迟到结果。重新规划使用新帧及新 ID，任何额外上传均需单次授权。

字段必须出现，可空值用 null 表示未知或无约束。禁止附加字段。JSON Schema 是应用内部合约，适配器负责转为具体推理服务支持的格式。

| 接口 | Schema | 完整样例 |
|---|---|---|
| PlanRequest | [输入](request.schema.json) | [请求](examples/request.json) |
| PlanResponse | [输出](response.schema.json) | [本地](examples/local.json) · [OpenAI](examples/openai.json) |
| Guidance | [执行反馈](guidance.schema.json) | [调整中](examples/guidance.json) · [已就绪](examples/ready.json) |

## 输入

- version 固定 2.0。requestId 标识请求，frameId 标识原图。image.mime 为 JPEG 或 PNG 的 MIME 类型，widthPx 和 heightPx 是转正后的像素尺寸。maxPlans 为 1 至 3。
- context.pitchDeg、rollDeg 是当前角度。horizontalFovDeg、verticalFovDeg 为转正后实际水平与垂直视场角。sourceZoom 以主摄为 1。availableZooms 是设备可用倍率，空数组表示未知。
- subjectDistanceCm 是与主锚点匹配的可靠实测距离，单位厘米。没有深度测量、目标对应不明或距离过期时置空。它不代表手机高度，也不保证能测量位移。

## 输出

provider 为 local 或 openai。plans 按推荐顺序排列，允许空数组。每项的 id 在该响应内唯一，title 为展示名，reason 只用于展示。score 可空，0 至 100，仅在同来源内参考。composition 可选 center 中心、thirds 三分、leadingLines 引导线、negativeSpace 留白、symmetry 对称、layers 层次、diagonal 对角线、horizon 地平线或 other 其他。

preview 使用输入图归一化左上角 x、y 及宽高同比例 size，0.4 至 1，禁止越界。type 为 crop 或 reference。建议平移、指定俯仰角或非零翻滚角时只能用 reference，无法通过裁剪预测遮挡和透视。预览不参与最终照片保存。

### visual 视觉目标

- anchors 为 1 至 5 个锚点。首项是必选主锚点。没有可靠语义对象的风景可以用有纹理的 region，无可信目标时返回空方案列表。id 在方案内唯一，label 为描述，kind 为 face、person、group、animal、object、landmark、horizon 或 region。required 为 false 的辅助锚点不阻止就绪。
- sourceBox 的 x、y 为原图左上角，width、height 为原图框宽高。target 的 cx、cy 为最终画面中的中心，height 是最终高度比例，null 表示大小不限。坐标范围均为 0 至 1，向右、向下为正。无目标宽度时按跟踪对象的可见宽高比绘制示意框。预览黑边不计入坐标。
- relations 最多 6 条，a、b 指向不同必选锚点的 id。leftOf 要求 A 右边缘加 gap 不超过 B 左边缘，above 要求 A 下边缘加 gap 不超过 B 上边缘。noOverlap 至少一轴分离且间隔达到 gap。间隔按对应轴归一化，使用实测框验证。
- 初始建议中心每轴容差 0.04，高度相对容差 12%。必选锚点丢失为 unknown。可选锚点不能替代必选锚点。

### geometry 几何约束

pitch 和 roll 各自可为 null，表示自由。非空时 targetDeg 为绝对目标，toleranceDeg 是允许的双向误差 1 至 10 度。后摄光轴相对水平面的 pitch 范围为 −90 至 90，仰拍为正。摄影者看屏幕时手机顶部向右偏为正 roll，目标范围 −45 至 45。以目标减当前求剩余角，取最短旋转方向。重力不足以校平或姿态无效且有对应约束时返回 unknown。无角度约束时 geometry 通过。

preferredZoom 是机位参考的建议倍率，可空。对于可复现的裁切，镜头和倍率取决于摄像头实际视场及 preview.size；本地与 AI 卡在展示前核对可达性，切镜后和快门前回读校验。机位参考仍可按画质选择倍率。

### movement 移动建议

null 表示没有初始位移建议。一次只提供一个方向。lower、raise 指手机平移下降或升高，left、right 指沿初始水平朝向的左右侧移，closer、farther 指靠近或远离主体。estimatedDistanceCm 是可空的初步估计，非空需有可靠 subjectDistanceCm，范围 1 至 500 厘米。普通单张广角图应为 null。仅在本地可追踪位移且尺度可靠时显示距离进度。

每轮先检查目标。已满足时跳过建议。需要消除遮挡或改变透视时才试用建议，优先尝试小幅度变化。到达估计距离后停止本轮动作并复评。没有位移测量时按下一次稳定画面复评。若无改善、角度冲突或无法验证，暂停并重新规划。禁止重复要求继续后退或按同一距离循环移动。

## Guidance 视觉匹配反馈

相机内的 Guidance 是 UI 直接使用的 state、matches 和可选 suggestion。跨模块 JSON 示例还包含方案标识、sequence、stableMs 和 checks。后者描述完整 v2 执行器接口。直连方案的 matches 提供全部锚点。第一个是当前突出显示的目标，按 ID 关联原方案。可选 detail 为 UI 的补充提示。

- state 为 moving、aligning、evaluating、ready、lost、replan。移动时更新框并隐藏方向建议，稳定 600 毫秒后评估。就绪后移动立即撤销绿框。目标丢失时不伪造白框，场景改变时撤下双框。
- matches 数组每项用 anchorId 标记目标。currentBox 是白框，丢失时省略。targetBox 是固定黄框。两者使用取景内容的归一化左上角和宽高。无主体时，白框显示原目标在当前视野的投影，超出视野后限制在边缘，黄框在中央。
- matchScore 从 0 到 1，取中心接近度的 50%、交并比的 30% 和高度相似度的 20%。中心接近度为 max(0, 1 − 2 × 中心欧氏距离)，高度相似度为较小高度除以较大高度。匹配度控制黄框亮度和线宽，不能单独触发就绪。
- aligned 表示该框已达标。首版要求中心每轴偏差不超过 4%，高度相对偏差不超过 12%，主体框有重叠。站位模式还检查全身上下边缘。画面水平、场景相似、稳定和相机就绪另行检查。背景证据不足时允许手动拍摄，不亮绿框。
- suggestion 仅在调整时可选。required 固定为 false，删除建议不影响结果。pan 左右转镜头、tilt 上下俯仰、roll 转正、subject 移动人物、translate 平移机位。scale 表示主体占比需要调整：closer 提示把手机移近主体，farther 提示把手机移远；这条建议不会调整镜头倍率。direction 表示建议操作的方向，与屏幕上的白框运动方向可能相反。
- 完整消息中的 provider 和 planId 绑定方案，sequence 为递增序号，stableMs 为连续稳定毫秒数。checks 下 visual、geometry、scene、cameraReady 分别表示视觉目标、几何约束、场景一致性、相机准备情况。每项取 pass、fail 或 unknown。ready 要求全部 pass、稳定至少 600 毫秒且必选目标已对齐。没有自动拍摄动作。

## 迁移和验证

v1 的 waist 等值不能直接换算位移。旧客户端继续使用 v1，切换到 v2 时根据原图重新规划。无可靠主体或区域的纯裁剪结果只作为旧版预览保留。

在本目录运行以下命令。测试覆盖 JSON 结构、部分跨字段约束和就绪门槛，不涉及真实相机或模型质量。

```sh
python3 -m venv /tmp/aim-contract-venv
/tmp/aim-contract-venv/bin/python -m pip install 'jsonschema>=4.18,<5'
/tmp/aim-contract-venv/bin/python test_contract.py -v
```

## 当前实现及边界

- 手机直连使用同目录的 response.schema.json，构建时复制进 App，运行时提取 plans 与定义生成模型请求。选择之前不会启动多锚点跟踪，换方案或退出会丢弃旧的跟踪状态。
- 目标是 1 至 5 个，优先让模型挑选 2 至 4 个有区分度的主体。能找到可靠对象时才增加锚点。没有可用方案时保留离线推荐。卡片上的目标数包含可选锚点，取景区进度仅统计必选锚点。人脸与人体基于 Vision 检测和位置连续性匹配，group 需要一组可见人体。
- 非人物锚点从 72 × 96 的亮度图提取小区域，用视场和相对姿态重新投影，在附近搜索原始纹理。遮挡、弱纹理、重复图案、快速运动或显著视差都可能造成漏检或误配。horizon 对应有纹理的局部岸线，当前没有整条地平线的分割算法。投影超出视野或纹理证据不足时需重新对准或重新选景。
- 画面上只突出一个目标。目标丢失先找回，之后对齐位置和占比，再检查关系。关系满足前不亮绿框。相机的姿态、对焦状态和背景证据也必须满足条件。所有移动建议都可忽略。没有启用深度测距和自动二次上传。

## 本地取景与选主体

- 本地规划在稳定帧检测人脸、猫狗和人体。点选时优先使用点中对象，未命中语义对象时尝试跟踪该点附近有纹理的区域。点选仅触发本地重算，保留当前取景倍率，等待用户再选择方案。
- animal 使用 Vision 动物检测。本地猫狗类别是追踪器内部信息，跨镜头按同类、投影位置、尺寸和上一帧匹配。无法分辨外观相近的同类宠物个体。目标消失时不使用全画面的显著区域代替。
- 本地每张卡片有一个主目标，出现独立可跟踪的背景区域时会增加第二个目标。纯色、重复背景或过小的裁剪不强制凑齐两个目标。仅显示可容纳主体的取景方案。位置与大小在候选框内归一化，实时追踪再用实际视场投影原始框。
