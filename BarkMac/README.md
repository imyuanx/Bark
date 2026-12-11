# Bark Mac

原生 macOS 菜单栏应用，和 iOS / watchOS 工程分开。无签名构建没有 Push entitlement，不能向 APNs 要 token。

English summary: this is an AppKit + SwiftUI menu-bar app. It does not change the iOS or watch targets. Messages are their own window. Settings is a second window, opened from the menu bar or Command-comma, with text tabs 通知, 服务器, and 设置 in a capsule at the top. A left click on the menu-bar icon opens messages. A right click opens 打开消息, 设置…, and 退出. Closing the last window leaves the app in the menu bar. The Dock icon stays visible until that switch is turned off, and only while the menu-bar icon is installed. A WidgetKit extension shows the same local list. When notifications are already allowed and the saved server is exactly bark.yuanx.me, a signed build requests an APNs token and POSTs /register with device_type=macos. Other servers, including api.day.app, are not registered. The old registration switches stay default-off and are not shown. The menu-bar icon keeps the Bark mark's proportions at about 26×9 points.

## 首版有什么

- 菜单栏图标一直在，按标记原来的宽高比，大约 26×9 点，不用红色方标。菜单只有一行状态、打开窗口、复制推送链接和退出。
- 复制推送链接只有在本应用自己的 key 非空、并且地址可用时才可点。菜单标题里不放 key。
- 关闭最后一扇窗口后继续留在菜单栏。窗口里没有这个开关。
- Dock 图标默认显示。设置页的「在 Dock 中显示」关掉后立刻隐藏，重新打开还记得。菜单栏图标若没有创建出来，仍会把 Dock 图标留在可见状态。
- macOS 13 起，设置页可以「登录时打开」。默认不打开。系统若要求批准，同一页会写「请到系统设置里允许登录时打开」。
- 服务器地址保存在本机 `UserDefaults`。保存 `bark.yuanx.me` 且通知已允许时，会接着要 token 并注册。其它地址保存后不注册。还没有本机密钥时写「还没有设备密钥」。官方地址可以保存，界面会写明这台 Mac 不会向它注册。
- 消息是单独的窗口，点一条就在列表里展开。设置是另一扇窗口，顶部是文字胶囊：通知、服务器、设置。菜单栏图标左键打开消息，右键才出菜单。没有高级页。点一条带 http 或 https 链接的通知会打开那个链接。

## 收到的通知

窗口的第一页是「消息」。每一行显示标题和时间，有正文或分组时一并显示。载荷里的 `group` 才算分组。新的在上面。还没有通知时只写「还没有消息」。

点一行可以看完整正文，也可以复制，或打开 http / https 链接。右键一行可以删除。右键里的「清除全部」会先询问。删除和清除都在消息页上。

记录写在本机 `~/Library/Application Support/BarkMac/received-notifications.json`，重新打开还在。写入来自三处：应用正在运行时的远程通知回调、用户点开通知、以及回到前台时通知中心里还在的通知。静默推送没有可见文字，不进列表。同一条通知从两个回调进来只留一行。这里不向服务器拉历史，也不解密。列表有内容不表示服务端投递已经成功。

## 小组件

通知中心可以加「消息」小组件，有小、中、大三种。小的显示最新一条，中的最多三条，大的最多六条。每条有标题、正文、时间和分组（载荷里有 `group` 时）。没有消息时写「还没有消息」。点小组件会打开 Bark Mac 的消息页（`barkmac://messages`）。

小组件读的是本机同一份列表，不向服务器要历史。应用和扩展都看 Info.plist 里的 `BarkMacAppGroup`。没有 App Group entitlement 时，`containerURL` 为空，应用仍把文件写在 `~/Library/Application Support/BarkMac/received-notifications.json`，小组件读不到那份文件，所以只会显示空状态。签上 App Group 之后，两边改用共享容器，并会把旧文件复制进去一次。

## 首版没有什么

- 只有已允许通知、并且保存的服务器是 `bark.yuanx.me` 时，才会向 APNs 要 token，并用 POST `/register` 发送 `device_type=macos`。其它地址不会自动注册。
- 官方 `api.day.app` 可以保存，但不会注册。不读取、不迁移 iOS 的 key。
- 不读取、不迁移 iOS 的 key。没有本机 Mac key 时，注册请求不带 `key`。响应里的 key 如果和已知旧 key 相同，不会写入。
- 消息列表只保存本机实际拿到的通知，不向服务器要历史。应用没在运行、通知又已经从通知中心划掉时，补不回来。
- 没有安装 Notification Service Extension，因此不能承诺系统会在展示前解密，也不能承诺应用退出后仍能写入历史。
- 没有自定义通知声音、30 秒来电铃声、通信通知头像、关键通知。
- 这个仓库不改 bark-server。`bark.yuanx.me` 已在服务端接受 `device_type=macos`，并只把这类设备送到 Mac APNs（topic `me.yuanx.BarkMac`）。客户端不向官方 topic 注册。

