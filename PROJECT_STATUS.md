# Vita · 1.0.0 (1)

面向 iPhone 的简体中文个人饮食日记，最低 iOS 26，重点验证 iPhone 17 Pro Max。标识符固定为 `com.yann359.Vita`。使用用户已有的 [公开仓库](https://github.com/yann359/Vita)。请勿提交用户的照片、备份或密钥。

## 原始需求与本轮范围

- P0 拍照或相册 → 候选食物 → 核对名称、份量、油盐、餐次 → 仅确认后入库 → 汇总全天。无虚构营养或模拟识别。优先保护历史记录。
- P1 五入口、今日概览、空状态和原生交互。P2 历史、收藏、再吃一次、营养详情、趋势、档案和导出。P3 考虑 HealthKit 和 iCloud。
- 本轮从空仓库搭建整个工程、离线库、计算与存储、相机、界面、测试和 Actions。后续每轮同步更新本文件。

## 工程与体验

- Mac 端选 Xcode 26，安装 XcodeGen 后在根目录执行 `xcodegen generate`，打开 Vita.xcodeproj。项目定义在 project.yml。核心逻辑也可独立运行 `swift test`。应用无第三方运行时依赖。
- Vita/VitaApp.swift 管理启动、导航和串行提交。Core 包含食物快照、单位、汇总、候选解析与 Vault。Camera 包含 AVFoundation 后置相机、PhotosPicker、ImageIO 方向重绘和裁剪、Vision 与云服务。Views 包含首页、日历、表单、Swift Charts、档案与备份。
- 系统动态色与字号、薄荷青绿色、独立营养色。玻璃集中于系统导航和相机操作。用原生 TabView 保留页面状态，中间使用圆形相机符号打开全屏相机；未单独抬高自定义 Tab。使用可减少的弹性动效、数值过渡、触觉和照片缩放。图标源在 Scripts/Vita.svg。
- 借鉴 Apple 健康的指标分层、健身的进度环、手记的按日浏览，参考 [Cal AI](https://www.calai.app/)、[Foodvisor](https://www.foodvisor.io/)、[YAZIO](https://www.yazio.com/)、[MacroFactor](https://macrofactor.com/) 和 [Gentler Streak](https://gentler.app/) 的记录、分析和提示路径。根据公开资料评估，未做付费实机横评。
- 原生依据包括 [WWDC25](https://developer.apple.com/videos/play/wwdc2025/323/)、[Liquid Glass](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)、[AVCam](https://developer.apple.com/documentation/avfoundation/avcam-building-a-camera-app) 和 [Vision](https://developer.apple.com/documentation/vision/vnclassifyimagerequest)。

## 参考项目

GitHub 元数据快照，星数和最后推送月份会变化。只研究设计与功能，未复制代码、模型或品牌素材。

|项目|星数 / 推送月份|许可证|取舍|
|---|---|---|---|
|[awesome-liquid-glass](https://github.com/GetStream/awesome-liquid-glass)|261 / 2025-06|未标明|只参考控件案例|
|[caloryn](https://github.com/VaggelisKa/caloryn)|4 / 2026-11|Apache-2.0|手工记餐与历史，首版避开账号依赖|
|[OnlyYou](https://github.com/leehomyc/OnlyYou)|2 / 2026-04|未确定|参考 AI 交互，隔离密钥与资料|
|[SleepChartKit](https://github.com/DanielJamesTronca/SleepChartKit)|252 / 2025-10|MIT|交互参考，按天统计使用原生 Charts|
|[liquidglassswiftui](https://github.com/praisedp/liquidglassswiftui)|0 / 2025-08|未标明|仅参考玻璃层次|
|[swiftui-spring-animations](https://github.com/GetStream/swiftui-spring-animations)|814 / 2025-01|GPL-3.0|使用系统 spring|
|[Food101-CoreML](https://github.com/ph1ps/Food101-CoreML)|153 / 2018-02|仓库 MIT|单类别覆盖有限，模型权利需单独核查|
|[Mijick Camera](https://github.com/Mijick/Camera)|660 / 2025-09|Apache-2.0|直接管理 AVFoundation 生命周期|
|[SwiftUICharts](https://github.com/Willdale/SwiftUICharts)|967 / 2026-11|MIT|原生选择和柱形图足用|
|[MatchedTransitionDemo](https://github.com/tdobrowolski/MatchedTransitionDemo)|1 / 2026-04|未标明|采用系统 zoom，减少额外视图|

## 识别边界

1. 相机仅请求摄像头权限。照片重绘为最长边 1440 像素的 JPEG。默认离线运行系统通用分类器，对整图与四块局部做别名匹配，去重后列出候选。得分仅代表分类标签。无法可靠称重或分离所有菜，必须输入重量。无匹配时可裁剪、重拍、手工填写或使用云端。
2. 可替换的 Recognizer 协议。当前云端实现为 [OpenAI 图片输入](https://developers.openai.com/api/docs/guides/images-vision)。在「我的 → AI 识别」设置个人 API 密钥与兼容图片和 JSON 的模型。钥匙串采用本机解锁可用级别。每张上传前单独确认，只发处理后的图片、公开食物目录和任务说明。不发送个人档案。API 单独计费，未开通服务。服务商的保留政策仍适用。
3. 模型仅返回食材、候选编号、做法、克数及不确定性。未知编号必须手动匹配或移除。改名称只改标题，要改营养来源请点匹配食材。1 两按 50 克，碗、杯、勺、份、个的克重需本人核准。绝不能以照片判断过敏原安全性。

## 数据与参考

- [USDA FoodData Central](https://fdc.nal.usda.gov/data-documentation.html) SR Legacy，公共领域 CC0。运行 `python Scripts/catalog.py file.zip` 从[固定原始包](https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_sr_legacy_food_csv_2018-04.zip)生成 98 项，脚本校验原始包摘要与 28 个项目单位。每 100 g 可食部分乘以实际克重 / 100。保留 FDC ID、英文描述与食物快照。未知留空，部分合计显示 ≥，趋势跳过不完整日。碘可能没有数据，K 只统计 K₁。
- 美式中餐和近似食材不能代表每份中国家常菜。未找到清晰可再分发的中国食物成分表授权，暂不内置。[Open Food Facts](https://openfoodfacts.github.io/openfoodfacts-server/api/) 采用 ODbL，暂不混库。可按标签自建每百克条目。
- 档案使用 [Mifflin–St Jeor](https://pubmed.ncbi.nlm.nih.gov/2305711/) 静息能量公式，活动倍数为粗略估算，需用户主动采用。默认对照 [FDA 标签 DV](https://www.fda.gov/food/nutrition-facts-label/daily-value-nutrition-and-supplement-facts-labels)。部分营养素额外标明 19–50 岁一般成人的 [维生素](https://www.canada.ca/en/health-canada/services/food-nutrition/healthy-eating/dietary-reference-intakes/tables/reference-values-vitamins.html)和[矿物质](https://www.canada.ca/en/health-canada/services/food-nutrition/healthy-eating/dietary-reference-intakes/tables/reference-values-elements.html) RDA、AI 或 UL。未覆盖全部年龄、生理阶段和临床情况，不作医学判断。

## 安全与发布

- 版本 1 采用 Codable 文件、原子写入、iOS 文件保护及 SHA-256 校验。只在首次目录不存在时初始化。读取异常停止写入。测试旧格式 v0 迁移时先保存原始文件。升级不得因异常重置数据。
- 本机目录排除系统云备份。照片按摘要独立存放，成功提交后才清理已无引用的旧图。完整备份含档案、记录快照、饮水、体重、照片、收藏与自建食物，不含密钥。恢复前校验内容并自动留一份原状副本。JSON 不含图片，CSV 为记录明细。导出未加密，摘要只检测损坏。完整备份当前在内存组装，大型图库需做压力验证和流式优化。
- 参考 [Apple 签名能力表](https://developer.apple.com/help/account/reference/supported-capabilities-ios/)，暂不声明 HealthKit、iCloud 等 entitlement。侧载重签所用 Team、应用标识和钥匙串访问组可能改变，请先导出完整备份，保持签名身份一致。
- 发布前同时递增 project.yml 中的 MARKETING_VERSION 和 CURRENT_PROJECT_VERSION。main 推送自动测试、编译并校验，文档修改除外。通过后推同版本 v 标签，Actions 在官方 macOS 机器上选取 Xcode 26 编译，校验 arm64、Payload、资源与版本，在 Ubuntu 发布并保留旧包。IPA 未签名，需自行重签。模拟器工作流可手动触发。

## 验证与下一步

- 初次核心测试 3 组通过，首轮 Xcode 26.6 真机架构 Release 编译和 IPA 检查通过。
- [Xcode 26.3 验证](https://github.com/yann359/Vita/actions/runs/50961976488)共 6 项测试通过，涵盖单位、缺失项、跨日、幂等、编辑、删除、恢复、迁移、共享照片、档案与识别响应解析。响应解析测试使用测试输入，未调用真实云端。
- [iPhone 17 Pro Max UI 测试](https://github.com/yann359/Vita/actions/runs/50960465158)通过首次进入、选择米饭、保存 130 kcal 和重启。检查首屏后已修正日期截断和空状态按钮位置。
- 真机重点验证授权与拒绝、取景、闪光灯、点击对焦、后台恢复、相册方向与裁剪、中文多菜召回率、云端超时与费用、重签后钥匙串、ProMotion、大字体和键盘。优先扩展有授权的中餐库和实拍评测集，再考虑健康平台同步。

## 1.0.0 正式交付记录

- [iPhone 17 Pro Max 独立启动](https://github.com/yann359/Vita/actions/runs/50961600192)通过安装、启动及本地文件落盘检查。[首页修订后的深色 UI 测试](https://github.com/yann359/Vita/actions/runs/50961976458)再次通过，复查截图确认日期完整、七天对齐、拍照与手动按钮首屏可见。首次引导及旧版首页已检查浅色截图。未做多尺寸全量测试。
- [正式版本](https://github.com/yann359/Vita/releases/tag/v1.0.0)使用 [macOS 构建 50961976488](https://github.com/yann359/Vita/actions/runs/50961976488) 的原始产物。标签任务长时间排队，改用 [Actions 校验并发布](https://github.com/yann359/Vita/actions/runs/50964266589)，确认 f57570a 与标签 93b9215 仅本文件不同。发布成功后取消仍在排队的重复构建 50962311754。
- 通过公开地址回下载 [Vita-v1.0.0.ipa](https://github.com/yann359/Vita/releases/download/v1.0.0/Vita-v1.0.0.ipa)，758428 字节。SHA-256 为 75fd46fdcc8fab237053fda547b406474bc58b9a221b00817fd0ed46c2856380，与构建包、公开摘要及 GitHub 元数据一致。检查 ZIP、Mach-O arm64、版本、标识、iPhone 类型、资源和 98 条食物数据通过。
- 常规发布仍走 v 标签。如遇机器持续排队，可在 Actions 手动运行 Publish verified Vita artifact，输入已成功的 main 构建编号、已有标签及核验过的 SHA-256。该流程只接受除本文件外完全一致的应用树，不覆盖旧版本。
- 本轮未使用任何个人 API 密钥、付费服务、真实饮食照片或签名证书。侧载、实拍和真实云端识别效果仍待真机验收。

## 1.0.1 (2) · 关闭相机后的外观

- 修复用户报告的浅色模式下拍照并退出后页面变黑。将相机的深色外观限制在取景和照片预览视图内，移除对整个弹出页面的外观偏好。餐食编辑与返回页面跟随系统。
- 底部“拍照”仅触发全屏相机，保留原标签，避免在 TabView 内额外构造相机。未更改存储、签名标识和识别服务。
- 回归检查比较相机前后的实际页面亮度，覆盖直接关闭和相册导入后从确认页返回、关闭的路径。模拟器使用项目图标作为相册测试输入，实际运行本机识别，不验证食物准确度。物理快门仍需真机确认。
- [1.0.1 Release](https://github.com/yann359/Vita/releases/tag/v1.0.1) 已发布。[构建 51750504339](https://github.com/yann359/Vita/actions/runs/51750504339)的 6 项核心测试、arm64 打包通过，使用 [Actions 51755490016](https://github.com/yann359/Vita/actions/runs/51755490016) 发布该构建并取消重复排队的标签任务。公开下载复核通过，IPA 757869 字节，SHA-256 为 c72ce4f7bf1ab439b2407cf28b73102ded0d27cc3093a7e3a7c4dd5422f49e94。
- 验证范围。首次模拟器运行通过记餐重启和浅色下从“今日”打开、直接关闭相机并保留原外观的断言，随后测试误点被遮挡的日历，整项测试失败。后续仅改 UI 测试及工作流，应用源码与标签一致。macOS 26 补测超时，macOS 15 两次因托管机器不足被取消。完整相册处理后的返回、深色对照及真机拍摄关闭仍待验证。待资源可用后可手动运行 Vita simulator。真机请分别从今日、饮食打开相机，拍照后取消或保存，确认返回原页面并跟随系统外观。
