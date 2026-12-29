# Aim 自动化测试

在 Mac 的 Aim 项目根目录执行 `./Tests/run.sh`。脚本先运行本地 Swift、虚拟镜头和 Python 测试，再选择可用的 iPhone 模拟器运行 AimReplay。可用 AIM_SIMULATOR 指定设备 UDID。日志开头的路径里会生成 Aim.xcresult，Xcode 可打开查看截图。模拟器不可用时脚本返回非零退出码。

- **典型照片的本地构图命中率**：覆盖 9 种具名拍法及 2 种通用取景，同图分别测试自动推荐和点选推荐。[逐图对照](StyleStudy/REPORT.html) · [素材及许可](StyleStudy/photos.zip) · [复现方法](StyleStudy/README.md)。

- **只测点击识别单个主体**：`./Tests/run.sh --tap`。在[7 张真实照片上做 8 次独立点击](Subject/Tap/main.swift)，包括在同一张图分别点红车、灰车。每次只输入图片和归一化点击坐标，检查首次返回的类别、白框是否包含点击点，以及与人工标注框的交并比（IoU）。宠物和人物阈值为 0.80，普通物体沿用物体专项的 0.50；普通物体识别的是实例框，没有车型或品名输出。此入口不运行自动选主体、构图、追踪或 UI。
- **点选 → 推荐 → 按提示拍摄**：`./Tests/run.sh --tap-shot /tmp/aim-tap-shots`，使用空的输出目录。对 10 张照片的 12 个点击走实际主体重识别、本地候选评分、第一推荐、跟踪器和就绪判断；另测纯色与空白天空两次点击。假定原图拍摄时手机水平，测试主摄支持 1×～2× 连续倍率。非原景从目标一侧约 8% 画宽处开始，按提示旋转模拟相机，将原片投影到每一步的实测框和姿态所在的视角，再从像素重新检测；原景只检查静止就绪。标注只用于验收。12 个点击不代替真机换镜、视差或快门成像测试。
- [此前矩形裁图版本的偏好盲评](Subject/Tap/REVIEW.html) · [对应机器测量](Subject/Tap/metrics.json)。先判断左、右或平局，再揭晓原图、修改前后首选与模拟成片。无改善可投平局，不能把 Vision 分当作人类投票。重新打包当前回放：`python3 Tests/Subject/Tap/review.py /tmp/aim-tap-shots /tmp/review.html`，可另传同口径的旧版结果目录。报告不联网。
- **点选后逐模式实测（含强选）**：`./Tests/run.sh --tap-modes /tmp/aim-tap-modes`。每次使用空目录。9 种具名构图及「主体取景」「原景」按界面可选方案、强选已有候选、指定参考框分开统计。归档的[逐图对照](Subject/Modes/REPORT.html)是三张上限版本；新版最多五张，见[典型构图报告](StyleStudy/REPORT.html)。
- **点选后由 OpenAI 独立推荐**：[真实模型结果与逐图报告](Subject/AI/REPORT.html)、[回放说明](Subject/AI/README.md)。已有回包可以离线复验；只有显式运行发送命令才会上传照片并产生 API 费用。
- `./Tests/run.sh --subject` 运行[单主体选择、定位与追踪检查](Subject/README.md)。
- `./Tests/run.sh --discovery` 运行[摄影发现专项](Discovery/README.md)，对照原图、本地候选与实验区域，打开[可视报告](Discovery/REPORT.html)。
- `./Tests/run.sh --special` 运行[真实图片与视频专项用例](Special/README.md)，查看[逐项报告](Special/REPORT.md)。独立运行，未达标会返回非零。
- `./Tests/run.sh --offline` 仅运行本地回归，不需要模拟器、API Key 或相机权限。
- `./Tests/run.sh --field-test` 验证实拍组的选卡、AI 模型与强度、姿态和镜头数据，实际解包核对原景 / 推荐 / 成片的字节。还检查滚动保留 10 组、拒绝不完整写入、删除不影响已导出 ZIP 以及读取此前记录。该项包含在 `--offline` 中，使用已有 JPEG 做文件验证；真机操作见[项目说明](../README.md)。
- `AIM_MEDIA=Tests/Replay/still.mp4 AIM_EXPECT_STILL=1 ./Tests/run.sh --offline` 用 FFmpeg 检查附带的静止视频。也可将 AIM_MEDIA 指向自己的照片或视频，非静止素材不要设置 AIM_EXPECT_STILL。文件只在本地取前 60 秒、按每秒 8 帧取样，检查亮度、稳定和背景相似性，不包含真实陀螺仪数据。
- Xcode 选择 AimReplay 和一台 iPhone 模拟器，Command+U 运行 UI 测试，Command+R 交互回放。点「推荐构图」选择示例，再点「模拟转动」逐步执行提示。手动快门只保存到模拟器临时目录。真机使用 Aim 方案。
- Codex 可通过已注册的 aim-mobilebuild 服务调用 list_sims 和 test_sim。其他 Mac 可用 `codex mcp add aim-mobilebuild -- npx -y mobilebuildmcp@2.7.1 mcp` 注册。脚本直接调用 Xcode 工具，不依赖 MCP。

模拟相机使用合成场景、虚拟姿态和固定的模型响应。它复用构图解析、镜头规划、画面匹配及引导逻辑。UI 测试验证选图、转动、手动拍摄、退出和背景变化。硬件对焦、Vision 识别准确度、真实网络及照片画质需另测。

多锚点回放使用固定方案和合成人体框，地标由实际亮度匹配器搜索。AimReplay 增加启动参数 `-pair` 可观察两目标对齐。离线测试覆盖主体与背景的独立变化、丢失及恢复、跨镜头投影、角度和关系、可选目标与一对一关联。测试不会调用在线模型。运行 `./Tests/media.sh` 可另测实景照片固定区域的已知水平位移，结果只描述小范围匹配能力。

本地回放还模拟了猫狗同框、点选主体、广角切主摄、同类追踪、目标丢失和裁断主体的方案过滤。此用例注入检测框，不含真实相机输入。

[可执行构图用例和验收标准](CASES.md) · 单跑实拍闭环用 `./Tests/run.sh --closed-loop`。
