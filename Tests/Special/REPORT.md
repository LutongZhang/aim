# Aim 专项回归报告

20 张照片，9 段视频，283 帧。48/48 通过，0 项失败。

未达标项 无

每项单独判定。比例分母为整段采样帧数，框可用率不代表身份正确率。[测试口径](README.md)

编号 | 素材 | 检查 | 期望 | 实测 | 结果
---|---|---|---|---|---
P01 | [0-0](../../TestAssets/Commons/0-0.jpg) | 背影识别人形 | >= 1 | 1 | 通过
P02 | [0-0](../../TestAssets/Commons/0-0.jpg) | 背影不虚构眼睛 | = False | False | 通过
P03 | [0-0](../../TestAssets/Commons/0-0.jpg) | 背影提供居中方案 | >= 1 | 1 | 通过
P04 | [0-1](../../TestAssets/Commons/0-1.jpg) | 湖边人物归为人景 | = 人景 | 人景 | 通过
P05 | [0-1](../../TestAssets/Commons/0-1.jpg) | 三分方案人物横向最大误差 | <= 0.0500 | 0.0024 | 通过
P06 | [0-1](../../TestAssets/Commons/0-1.jpg) | 所有候选保留头脚 | = True | True | 通过
P07 | [0-6](../../TestAssets/Commons/0-6.jpg) | 亲子合照检出两人 | = 2 | 2 | 通过
P08 | [0-6](../../TestAssets/Commons/0-6.jpg) | 所有候选保留两张脸 | = True | True | 通过
P09 | [0-10](../../TestAssets/Commons/0-10.jpg) | 远处山坡小人 | >= 1 | 1 | 通过
P10 | [headshot](../../TestAssets/Special/headshot.jpg) | 正脸特写 | = 特写 | 特写 | 通过
P11 | [headshot](../../TestAssets/Special/headshot.jpg) | 双眼中点定位误差 | <= 0.0400 | 0.0033 | 通过
P12 | [headshot](../../TestAssets/Special/headshot.jpg) | 居中方案脸部水平偏差 | <= 0.0500 | 0.0000 | 通过
P13 | [outdoor](../../TestAssets/Special/outdoor.jpg) | 林间半身 | = 半身 | 半身 | 通过
P14 | [outdoor](../../TestAssets/Special/outdoor.jpg) | 眼睛落在上三分线 | <= 0.0500 | 0.0271 | 通过
P15 | [portrait](../../TestAssets/Special/portrait.jpg) | 黑白人像检出眼睛 | = True | True | 通过
P16 | [close](../../TestAssets/Special/close.jpg) | 手持相机无人脸 | = 0 | 0 | 通过
L01 | [7-1](../../TestAssets/Commons/7-1.jpg) | 栈道指向小屋 | >= 1 | 1 | 通过
L02 | [road](../../TestAssets/Special/road.jpg) | 公路指向远方 | >= 1 | 1 | 通过
L03 | [road-wide](../../TestAssets/Special/road-wide.jpg) | 林间道路汇聚 | >= 1 | 1 | 通过
L04 | [7-5](../../TestAssets/Commons/7-5.jpg) | 云海无指向中心的引导线 | = 0 | 0 | 通过
L05 | [7-6](../../TestAssets/Commons/7-6.jpg) | 雾山无指向中心的引导线 | = 0 | 0 | 通过
L06 | [7-8](../../TestAssets/Commons/7-8.jpg) | 雪山无指向中心的引导线 | = 0 | 0 | 通过
L07 | [perspective](../../TestAssets/Special/perspective.jpg) | 透视示意图无人 | = 0 | 0 | 通过
O01 | [close](../../TestAssets/Special/close.jpg) | 点选相机框 IoU | >= 0.5000 | 0.7394 | 通过
O02 | [plant](../../TestAssets/Special/plant.jpg) | 点选绿植框 IoU | >= 0.5000 | 0.6167 | 通过
O03 | [window](../../TestAssets/Special/window.jpg) | 仅选窗台中间花盆 IoU | >= 0.5000 | 0.8178 | 通过
A01 | [cat](../../TestAssets/Special/cat.jpg) | 雪地猫 | = 1 | 1 | 通过
A02 | [tabby](../../TestAssets/Special/tabby.jpg) | 虎斑猫 | = 1 | 1 | 通过
A03 | [dog](../../TestAssets/Special/dog.jpg) | 金毛犬 | = 1 | 1 | 通过
A04 | [dog](../../TestAssets/Special/dog.jpg) | 全身构图保留犬爪 | = True | True | 通过
A05 | [cat](../../TestAssets/Special/cat.jpg) | 猫离场遇犬再返回 | = 有无无有 | 有无无有 | 通过
A06 | [dog](../../TestAssets/Special/dog.jpg) | 犬离场遇猫再返回 | = 有无无有 | 有无无有 | 通过
V01 | [cat-play](../../TestAssets/Special/cat-play.webm) | 黑白猫检出率 | >= 0.6000 | 1.0000 | 通过
V02 | [cat-play](../../TestAssets/Special/cat-play.webm) | 黑白猫误报犬帧比例 | <= 0.0500 | 0.0000 | 通过
V03 | [cat-play](../../TestAssets/Special/cat-play.webm) | 黑白猫追踪框可用率 | >= 0.5000 | 1.0000 | 通过
V04 | [kitten](../../TestAssets/Special/kitten.webm) | 竖屏幼猫检出率 | >= 0.6000 | 0.7500 | 通过
V05 | [kitten](../../TestAssets/Special/kitten.webm) | 竖屏幼猫追踪框可用率 | >= 0.5000 | 0.7188 | 通过
V06 | [kitten-wide](../../TestAssets/Special/kitten-wide.webm) | 横屏幼猫检出率 | >= 0.6000 | 0.7188 | 通过
V07 | [kitten-wide](../../TestAssets/Special/kitten-wide.webm) | 横屏幼猫追踪框可用率 | >= 0.5000 | 0.7188 | 通过
V08 | [running](../../TestAssets/Special/running.webm) | 奔跑犬检出率（含离场） | >= 0.5000 | 0.6562 | 通过
V09 | [running](../../TestAssets/Special/running.webm) | 奔跑犬追踪框可用率 | >= 0.5000 | 0.6562 | 通过
V10 | [dogs](../../TestAssets/Special/dogs.webm) | 双犬场景至少检出一只 | >= 0.9000 | 1.0000 | 通过
V11 | [dogs](../../TestAssets/Special/dogs.webm) | 双犬场景追踪框可用率 | >= 0.5000 | 0.9688 | 通过
V12 | [street](../../TestAssets/Special/street.webm) | 街头行人检出率 | >= 0.8000 | 1.0000 | 通过
V13 | [2-3](../../TestAssets/Commons/2-3.webm) | 夜间人群检出率 | >= 0.8000 | 0.9375 | 通过
V14 | [2-3](../../TestAssets/Commons/2-3.webm) | 运动镜头误判稳定比例 | <= 0.1000 | 0.0000 | 通过
V15 | [1-0](../../TestAssets/Commons/1-0.webm) | 海面波动时稳定帧比例 | >= 0.5000 | 0.8125 | 通过
V16 | [1-10](../../TestAssets/Commons/1-10.webm) | 水流变化时同场景比例 | >= 0.8000 | 1.0000 | 通过
