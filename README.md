# HVIDEO 平板控制

这是面向 Android 平板的 Flutter 控制端，页面与接口按 `http://服务器IP:8081/` 的 HVIDEO 移动控制终端实现。

PAD 使用播放器 8081 局域网免登录控制接口，启动直接进入主页，无需用户名或密码。

## 默认连接

- 服务器：`192.168.1.131`
- 端口：`8081`
- API Base URL：`http://192.168.1.131:8081/api/v1`

主页提供“重新连接”和“连接设置”按钮，也保留连续点击 HVIDEO 标识 5 次的入口。设置页支持修改 IP、测试 `/system/status`；端口固定 8081。保存相同 IP 也会关闭旧客户端并完整恢复控制数据。

客户端每 5 秒检测 `/heartbeat`，连接中断后按 1、2、4、8 秒间隔持续探测（间隔之外还包含请求耗时）。心跳成功后确认 `/system/status` 就绪，再重新读取列表、图层、中控配置和播放状态。应用回到前台时主动恢复；播放、投影开关等控制命令不自动重发。

新版融合播放器的心跳增加 `instance_id`，可识别两次检测之间发生的快速重启。旧播放器不返回该字段时仍支持网络故障恢复和手动重新连接。

连接设置页显示“软件版本 / Version”，包含当前已安装 PAD 的版本名与构建号，直接读取 APK 信息。

## 横竖屏适配

- Android 平板横屏、竖屏均可使用。
- 素材网格、场景网格、中控温度区、投影控制、播放控制栏和设置页会根据可用宽度调整。
- 设置页在宽屏横向排列操作按钮，在窄屏纵向排列并支持滚动，避免键盘或小尺寸横屏溢出。

## API 规范

后端响应严格按以下格式解析：

```json
{"ok": true, "data": {}, "error": null}
```

模块动作严格使用：

```text
POST /api/v1/{module}/actions/{action}
```

动作 body 只允许动作参数，禁止把 `module`、`action`、`type`、`code`、`param` 放入 body。

## 开发与构建

```powershell
flutter pub get
flutter analyze
flutter build apk --release
```

Release APK：

```text
build/app/outputs/flutter-apk/app-release.apk
```

Android 已启用 `INTERNET` 权限和局域网 HTTP 明文访问。
