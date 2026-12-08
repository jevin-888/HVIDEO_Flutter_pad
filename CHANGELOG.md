# 修改记录

## 2026-12-05 · 1.0.15+16 · 拉开空调温度按钮

- 项目 `D:\HVIDEO\Fultter_pad`。空调温度圆盘保持居中，两侧按钮的最大内侧间距调整至竖屏 108 dp、横屏 56 dp，窄屏按可用宽度收紧。
- 静态分析及 17 项测试通过。正式包 `release/HvideoPadControl-1.0.15-16.apk` 已安装至 AUGUST 平板，竖屏按钮中心距由 1.0.14 的 284 dp 增至 396 dp。

## 2026-12-05 · 1.0.14+15 · 空调温度按钮间距适配

- 项目 `D:\HVIDEO\Fultter_pad`。温度读数居中，按钮间距按可用宽度调整。静态分析及 17 项测试通过，正式包 `release/HvideoPadControl-1.0.14-15.apk` 已在 AUGUST 平板安装验证。

## 2026-12-05 · 1.0.13+14 · 视频卡片半透明信息栏

- 项目 `D:\HVIDEO\Fultter_pad`。预览图铺满视频卡片，底部信息覆盖层使用半透明背景，播放图标移至右上角。静态分析及 16 项测试通过，正式包 `release/HvideoPadControl-1.0.13-14.apk` 已在 AUGUST 平板安装并截图验证。

## 2026-12-05 · 1.0.12+13 · 缩小底部播控按钮

- 项目 `D:\HVIDEO\Fultter_pad`。缩小五个播控按钮的图标和垂直留白，触控区最小高度为 48 dp。
- 静态分析及 16 项回归通过。正式包 `release/HvideoPadControl-1.0.12-13.apk` 已覆盖安装至 AUGUST 平板，实测按钮从 65 dp 降到 55 dp。
- `build/test_cache`、`build/unit_test_assets` 沿用上一版的待清理记录，递归清理此前被自动审批拒绝。

## 2026-12-05 · 1.0.11+12 · 播放列表筛选与播控栏排版

- 项目 `D:\HVIDEO\Fultter_pad`。播放列表改为与分类标签对齐的描边按钮，菜单标记当前选项，空列表直接显示提示。播放状态改为进度条上方的居中小字，保留横屏设置入口。
- 静态分析及 16 项测试通过。回归覆盖播放列表筛选、标题居中和上下位置、进度跳转与横竖屏设置入口。正式包 `release/HvideoPadControl-1.0.11-12.apk` 已覆盖安装至 AUGUST 平板。实机确认空列表提示和停止播放布局，菜单选中和播放时标题使用测试数据验证。
- 递归清理测试缓存的命令被自动审批拒绝。待手动清理本项目及 `D:\HVIDEO\Fultter_pad_vod` 的 `build/test_cache`、`build/unit_test_assets`。

## 2026-12-05 · 1.0.10+11 · 平板媒体布局、播放列表与进度

- 项目 `D:\HVIDEO\Fultter_pad`。竖屏 600 dp 起显示三列，媒体标签置于展示图底部。视频分类「全部」显示视频素材库，播放列表选择按各视频图层的条目筛选，卡片显示归属。
- 进度读取现有 `/video/status`，拖动结束后通过 `/video/seek` 向当前图层提交秒数。静态分析及 16 项测试通过，覆盖 599/600 dp、按钮位置、媒体类型、列表归属和 seek 请求。
- 正式包 `release/HvideoPadControl-1.0.10-11.apk` 已安装至 AUGUST 平板，实机确认三列、按钮位置、播放列表选择入口和进度时间显示。实机列表当时为空，归属筛选使用测试数据验证。

## 2026-11-25 · 1.0.6+7 · USB 平板现场连接与 IP 显示

- 在 USB 设备 AUGUST（40301143755520）确认设置地址正确。目标 192.168.2.102 为融合播放器 8.7.51，发现协议 mobile=0、系统未监听 8081；目标已保留配置覆盖升级为 8.7.57，平板直连心跳返回 HTTP 200。
- 地址仅在连接栏显示一次，移除标题和横屏播放区域的重复 IP；错误提示不重复拼接地址，连接拒绝时说明检查播放器 8081 服务。
- 静态分析通过，13 项回归通过（含横竖屏 IP 唯一、端口拒绝提示及原有重连场景）。版本 1.0.6+7，产物 `release/HvideoPadControl-1.0.6-7.apk`。
- 详细记录 `records/20261125-usb-102-diagnosis`；目标播放器备份及端口恢复证据位于 `D:\jumu_fusion_player\records\20261125-target-102-8081`。

