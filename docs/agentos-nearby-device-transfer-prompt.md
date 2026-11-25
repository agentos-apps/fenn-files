# 给 AgentOS Gateway 开发者的提示词

> 历史提案。当前 Fenn 已切换到 Gateway 的设备级 `GET /discoverykit/peers` 和 `POST /transferkit/send`。

请实现第三方桌面应用发起的设备级附近传输。用户在 Fenn 内选中文件、文件夹或混合选择，点击一台附近设备，对方由 AgentOS Desktop 展示接收请求、进度及结果。接收设备可以只运行 AgentOS。发送方在 Fenn 内完成选设备和发送。

## Fenn 已接入的 HTTP 接口

两个接口都使用现有 AppKit Bearer Token。请按正常授权流程校验调用方及其权限。Fenn 已通过 `agentos-sdk-ts@2.5.2` 的 `withAppAuthRetry` 和 `apiClient`，以已注册的 `com.litevar.fennFiles` 身份调用下列路径。Gateway 实现后即可用当前 Fenn 联调，其他获授权的应用也应能调用。

- `GET /discoverykit/devices` 返回 HTTP 200 和 JSON 数组。每项有 `deviceId`、`name`（公开用户显示名，可为空）、`deviceName`、`deviceType`、`online`。使用内置「附近传输」的附近设备来源与可见性规则。按设备 ID 去重，排除本机和离线设备。同名用户的不同设备各占一项。接收端无需注册调用方的 App。零台设备返回 `[]`。这些字段已足够绘制设备卡片，应用列表可以省略。
- `POST /transferkit/send-to-device` 接收下方 JSON。Gateway 根据设备 ID 解析接收端。请求中的 `filePath` 是发送端的本地路径，`fileName` 是接收端的相对路径。例如下方文件在接收目录中应保存为 `资料/说明.txt`。

```json
{
  "requestId": "4be76166-2610-4937-82f9-c8fa1c543017",
  "targetDeviceId": "device-b",
  "files": [
    { "filePath": "/Users/example/Downloads/资料/说明.txt", "fileName": "资料/说明.txt", "size": 128 }
  ]
}
```

成功受理后返回 HTTP 200 或 202 和现有 `TransferSession` JSON，其中 `transferId` 是本次会话的真实、稳定 ID，`targetDeviceId` 匹配请求，`state` 和 `progress` 反映当前状态。受理只代表任务已创建，对方的接受、拒绝、取消或完成通过会话状态反映。Fenn 继续使用现有 TransferKit 状态查询和取消接口。

Fenn 在同一次选择中重试会复用 `requestId`。请以调用方身份、目标设备和 `requestId` 作为幂等键。并发或响应丢失后的相同请求都应得到同一会话。同一键携带不同文件清单返回 409。鉴权或参数校验失败不创建会话。无效登录返回 401，缺少设备发现、发送或文件权限返回 403，发送前目标已不可达返回 410。保留 404/405/501 表示设备接口未提供，这样 Fenn 能准确区分“需升级”和“设备已离线”。

## Gateway 与接收端的分工

1. 请对照 `agentos-desktop/lib/apps/nearby_transfer/nearby_transfer_controller.dart` 的 `_buildScanResults` 与设备发送调用，以及 `agentos-api/lib/src/services/discoverykit/discoverykit_service.dart` 的现有过滤逻辑。为上述新路由提供经授权的设备视图，保留 `/discoverykit/peers` 对应用发现的既有语义。
2. 对照 `agentos-api/lib/src/controllers/transferkit/transferkit_controller.dart` 的 `_send`。普通应用发送会补入应用用户 ID。新路由应复用受信任的设备发送路径，将真实调用方记录在本机，用于授权、审计、状态查询和取消。接收端的设备传输信封请按现有内置设备发送方式构造，省略用于投递到远端应用的 `userId` 和 `targetBundleId`。这两个值会触发 Runtime 的 `PendingTransferRequest.isAppToApp` 判定。对方现有 Desktop 的 `_listenIncomingTransfers` 只为设备级请求展示系统接收界面。保留原 `/transferkit/send` 的应用投递行为。
3. 尊重接收设备的可见性、配对、接收策略和保存目录。请验证确认、拒绝、自动接收和进度通知。设备级会话的查询、取消须校验调用方所有权。
4. 沿用 Gateway 的文件访问授权。对 manifest 中的实际源文件校验读取权限，校验接收相对路径，防止路径越界。对于下载目录等应用数据目录外的文件，应使用用户已授权的文件访问能力。若当前安装没有相应授权，应返回明确的权限错误或通过可信界面取得对本次选择的授权。文件路径字符串本身不构成访问授权。

## 验收

用两台受控设备联调。A 安装 Fenn 和新版 Gateway，B 只运行当前可用的 AgentOS Desktop 并开启附近传输。A 的 Fenn 应列出 B。点击一次，B 的 AgentOS 应只收到一次请求。验证单文件、多选、含子目录和零字节文件的文件夹、保存层级及内容一致性。分别验证拒绝、取消、设备中途离线、同一请求并发重试，以及两次独立发送相同文件时各自的会话归属。确认 A 没有打开本机 AgentOS 设备选择器。再用两端 Fenn 回归原有的应用发现和应用内接收。请给出实现的 Gateway 版本、所需授权和这两条路径的验证结果，方便客户端联调。
