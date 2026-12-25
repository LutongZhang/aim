# Aim 公开素材实测

照片使用 macOS Vision 检测与 Aim 本地构图算法，保留原图长宽比，最长边缩至 960 像素。候选数为去除重复取景框后成功评分的数量，列出最多三种不同构图。仅检查已检测到的人脸和人体框，不能据此推断漏检率或审美准确率。

| 原始素材与作者 | 许可 | 设备 / 等效焦距 | 人脸 / 人体 | 候选数 | 构图 |
|---|---|---|---|---|---|
| [0-0.jpg · Hiker admiring lake views (89f4a386-9256-4ad9-9696-72672fa5dc72).JPG](<https://commons.wikimedia.org/wiki/File:Hiker_admiring_lake_views_(89f4a386-9256-4ad9-9696-72672fa5dc72).JPG>) · NPS Photo | Public domain | 未知 / 未知 | 0 / 1 | 1 | 原景 |
| [0-1.jpg · Hiker admiring view of lake (c37df48e-5396-4756-903d-43b867f04d98).JPG](<https://commons.wikimedia.org/wiki/File:Hiker_admiring_view_of_lake_(c37df48e-5396-4756-903d-43b867f04d98).JPG>) · NPS Photo | Public domain | 未知 / 未知 | 1 / 1 | 3 | 三分法、地平线 |
| [0-10.jpg · The Old Man of Storr, Isle of Skye, Scotland - Landscape photography - Flickr - Giuseppe Milo (www.pixael.com).jpg](<https://commons.wikimedia.org/wiki/File:The_Old_Man_of_Storr,_Isle_of_Skye,_Scotland_-_Landscape_photography_-_Flickr_-_Giuseppe_Milo_(www.pixael.com).jpg>) · Giuseppe Milo from Dublin, Ireland | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0) | iPhone 13 Pro Max / 26 mm | 0 / 0 | 20 | 黄金分割、中心构图、地平线 |
| [0-6.jpg · First Day Hike2014 picnic stop2 Shellie Leete (11696895556).jpg](<https://commons.wikimedia.org/wiki/File:First_Day_Hike2014_picnic_stop2_Shellie_Leete_(11696895556).jpg>) · vastateparksstaff | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0) | NIKON D40X / 15 mm | 2 / 2 | 1 | 原景 |
| [7-1.jpg · Wooden walkway leading to a hut with straw roof in front of karst mountains at sunset, Vang Vieng, Laos.jpg](<https://commons.wikimedia.org/wiki/File:Wooden_walkway_leading_to_a_hut_with_straw_roof_in_front_of_karst_mountains_at_sunset,_Vang_Vieng,_Laos.jpg>) · Basile Morin | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) | Canon EOS 5D Mark IV / 未知 | 0 / 0 | 19 | 地平线、黄金分割、中心构图 |
| [7-5.jpg · Sunset in the Himalayas.jpg](<https://commons.wikimedia.org/wiki/File:Sunset_in_the_Himalayas.jpg>) · Sergey Pesterev | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) | NIKON D800 / 24 mm | 0 / 0 | 19 | 地平线、黄金分割、三分法 |
| [7-6.jpg · Foggy sunset view from Moos mountain, Baden-Württemberg, Germany.jpg](<https://commons.wikimedia.org/wiki/File:Foggy_sunset_view_from_Moos_mountain,_Baden-W%C3%BCrttemberg,_Germany.jpg>) · Thomas Heins from Friesenheim, Deutschland | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0) | Canon EOS R5m2 / 未知 | 0 / 0 | 19 | 地平线、黄金分割、中心构图 |
| [7-8.jpg · Sunset view of Everest.jpg](<https://commons.wikimedia.org/wiki/File:Sunset_view_of_Everest.jpg>) · Nir B. Gurung | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) | NIKON D7200 / 15 mm | 0 / 0 | 19 | 中心构图、层次构图、黄金分割 |

## 视频

视频按每秒 8 帧采样，中心裁至竖屏并转为 72 × 96 灰度图。未包含手机姿态数据，稳定判定仅参考画面变化。相似帧指与首帧相似，不代表构图正确。

| 原始素材与作者 | 许可 | 总帧数 | 稳定帧 | 相似帧 |
|---|---|---|---|---|
| [1-0.webm · Ocean waves at Lækjavik beach, Iceland.webm](<https://commons.wikimedia.org/wiki/File:Ocean_waves_at_L%C3%A6kjavik_beach,_Iceland.webm>) · Alexander Grebenkov | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0) | 71 | 48 | 71 |
| [1-10.webm · Carmel River Meets Pacific Ocean.webm](<https://commons.wikimedia.org/wiki/File:Carmel_River_Meets_Pacific_Ocean.webm>) · CarlxB | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) | 56 | 21 | 56 |
| [2-3.webm · Vespero en Hong Kong Island (2014) 02.webm](<https://commons.wikimedia.org/wiki/File:Vespero_en_Hong_Kong_Island_(2014)_02.webm>) · RG72 | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0) | 86 | 0 | 8 |

## 复测

在 Aim 工程目录运行 `./Tests/media.sh`。需要 Mac、Xcode 和 FFmpeg。素材为 Wikimedia Commons 原文件，各自适用表中许可，随附 JSON 记录原始链接及署名。图片和视频未发送至云端。