## 2026-11-25 · 1.0.5+6 · 自动重连与控制恢复

- 实际项目 `D:\HVIDEO\Fultter_pad`。增加统一连接状态、1/2/4/8 秒退避探测、前台恢复和同 IP 手动重连。播放器就绪后重新初始化全部控制页；支持新版心跳 `instance_id` 检测快速重启，兼容旧心跳。
- 关闭旧客户端并隔离迟到回调，断线后的播放/中控命令不排队重发。显示请求超时、服务端拒绝等具体错误；视频页重试完整初始化，设置页测试连接后释放临时客户端。
- 静态分析通过；11 项回归通过，包含真实 HTTP 停服/恢复、响应丢失不重放、同 IP 重连与设置保存、旧回调、前后台和业务拒绝。新增 flutter_test 仅为开发测试依赖。
- Release 构建、APK 元数据与签名核验通过。产物 `release/HvideoPadControl-1.0.5-6.apk`，包名 `com.hvideo.padcontrol`，版本 `1.0.5+6`。沿用现有 debug 签名配置，未变更签名策略。
- 本轮未安装现场平板或融合播放器，不能代替现场断网及历史崩溃复现。完整记录 `records/20261125-connection-recovery/修改记录.md`。

## 2026-11-13 · 国内依赖源与共享缓存核对

- 锁定依赖和 Android 仓库/Gradle 分发切换国内镜像，共用现有 Flutter SDK 与 Pub 缓存。共同包版本/实际路径校验通过，正式 Android Release 构建成功；业务 API 未修改。
- 详情：`D:\HVIDEO\records\20261113-build-dependency-verification`。

## 2026-10-01 · 统一 Flutter 依赖

- 当前工程 `D:\HVIDEO\Fultter_pad`，共用 `D:\dev\flutter`（3.44.8 / Dart 3.12.2）和全局 Pub 缓存；Dio 5.11.0、shared_preferences 2.5.5、flutter_lints 6.0.0 使用精确版本。锁文件更新并与其他正式 Flutter 工程的共同包一致。
- 静态分析无问题，无保留的 test 目录；Release APK 编译成功。清理与产物哈希见 `D:\HVIDEO\FLUTTER_DEPENDENCIES_20261001.md`，未修改业务 API。

## 2026-09-26 · 1.0.3+4 · 显示 PAD 软件版本

- 连接设置页新增“软件版本 / Version”，显示版本名及构建号（本版为 `1.0.3+4`）。连续点击主页 HVIDEO 标志 5 次进入连接设置。
- 通过现有 Android 平台通道读取已安装应用的 PackageInfo，版本与 APK 元数据一致，无新增服务器 API 或依赖。读取失败时显示“读取失败”，不影响连接设置操作。
- 4 项临时界面测试全部通过：横屏/竖屏显示平台返回的版本（使用不同于发布版的模拟版本验证非硬编码）、页面重建不重复读取、读取失败仍可编辑连接配置、关闭页面后异步返回无异常。临时测试源文件及测试专用依赖已移除。
- `flutter analyze --no-pub` 通过（No issues found），Release 编译成功。交付 `build/app/outputs/flutter-apk/HvideoPadControl-1.0.3-4.apk`（53,128,815 字节），aapt 核对包名 `com.hvideo.padcontrol`、versionName `1.0.3`、versionCode `4`。SHA-256：`4F9C6797618FE7DBD7F6EC591E8E1DA95383C6DBB15E11B5B2DDEA9843C202AE`。本轮未安装到平板进行真机验证。

## 2026-09-24 · 1.0.2+3 · 恢复 PAD 免登录启动