## 四个阶段

这四件事仍在代码里分开。窗口和菜单都不逐条列出。前一件成功不会把后一件标成完成。

1. 系统通知权限：`UNUserNotificationCenter` 的授权。只表示本机能不能显示通知。
2. APNs token：`NSApplication.registerForRemoteNotifications` 的回调。只有已允许通知且服务器是 `bark.yuanx.me` 时才调用。token 不显示在菜单里。
3. 后端注册：对该服务器 POST `/register`，JSON 里是 `device_token`、`device_type=macos`，没有本机 key 时不带 `device_key`。其它地址不发送。官方主机 `api.day.app` 即使开关打开也会拒绝。
4. 服务端投递：这个客户端观察不到服务器是否发出。状态保持“未观察”，不能标成已送达。消息列表只是本机看到的通知，不会改这个状态。

## 通知扩展的 SDK 结论

[UNNotificationServiceExtension](https://developer.apple.com/documentation/usernotifications/unnotificationserviceextension) 的可用性写明 macOS 10.14+。同一页写明系统只在通知会显示 alert，且 `aps.mutable-content` 为 `1` 时调用 `didReceive`。这是符号文档，不是另一篇 iOS 操作指南。

[Registering your app with APNs](https://developer.apple.com/documentation/usernotifications/registering-your-app-with-apns) 写明 macOS 使用 `NSApplication.registerForRemoteNotifications()`，并在回调里拿 token。Push capability 在 macOS 上加入的是 APS Environment (macOS) entitlement。

`BarkMac/App/MacNotificationSDKProbe.swift` 在原生 macOS target 里子类化这个扩展类，用来让无签名编译证明 SDK 接受它。它不是已安装的 appex。编译成功只证明类存在，不证明系统会启动扩展，也不证明能解密或归档。

## 自建服务器

`https://bark.yuanx.me` 已接受 `device_type=macos`。没有 `device_key` 时服务端发一把新 key。有本机 Mac key 时只更新这一把。topic 是 `me.yuanx.BarkMac`。推送 URL 仍是 `/{key}/{title}/{body}`。HTTP 注册成功只表示拿到了 key，不表示已经投递过一条通知。

注册成功后，服务器页的「推送链接」会显示 `https://bark.yuanx.me/` 加上这把新 key，并可以复制。还在要 token 时，同一位置仍是「还没有设备密钥」，下面写「正在获取推送链接」。失败则写「没能拿到推送链接」。

## 还不能当成已经会响的通知

符号文档把扩展类标成 macOS 可用，但本构建没有安装 appex，也没有收到过一条远程通知。静默通知、只有声音或角标的通知，按同一页的说明不会进入扩展。加密、自定义声音和通信通知头像仍然不做。

声音和通信通知的限制：

- [`UNNotificationSound`](https://developer.apple.com/documentation/usernotifications/unnotificationsound) 在 macOS 10.14+ 可用。自定义声音要已经在设备上，格式是 Linear PCM、MA4、µLaw 或 aLaw，封装为 aiff、wav 或 caf，短于 30 秒，否则改播默认音。查找位置是当前可执行文件的主 bundle，或应用容器 / App Group 容器的 `Library/Sounds`。iOS 那套扩展里临时下载再播放，依赖扩展真的被调用。
- [Implementing communication notifications](https://developer.apple.com/documentation/usernotifications/implementing-communication-notifications) 要求打开 Communication Notifications 能力，并在收到通知的路径里（文档示例是 NSE）用 intent 更新内容。首版不打开这项能力，也不做每条通知的自定义头像。

## 构建

在一台有 Xcode 的 Mac 上，从仓库根目录：

```bash
bash BarkMac/scripts/unsigned-build.sh
```

脚本会先跑 `swift test --package-path BarkMac`，再用 `xcodebuild -project BarkMac/BarkMac.xcodeproj -scheme BarkMac -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build`。也可以只打开 `BarkMac/BarkMac.xcodeproj`。不要用 `Bark.xcworkspace` 编这个应用，那个工作区仍是 iOS。

GitHub Actions 工作流 `.github/workflows/macos-unsigned.yml` 在改到 `BarkMac/**` 的 pull request 上跑同一脚本。它只申请 `contents: read`，不使用 secrets，不调用 fastlane，不跑 TestFlight。

这个脚本验证的是逻辑测试和编译。它不启动应用，也不等于真机或 APNs 测试。Linux 上的阅读或静态检查同样不是 Mac 构建。

较新的 macOS 可能拒绝直接打开完全没有签名的 app。本地可以用 `codesign --force --deep --sign -` 对编出来的 `BarkMac.app` 做 ad-hoc 签名。那不是 Apple Developer 签名，没有 Push 能力，也不能当成已经能收推送。

## 签名

未签名配置在 `BarkMac/Signing/Unsigned.xcconfig`，bundle id 仍是 `local.barkmac.unsigned`。占位符是 `YOUR_TEAM_ID` 和 `REPLACE_WITH_YOUR_MAC_BUNDLE_ID`。真实 Team ID 只放在 gitignore 的 `Local.xcconfig` 里，不提交。

候选 bundle id 是 `me.yuanx.BarkMac`。它还没有在 Apple 注册，本仓库也没有向 Apple 查过它是否已经存在。写入门户之前必须先查重。无签名产物不用这个 id。

```bash
bash BarkMac/scripts/unsigned-build.sh
```

脚本编出 `BarkMac/build/BarkMac-unsigned-local.barkmac.unsigned.zip`，里面有 `UNSIGNED.txt`。CI 上传同名 artifact。没有凭据。

`xcodebuild` 只有带 `-allowProvisioningUpdates` 时才会向 Apple 创建或更新 App ID、描述文件和证书。`signed-build.sh` 不传这个参数，也不传 `-allowProvisioningDeviceRegistration`，并且在 `BARK_MAC_ALLOW_SIGNING=1` 之前直接拒绝。Xcode 图形界面如果打开 Automatically manage signing 且已经登录账号，构建时仍可能注册 bundle id。示例配置因此使用 Manual，并且 `CODE_SIGNING_ALLOWED = NO`。

本地签名最少需要：你自己的 10 位 Team ID，以及查重之后的新 bundle id。证书留在本机钥匙串。不要提供密码或私钥。

小组件还要另外登记。现有的 Push 描述文件只覆盖主应用的推送，不包含小组件的 App ID，也不包含 App Group。需要：

- 主应用 App ID，候选 `me.yuanx.BarkMac`，保留 Push。
- 小组件 App ID 跟着主应用：主应用是 `me.yuanx.BarkMac` 时，小组件是 `me.yuanx.BarkMac.Widget`。无签名构建的主应用是 `local.barkmac.unsigned`，小组件就是 `local.barkmac.unsigned.Widget`。通知扩展的 id 用 `BARK_MAC_NSE_BUNDLE_ID`，可以单独改。
- 两边都打开 App Groups。Developer ID（不经过 Mac App Store）的 entitlement 字符串必须带 Team ID 前缀，示例在 `BarkMac/Signing/AppGroup.entitlements.example`：`$(TeamIdentifierPrefix)group.me.yuanx.BarkMac`。
- `Local.xcconfig` 里把 `BARK_MAC_APP_GROUP` 设成和 entitlement 完全相同的字符串，并把 `BARK_MAC_WIDGET_BUNDLE_ID` 设成查重后的小组件 bundle id。真实 Team ID 仍只放在这个 gitignore 文件里。
- 小组件自己的描述文件或签名身份，和主应用同一个 Team。Push 描述文件不能拿来签扩展。

没有这些之前，无签名构建可以编出扩展，但不能当成小组件已经能在真机上读到历史。

通知服务扩展用来在横幅出现前解密，并给自定义提示音一个系统能找到的位置。它同样要单独的 App ID，候选 `me.yuanx.BarkMac.NotificationService`，无签名构建用 `local.barkmac.unsigned.notification`。它要和主应用、小组件同一个 App Group，这样才读得到 `shared-settings.json` 和 `Library/Sounds`。现有的 Push 描述文件不包含这个 App ID，也不包含 App Group。扩展自己不需要 Push entitlement。macOS 10.14 起有 `UNNotificationServiceExtension`，系统只在通知会显示并且 `aps.mutable-content` 为 1 时调用它。没有签上这个扩展时，Bark Mac 正在运行仍会把密文解密后写入消息列表。`willPresent` 不能改横幅的标题或正文，所以横幅仍是 APNs 原来的内容，密文不会在横幅里变成明文。应用没在运行、扩展又没装上时，横幅同样不解，消息列表也要等下次还能看到这条通知时才补上。自定义提示音在应用运行时由应用自己播放，这时不再同时让系统再播一声。扩展没装上时，系统不会播放导入的提示音。内置提示音是官方 Bark 的 32 个 caf，文件名不变，放在应用包里。在设置里点播放会试听。推送里的 `sound` 若同名，系统用包里的文件。

GitHub Run Id 是官方 iOS 打包信息，这个 Mac 工程没有那一项。关于里显示的是版本号。

## 回滚

删掉分支，或不要合并这个 PR。变更都在 `BarkMac/`、`.github/workflows/macos-unsigned.yml`、`.gitignore`，以及 README 里指向这里的一小段。iOS / watch 的 target、平台、bundle id、签名、Info.plist、fastlane 和原来的 Tests / TestFlight / 文档部署工作流都没有改。

已经装在手机或 Mac 上的现有 Bark 不会被这个工程覆盖：bundle id 不同，这个构建也不会去安装或退出别的应用。

## 测试记录

`72f1a46` 的 `macos-15-intel` 无签名编译和 13 个逻辑测试已经通过，见 PR。打包步骤加入后，以新的 `macOS unsigned` 运行结果为准。没有在 Mac 上打开过界面，也没有发过注册或推送。Linux 上的检查不是 Mac 构建。
