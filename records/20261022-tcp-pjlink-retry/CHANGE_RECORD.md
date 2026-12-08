# 配套播放器投影控制重试

日期：2026-10-22。实际项目：`D:\HVIDEO\Fultter_pad`。

- 播放器新增直通优先、无密码 PJLink 回退，失败后额外重试 3 轮。原 PAD 15 秒接收超时可能早于后台完成。
- `lib/data/api_client.dart` 的 moduleAction 增加可选 receiveTimeout，只设置本地 Dio 请求选项，不向服务器传递额外字段。
- `lib/data/mobile_control_repository.dart` 按按钮绑定数量配置等待时间，最低 120 秒。
- `lib/presentation/control_page.dart` 传递绑定数量，原有错误展示继续显示服务器具体中文原因。不重放 HTTP POST。
- `pubspec.yaml`：1.0.3+4 更新到 1.0.4+5。
- 恢复锁定依赖后，flutter analyze --no-pub 通过；播放器 API 合约 198 路由 / 345 Web / 25 Flutter 一对一检查通过。
- `flutter build apk --release --no-pub` 成功，Gradle 耗时 246.7 秒。
- 产物：`D:\HVIDEO\Fultter_pad\release\padcontrol-1.0.4.apk`。
- aapt 回读：`com.hvideo.padcontrol`、versionName=1.0.4、versionCode=5；apksigner 验证通过。
- SHA256：`9F4B44B2E6A6A3E1363150B4D8A94FD045141A03B7EBE6D8F14423EA4DD17D82`。
- 构建日志：`D:\HVIDEO\Hplayer\build_logs\20261022-pad-tcp-retry.log`。未安装到实体 PAD。

播放器源码、模拟测试、完整行为说明及对应安装包记录：`D:\HVIDEO\Hplayer\records\20261022-tcp-pjlink-retry\CHANGE_RECORD.md`。
