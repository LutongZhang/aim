# Aim 摄影方案 API v1.0 · 设计稿

目标是让同一个执行器能执行本地和云端的摄影方案。输入只需要一张完整的广角图片。姿态、镜头能力均可缺省。手机实时画面、传感器数据和用户操作在执行阶段持续更新，方案本身保持不变。本文定义下一版接口，现有 App 尚未切换。

## 数据流

```mermaid
flowchart TD
  A[稳定的广角帧和可选快照] --> L[本地规划器]
  A -->|用户授权单次发送| G[OpenAI 适配器]
  L --> V[统一方案校验]
  G --> V
  V --> S[分来源展示预览 · 用户选择]
  S --> E[手机端执行器]
  O[实时画面 · 姿态 · 镜头状态] --> E
  E --> U[双框与单步动画]
  U -->|移动或确认机位| O
  E -->|达标| R[绿框 · 手动快门]
  E -->|原方案失效| X[稳定后重新规划]
  X --> A
```

## 模块接口

以下为 Swift 风格签名。调用发生在 App 内，无需部署中间服务器。

```swift
protocol Planner {
    func propose(image: Data, request: PlanRequest) async throws -> PlanResponse
}
protocol GuideEngine {
    mutating func select(_ key: PlanKey, from response: PlanResponse, snapshot: Snapshot) throws
    mutating func update(_ observation: Observation) -> Guidance
    mutating func confirmHeight()
    mutating func cancel()
}
```

| 类型 | 定义 | 样例 |
|---|---|---|
| PlanRequest | [请求](request.schema.json) | [同一张广角图的元数据](examples/request.json) |
| PlanResponse | [统一方案](response.schema.json) | [本地](examples/local.json) · [OpenAI](examples/openai.json) |
| Guidance | [一次引导状态](guidance.schema.json) | [向上抬镜头](examples/guidance.json) |

- 图片字节与请求一同传入，元数据文件本身不含图片。先按 EXIF 转正、去镜像、去位置元数据，尺寸与实际像素一致。手机可用 0.5× 或 1×，保持完整视野。请求方生成版本、请求 ID、帧 ID 和数量上限。只有图片时由调用端填入图片元数据，context 置 null。
- Snapshot 在设备上持有同帧图像、时间戳、相机内参、姿态和本地特征，缺失项标记未知。context 仅提供可选的角度、视场和倍率。JPEG 和必要上下文由适配器打包。密钥、绝对定位、原始传感器流不进入方案。
- 本地与 OpenAI 各自返回 plans，响应中的 provider 和关联 ID 由手机适配器填写。模型只需生成 plans。PlanKey 为 requestId、frameId、provider 和 planId 的组合。不同来源的方案不能按数组下标关联。每个执行器实例只绑定当前选中方案，切换时销毁旧状态，丢弃旧任务回调。
- Observation 是本地输入。含单调时间、当前镜头和实际视场、姿态与角速度、带置信度的锚点框、场景相似性、测光对焦状态和稳定性。缺失观测用未知表示。传感器采样与视频帧按时间对齐。UI 只接收当前执行实例递增的 sequence。
- 用户按快门可随时拍摄。capture 只表示允许亮绿框，不能触发快门。存储全分辨率拍摄结果。预览框不参与成片裁剪。

## 摄影方案的语义

**同一张图，两个空间。** sourceBox 与 preview 使用输入图坐标，target 使用最终取景坐标。原点在左上，向右、向下为正，分别按宽高归一化。所有框必须在画面内。预览保持输入宽高比，size 同时乘原宽高。实时框先映射到预览可见内容区域，再绘制到屏幕，排除黑边。v1 不支持改变横竖方向后继续对齐。