- 1.0.1 打包时包含了工作区已有的强制登录界面，未在交付前发现启动行为变化。播放器 `HttpServer_Auth.cpp` 明确规定 8081 免登录，PAD 强制登录与该接口行为不一致。
- 删除 PAD 登录页、登录/退出入口、认证令牌管理、401 登录跳转及每分钟会话检查；启动直接进入主页。保留网络错误处理与连接设置，清除设置页要求登录的旧提示。
- 保留 1.0.1 的投影关命令及中控 Tab 显隐修复。未修改播放器认证规则或 8080 后台登录。
- 临时完整启动回归通过：使用本地模拟 8081 服务验证首次启动和重启直接进入 MediaPage，无用户名/密码页面和认证请求、无 Authorization 请求头；后台仅启用投影时只有投影 Tab，空绑定缓存下仍发送 power_off。测试源文件及测试依赖已移除。
- `flutter analyze --no-pub` 通过（No issues found）；Release 编译成功。交付 `build/app/outputs/flutter-apk/HvideoPadControl-1.0.2-3.apk`，aapt 核对包名 `com.hvideo.padcontrol`、versionName `1.0.2`、versionCode `3`。SHA-256：`F6664339E5FBA5C3597B3092ABD32AF37B50F1EA34B1C94066A155A922F427B8`。当前仅连接播放器，未在平板安装验证。
- 测试缓存沿用上一轮已被自动审批拒绝清理的路径：`D:\CHUANGWEI\Fultter_pad\build\test_cache`、`D:\CHUANGWEI\Fultter_pad\build\unit_test_assets`，需手动清理。

## 2026-09-24 · 1.0.1+2 · 投影关命令与中控区域显示

- 项目：PAD `D:\CHUANGWEI\Fultter_pad`；播放器 `D:\CHUANGWEI`；点歌服务器 `D:\HVIDEO\Hvideo_server`。
- 连接播放器 `192.168.10.107:5555`（H6_POR，运行版本 2.0.7）诊断。现场配置在排查期间多次变动，曾出现关按钮无绑定、开按钮绑定关机码。
- 设备时间 17:18:15，通过 `POST http://192.168.10.107:8081/api/v1/peripherals/actions/execute_function_button`，提交 `{"region":"projector","button_id":"power_off"}`，返回 matched=1、executed=1、failed=0。日志确认 `/dev/ttyS5`、115200 波特率写出 `445802000002`，内核 TX 从 90 增至 96，RX 仍为 1；这证明发送成功，未证明投影物理关机。
- 平板中控页初始化后缓存功能配置，旧逻辑遇到 `button.functions.isEmpty` 直接返回。即使播放器随后补齐绑定，平板仍不发请求且没有提示。
- 删除本地缓存对命令发送的拦截，始终使用原按钮 ID 调用现有唯一接口，由播放器按最新绑定执行；失败沿用 API 错误提示。投影按钮状态只在请求成功后更新。
- 空调、灯光、投影的 Tab 和内容页统一由 `function_config` 对应区域的 `enabled` 决定，false 时全部隐藏。所有区域隐藏时显示“暂无可用中控功能”，删除原来区域未启用的占位页。
- 从底部导航重新进入中控时重新读取配置，使后台修改的区域显隐生效。Tab 数量与内容页数量来自同一列表，避免切换错位；使用现有 `get_config` 接口，无新增 API。
- 两项临时界面/API 回归测试：旧代码均失败（关命令请求数为 0）；修复后均通过。覆盖过期空绑定下发送 power_off、power_on 参数保持正确、服务端未绑定错误显示。临时测试源文件与测试专用依赖已移除。
- 合并显隐修改后共 11 项回归全部通过：8 种区域显隐组合、重新进入时配置变更/全部隐藏/恢复显示，以及上述两项命令回归；临时测试源文件及依赖已清理。
- 最终 `flutter analyze --no-pub` 通过（No issues found），`flutter build apk --release --no-pub` 成功。交付 `build/app/outputs/flutter-apk/HvideoPadControl-1.0.1-2.apk`（53,161,955 字节）；aapt 核对包名 `com.hvideo.padcontrol`、versionName `1.0.1`、versionCode `2`，包含 ARM 32/64 位及 x86_64。SHA-256：`A4924ECA65E1F6A1B3E3888B7C8F11E314AC164819C7A2E9A87A45D372E7C747`。
- 当前 ADB 仅连接播放器，尚未在平板安装或确认投影物理状态。本轮仅修改 PAD，无播放器 APK 变更。
- 自动审批以 `blocked by policy` 拒绝递归删除本轮生成的两个测试缓存目录，未绕过。需手动清理 `D:\CHUANGWEI\Fultter_pad\build\test_cache` 和 `D:\CHUANGWEI\Fultter_pad\build\unit_test_assets`；临时测试源文件及依赖已清理。