| 字段 | 约定 |
|---|---|
| plans | 依次从优到次，最多三项。空数组表示无可靠方案。score 是可空的来源内预估值，不能跨来源直接比较。 |
| preview | crop 表示可以从原图取景，reference 表示仅供参考。指定目标俯仰或改变机位时必须用 reference。 |
| camera.height | keep 保持原高度，lower、raise 表示相对变化，其余是相对摄影者身体的高度。用户确认后才算满足。仅靠重力无法测出离地高度。 |
| camera.pitchDeg | 后摄光轴相对水平面的绝对夹角。仰拍为正，俯拍为负。null 允许从原图取景方向推导。 |
| camera.rollDeg | 摄影者面对屏幕时，手机顶部向右偏为正。0 代表水平，null 不约束。接近垂直俯拍时重力无法可靠校平。 |
| camera.zoom | 相对主摄 1× 的建议倍率。已知设备档位时限于可选项。null 由本地规划。切镜后按实际视场重新投影。 |
| anchors | 同时描述源图中的对象和最终期望位置。第一项为主锚点，其余可表示山峰、建筑、地平线等。required 表示必须能验证。height 为最终框高占比，null 只约束位置。人脸、人体和人群框不能混用。 |
| relations | 两个必选锚点之间的硬约束。leftOf 表示 A 右边缘加 gap 不超过 B 左边缘，above 同理。noOverlap 表示至少一条轴上分离且间距不小于 gap。gap 按对应轴归一化。 |

**执行优先级**　先确认机位、选镜并等待镜头稳定，再校正水平和俯仰，最后对齐主体与背景。明确的 pitchDeg 优先于预览框推导的垂直方向，避免两套指令互相抵消。左右方向可先按原图投影粗调，再通过锚点修正。更换机位后旧视线只能作为初值。没有可验证的锚点时，只有原机位且视线和背景证据充分才可判定达标。无法同时满足约束则重新规划。

**样例**　初始俯拍 12°，选择腰部机位的方案。确认高度后重新读取姿态，若仍是 −12°，目标 +8°，显示向上倾斜 20° 的动画。随后检查人物中心 (0.33, 0.56)、人体高度 60%、雪山主峰中心 (0.67, 0.20)，人物右边缘与山峰左边缘至少相隔画面宽度的 4%。这里的数值用于协议演示。

## 反馈与失败处理

1. 移动时更新可追踪白框和目标黄框，保持当前操作。检测到明显移动或丢失目标，立即撤销绿色就绪状态。画面、角速度和主体连续稳定 0.6 秒后再做新决策。
2. 每次只输出一个动作。pan、tilt、roll 表示手机转动，height、distance 表示移动机位，subject 表示被摄者移动。direction 指执行者动作方向。angleRemainingDeg 为非负差值。无可靠框时使用 null，禁止虚构跟踪点。
3. 建议首版容差为俯仰 3°、水平 2°、中心每轴 4%、高度相对误差 12%。硬关系、对焦测光和场景一致性必须同时通过。阈值由本地统一管理，后续用真机数据校准。
4. required 锚点丢失进入 lost，稳定后尝试重识别。无姿态、硬件不支持或连续稳定观察仍互相冲突时进入 replan，允许手动拍照或重选。不能用“未检测到”代替“已满足”。
5. 重算基于新的稳定帧和新 ID。本地可以离线重算。云端每次发送均需用户确认，默认不连续上传。失败时保留同帧可用的本地结果，禁止静默替换已选择的方案。
6. 格式错误、越界、ID 重复、悬空关系、目标互斥或缺少必要能力时拒绝对应方案。取消、超时、无授权、网络失败与空结果分开报告。模型给出的文本只用于展示，不解析成执行指令。

## 迁移与验证

旧 SceneReply.crops 可映射成 preview，camera 使用 keep 和空目标，anchors 和 relations 可为空，禁止根据裁剪框臆测机位。旧 order 仅用于排序。新规划器应先适配现有本地 Framing 和云端解析，再接入 GuideEngine，最后用回放和真机测试角度符号、跨镜头误差与机位改变后的重识别。

在本目录用 Python 3 执行以下命令。验证程序检查示例、结构和部分跨字段约束，尚不模拟传感器或调用云端。

```sh
python3 -m venv /tmp/aim-contract-venv
/tmp/aim-contract-venv/bin/python -m pip install 'jsonschema>=4.18,<5'
/tmp/aim-contract-venv/bin/python test_contract.py -v
```
