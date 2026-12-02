# AppTemple · 原生 iOS 通用脚手架

AppTemple 是面向公司客户项目的原生 iOS 模板。新项目可以复用页面骨架、表单、用户中心和消息流程，再替换品牌、业务数据和服务端实现。首版使用 Swift、SwiftUI 和 Apple 系统框架，最低支持 iOS 17。

## 产品范围

| 模块 | 首版交付范围 |
| --- | --- |
| 首页 Dashboard | 综合指标、业务记录和常用入口，复用表单弹框新增记录 |
| 底栏与用户中心 | 在代码里配置标签和用户中心选项，提供资料编辑、头像上传、手机与邮箱绑定、密码修改、语言切换和地址管理等内置入口 |
| 配色 | 通过 Swift 配置全局色板、顶部导航栏、底栏和单页覆盖，支持浅色与深色 |
| 表单弹框 | 统一的弹出表单容器，支持输入校验、取消、提交状态与错误反馈 |
| 图文列表 | 垂直图文列表和手动横向卡片轮播，支持进入详情 |
| 内容详情 | 按顺序组合文字、图片、柱状图和折线图，沿用页面配色 |
| 消息中心 | 浏览用户、系统和客服会话，查看未读状态，回复用户或客服，领取系统奖励 |
| 多媒体与客服 | 发送图片、语音和视频，在会话中查看或播放附件，从消息中心或用户中心进入客服 |
| 主屏幕小组件 | 小号和中号概览，展示未读、待领奖励和记录数量，点击进入 App 对应页面 |
| 多尺寸布局 | iPhone 和 iPad 通用目标，首页、发现、会话和详情按窗口空间适配 |
| 内购与订阅 | StoreKit 2 自动续期订阅、一次性永久解锁、购买恢复与权益校验 |
| 后端账号 | Apple 登录、Google 登录、邮箱登录与注册。未登录时先打开登录页 |

## 运行与演示

1. 用 Xcode 26.2 打开 `AppTemple.xcodeproj`，选择 `AppTemple` scheme 和 iOS 模拟器，点击 Run。
2. 在「首页」新增一条记录，在「发现」滑动卡片和图文列表，在「我的」编辑资料或新增地址。
3. 绑定演示手机号或邮箱时，应用会显示固定验证码 `123456`。更改密码时，初始演示密码为 `Demo123456`，更改后的演示密码保存在本机钥匙串。
4. 在「消息」打开用户会话或客服会话，发送文字或附件，再通过会话菜单模拟收到消息。模拟回复会附上该会话最近发出的附件。可从相册选取照片或视频，从文件导入媒体，或授权麦克风后录音。
5. 打开系统会话领取奖励，返回首页检查未读与奖励数量。首次启动使用示例数据，之后资料、记录、地址和消息均保存在 App 的本地数据目录。
6. 运行 App 一次后，长按 iPhone 主屏幕，选择「编辑」和「添加小组件」，搜索 AppTemple，选择「概览」并添加。
7. 在「我的」打开「编辑个人资料」，点击弹框内的头像，从相册选图并预览后保存。在「发现」打开「仪表盘」卡片可查看图文和示例图表。
8. 在「我的 → 内购与订阅」试用月订阅、年订阅和一次性永久解锁。`AppTemple` scheme 的 Run 使用本地 StoreKit 测试商品。

短信和邮件验证码、密码验证、消息收发、客服及奖励都走本地演示数据源。设备之间的实时收发、客服后台及线上奖励发放，需要客户项目提供服务端。演示请使用测试资料。

## 如何复用

| 路径 | 用途 |
| --- | --- |
| `AppTemple/App` | 项目预设、底栏和用户中心配置、应用入口与导航 |
| `AppTemple/Core` | 数据模型、数据接口、单机及演示存储、统一网络层和附件处理 |
| `AppTemple/Shared` | 可复用的表单、弹框、滚动容器、列表和图文组件 |
| `AppTemple/Features` | 首页、图文列表、消息中心和用户中心 |
| `AppTemple/Resources` | 应用资源和中英文界面文案 |
| `Configuration/AppTempleDemo.storekit` | Xcode 本地内购测试商品 |

新客户项目从 `AppConfiguration.current` 选择预设，按下文的小组件配置设置 Bundle ID 和签名。真实项目的表单字段、Dashboard 指标和图文内容可以在对应业务模块中调整。

数据接口通过 `load()` 读取初始数据，通过 `perform(_:)` 提交操作，通过 `updates()` 推送会话等状态的更新。三个入口使用同一版本序列的全量 `AppSnapshot`，以递增的 `revision` 防止较晚到达的旧响应覆盖新状态。`mediaURL(for:)` 返回系统播放器可读取的文件 URL。

### 项目预设、底栏与用户中心

在 `AppTemple/App/AppConfiguration.swift` 修改 `current`，重新构建 App 后生效。

| 预设 | 数据与默认入口 |
| --- | --- |
| `.offline` | 空白本地资料和记录，数据保存在独立的本地目录。底栏为首页、发现、我的，用户中心默认提供资料和语言，可按项目加入本地收货地址 |
| `.backend(baseURL:)` | 无有效会话时先打开登录页。登录后使用统一 HTTP 数据源，提供首页、发现、消息、个人资料及退出登录 |
| `.demo` | 仓库默认预设，使用单独的本地示例数据演示各模块 |

`tabs` 和 `profileSections` 按数组顺序展示。底栏保留所需的内置项，传入 `title` 和 `icon` 修改名称和图标，或用 `AppTab.page` 接入任意 SwiftUI 页面。首项是启动页，空数组会以独立首页启动。

用户中心在各分组的 `items` 中保留所需的入口。移除 `.password()` 即隐藏密码，移除 `.addresses()` 也会隐藏首页的地址卡片。内置选项可传入 `title` 和 `icon`，新页面使用 `ProfileItem.page`，自定义按钮或开关可用 `ProfileItem.row`。同一列表中的自定义 ID 应保持稳定且唯一。

```swift
static let current: Self = {
    var project = Self.offline
    project.tabs = [
        .dashboard(title: "Workspace", icon: "house"),
        .page(id: "tools", title: "Tools", icon: "wrench") {
            Text("My tools").navigationTitle("Tools")
        },
        .profile(title: "Settings")
    ]
    project.profileSections.append(
        ProfileSection(id: "information", title: "Information", items: [
            .addresses(title: "Delivery addresses"),
            .page(id: "about", title: "About", icon: "info.circle") {
                Text("AppTemple").navigationTitle("About")
            }
        ])
    )
    return project
}()
```

启用后端时，将初始预设换成 `Self.backend(baseURL:)`，再按同样方式调整两个数组。新增文案可在 App 的中英文资源中维护。

### 本地版与后端版

- 本地交付在 `AppConfiguration.current` 选择 `.offline`。启动直接显示首页，由本地仓库保存资料、记录和媒体，用户中心仅展示配置中的本地选项。仓库默认的 `.demo` 是独立的本地演示预设，可展示模板各模块。
- 后端交付选择 `.backend(baseURL: URL(string: "https://api.example.com")!)`，替换为客户接口域名。完成登录才会创建远端业务仓库，业务读写使用 Bearer 会话，后端数据不会写入本地业务仓库。后端会话按 Bundle ID 与服务地址存入设备钥匙串，到期、收到业务 HTTP 401 或退出后返回登录页。退出和失效会清除当前账号的页面状态和小组件共享快照。
- 同一项目并行交付时，给两版分别设置 `APP_TEMPLE_BUNDLE_ID`、`APP_TEMPLE_URL_SCHEME`，并为各自的 App 与 Widget 配置对应的 App Group。后端版将 `APP_TEMPLE_ENTITLEMENTS` 指向 `Configuration/AppTempleBackend.entitlements`，同时为客户的 App ID 和签名配置启用 Sign in with Apple。 [Apple 登录配置](https://developer.apple.com/sign-in-with-apple/get-started/)
- 支持创建账号的客户项目提交 App Store 前，需要在 App 内提供账号删除入口。模板的账号注销功能仍在待审核范围内。 [Apple 账号删除要求](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion/)

### 全局与页面配色

在 `AppConfiguration.current` 配置 `project.theme`，重新构建 App 后生效。各项目预设使用相同的配色接口，默认背景和文字颜色跟随系统外观。

| 配置 | 用途 |
| --- | --- |
| `theme.palette` | 全局主色、页面背景、卡片及列表表面、正文和次要文字、状态色、首页渐变及顶部导航栏 |
| `theme.tabBar` | 底栏背景及可选的栏内浅色或深色外观，iOS 26 的配置色用于原生悬浮底栏背后的区域 |
| `theme.pages[.dashboard]` 等 | 覆盖指定页面的色值，其余字段继续使用全局色板 |
| `theme.pages[.recordForm]` 等 | 覆盖指定弹框的色值，其余字段继承打开它的页面 |

示例可放在 `current` 的配置闭包中，位于 `return project` 之前。

```swift
project.theme.palette.accent = AppPalette.adaptive(light: 0x3155A6, dark: 0x8EA9FF)
project.theme.palette.background = AppPalette.adaptive(light: 0xF6F8FC, dark: 0x161D29)
project.theme.palette.surface = AppPalette.adaptive(light: 0xFFFFFF, dark: 0x222C3D)
project.theme.tabBar = AppBarAppearance(
    background: AppPalette.adaptive(light: 0xEDF1FA, dark: 0x1B2332)
)
project.theme.pages[.dashboard] = { palette in
    palette.headerStart = AppPalette.rgb(0x263F79)
    palette.headerEnd = AppPalette.rgb(0x4A6397)
}
project.theme.pages[.recordForm] = { palette in
    palette.accent = AppPalette.adaptive(light: 0x277355, dark: 0x79CBA8)
}
```

`AppTheme.swift` 列出了内置页面 ID 和配色字段。自定义标签使用 `.custom("标签的 ID")` 配色，其他新增页面可在导航入口套用 `.appPageTheme(.custom("页面的 ID"))`。在自定义 SwiftUI 组件中通过 `@Environment(\.appPalette)` 读取当前色板。

### 共享组件

| 组件 | 接入方式 | 当前使用位置 |
| --- | --- | --- |
| `FormSheet` | 传入字段、是否可提交和异步保存操作，组件统一处理保存状态、错误和关闭 | 首页新建记录、资料、绑定、密码和地址 |
| `AppSheet` | 传入标题、内容和工具栏操作 | 表单、录音和附件预览 |
| `ScrollPanel` | 指定滚动方向、边距和滚动条可见性 | 首页、发现及图文详情 |
| `ItemList` | 传入数据、行内容和空状态，保留原生列表行为 | 消息中心、收货地址 |
| `CardCarousel` | 传入带稳定 ID 的数据和卡片视图，可设置卡片宽度、间距和边距，松手后对齐卡片 | 发现页精选卡片 |
| `ContentCard`、`ContentRow` | 提供图文模型，图片可来自应用资源 | 发现页轮播和图文列表 |
| `ContentDetailPage` | 传入标题、摘要及有序内容块，图片可来自应用资源或媒体接口，图表接收业务数据 | 发现页详情 |

### 头像与内容详情

在用户中心打开「编辑个人资料」，点击弹框内的头像即可从相册选图并预览，也可以移除当前头像。头像、昵称和简介共用「保存」和「取消」。头像会缩小为最长边不超过 768 像素的 JPEG。单机及演示模式保存在各自的本地媒体目录，后端模式通过统一 API 上传和读取。文字已保存而头像更新失败时，弹框保留草稿，重试会提交待保存的变更。可用 `.details(allowsAvatarEditing: false)` 将头像设为只读，使用 `theme.pages[.avatarForm]` 调整弹框内头像区域的配色。

详情页由 `ContentDetailPage` 渲染，按 `blocks` 数组顺序展示内容。可使用 `.text`、`.image` 和 `.chart`，也可用 `.illustration` 复用图文列表的插图。图片可使用 `.asset` 或 `.attachment`，图表支持 `.bar` 和 `.line`。

```swift
let detail = ContentDetail(
    title: Text("Weekly summary"),
    blocks: [
        .init(id: "intro", content: .text(body: Text("Activity across two days."))),
        .init(id: "cover", content: .image(.init(
            source: .asset("summary-cover"),
            description: Text("Summary cover")
        ))),
        .init(id: "trend", content: .chart(.init(
            title: Text("Records created"),
            style: .line,
            points: [
                .init(id: "day-1", label: "1", value: 3),
                .init(id: "day-2", label: "2", value: 7)
            ]
        )))
    ]
)
ContentDetailPage(detail: detail).appPageTheme(.galleryDetail)
```

将 `summary-cover` 替换为项目的图片资源名。接入后端数据时，可以用 `Text(verbatim:)` 传入文字、用媒体元数据构造 `.attachment`，并将业务数值映射为图表数据点。

### 内购商品与订阅

在 `AppTemple/App/PurchaseCatalog.swift` 集中维护商品 ID、类型、展示顺序、上架状态和对应的业务权益。`.subscription` 对应自动续期订阅，`.oneTime` 对应不可消耗型一次购买。一个权益可由多个商品授予，例如月订阅和年订阅共用同一个会员权益。商品名称、描述、币种、价格和订阅周期由 StoreKit 提供。

只有演示预设默认显示内购入口。单机或后端项目可在 `AppConfiguration.current` 配置闭包中选用自己的商品并添加入口，例如：

```swift
var project = Self.offline
project.purchaseCatalog = PurchaseCatalog(
    products: [
        .init(id: "com.client.app.premium.monthly", kind: .subscription, entitlement: .premium),
        .init(id: "com.client.app.permanent", kind: .oneTime, entitlement: .permanentUnlock)
    ],
    privacyPolicyURL: URL(string: "https://example.com/privacy")
)
project.profileSections.append(ProfileSection(id: "purchases", items: [.purchases()]))
return project
```

- 业务页面通过 `@Environment(PurchaseStore.self)` 读取 `hasEntitlement(.premium)` 或自定义的 `PurchaseEntitlement`。权益以 StoreKit 已验证的当前交易为准，订阅到期、退款或撤销后更新。
- 将 `isListed` 设为 `false` 可从购买页隐藏旧商品，同时继续识别已购买用户的权益。设置 `.disabled` 可关闭整个商品目录。
- `Configuration/AppTempleDemo.storekit` 提供本地测试交易。新增或更换测试商品时，让文件中的 ID 和类型与 Swift 配置对应。用 Xcode 的 **Debug → StoreKit → Manage Transactions** 可检查或重置测试交易。 [Apple 本地 StoreKit 测试](https://developer.apple.com/documentation/xcode/setting-up-storekit-testing-in-xcode)
- 上线时在客户项目的 App Store Connect 配置相同的商品 ID、订阅组、价格及本地化，并填入客户的隐私政策和适用的使用条款。连接 Apple 沙盒时将 Run 的 **StoreKit Configuration** 设为 **None**。需要跨平台账号授权的项目由服务端维护账号权益，业务接口继续集中在 `AppAPI`。 [Apple 内购配置](https://developer.apple.com/help/app-store-connect/configure-in-app-purchase-settings/overview-for-configuring-in-app-purchases) · [Apple 订阅说明](https://developer.apple.com/app-store/subscriptions/)

### 后端接口

对接客户服务时，在 `AppConfiguration.current` 使用 `.backend(baseURL:)`，传入客户项目的 HTTPS 基础地址。认证和业务请求沿用 `AppAPI` 与 `APIClient`，业务页面仍通过 `AppStore` 调用 `AppRepository`。HTTP 环回地址仅供 Debug 测试使用。

| 文件 | 职责 |
| --- | --- |
| `AppTemple/Core/Networking/AppAPI.swift` | 统一定义路由、HTTP 方法和请求参数 |
| `AppTemple/Core/Networking/APIClient.swift` | 统一处理请求、Bearer 令牌、JSON、文件传输和错误映射 |
| `AppTemple/Core/Networking/RemoteRepository.swift` | 将用户资料、地址、记录、奖励、会话和媒体操作转发到 API |

模板当前采用以下接口约定，客户服务的实际路由和字段可集中调整。

- `POST /v1/auth/email/login` 接收 `email`、`password`。`POST /v1/auth/email/register` 另接收 `nickname`，返回 `{"session": {...}}` 或 `{"requiresEmailVerification": true}`。后一种由服务端发验证邮件，客户端提示完成验证后再登录。已注册的邮箱可返回 409 及 `{"code":"emailInUse"}`。
- 登录成功返回 `{"accessToken":"...","expiresAt":"2030-01-01T12:00:00Z"}`。`DELETE /v1/auth/session` 使用当前 Bearer 令牌并撤销相应会话，成功返回 2xx。业务 401 表示会话无效，业务权限不足使用 403。
- `POST /v1/auth/apple` 接收 `identityToken`、`authorizationCode`、`nonce` 及可选姓名。服务端验证签名、签发者、受众、时效和 SHA-256 十六进制 nonce，按 Apple 的稳定用户标识识别账号，并在服务端交换授权码。 [Apple 授权凭证](https://developer.apple.com/documentation/authenticationservices/asauthorizationappleidcredential)
- `GET /v1/auth/google/start` 在系统浏览器开启 Google OAuth，接收 `state`、`code_challenge`、`code_challenge_method=S256` 和 `redirect_uri`。客户后端使用 Google Web OAuth 客户端及已登记的 HTTPS 回调处理 Google 授权并验证返回结果，将自有的短时一次性 `code` 与原始 `state` 送回预先登记的 `<APP_TEMPLE_URL_SCHEME>://auth/google`。`POST /v1/auth/google/exchange` 接收 `code`、`codeVerifier`、`redirectURI`，后端校验 PKCE、回调地址及一次性消费后生成 App 会话。Google 密钥和令牌留在服务端。 [Google 服务端 OAuth](https://developers.google.com/identity/protocols/oauth2/web-server)
- `GET /v1/app/snapshot` 及成功的业务写操作返回 JSON `{ "revision": 1, "data": { "profile": { "nickname": "Alex", "bio": "", "language": "en" }, "addresses": [], "records": [], "threads": [] } }`。业务有新状态时递增 `revision`，日期使用 ISO 8601。
- `POST /v1/account/verification-codes` 接收 `channel` 和 `value`，成功时返回 2xx，由服务端发送验证码。业务校验失败可返回 422 及 `{ "code": "invalidCode" }` 等错误码。
- `POST /v1/threads/{id}/messages` 发送纯文本时使用 JSON。有附件时以一次 multipart 请求提交文字和文件。`GET /v1/media/{id}` 返回附件文件内容。
- `PUT /v1/profile/avatar` 接收 multipart 字段 `attachment` 中的 JPEG，`DELETE /v1/profile/avatar` 移除当前头像。两者返回更新后的快照。上传成功时 `profile.avatar` 包含 `id`、`kind: "image"` 和 `fileName`，更换头像分配新的媒体 ID。客户端从 `GET /v1/media/{id}` 获取图片。可省略头像字段或返回 `null`。
- 消息列表支持下拉请求最新快照。后端提供实时事件后，可在 `AppRepository.updates()` 接入事件流。

### 主屏幕小组件

- 小号显示未读消息和待领奖励数量，点击打开首页。中号增加记录数量，可点击对应指标进入消息、奖励或首页。
- 移除消息标签时，首页和小组件会省略消息及奖励指标，小号按 `smallFallbackMetrics` 展示记录。指向已移除标签的链接会打开首页或首个可用标签。
- 在 `WidgetShared/OverviewWidgetContent.swift` 修改标题、图标、点击去向，以及 `smallMetrics` 和 `mediumMetrics` 的成员与顺序。把 `smallMetrics` 改成 `[rewards, unread]` 即可将奖励排在未读之前。新增业务指标时保持唯一且稳定的 ID，在 `OverviewWidgetPublisher` 供值，新文案可在扩展的两个 `.lproj` 目录翻译。
- `AppTempleWidgets` 包含 WidgetKit 界面和时间线，`WidgetShared` 定义共享快照和路由。应用通过 `OverviewWidgetPublisher` 将计数和所选语言写入 App Group，并在快照变化时请求系统刷新。演示和后端数据源共用这条路径。
- 客户项目在 `Configuration/AppTemple.xcconfig` 调整 `APP_TEMPLE_BUNDLE_ID` 和 `APP_TEMPLE_URL_SCHEME`，可单独覆盖 `APP_TEMPLE_APP_GROUP`。扩展 Bundle ID 自动追加 `.widget`，App Group 默认由主 App Bundle ID 派生。
- 真机签名时在 Xcode 为 `AppTemple` 和 `AppTempleWidgets` 选择同一开发团队，并为两个标识启用同一个已注册的 App Group。

### Pro Max、iPad 与 iPhone Duo

- 主 App 和小组件均支持 iPhone 和 iPad。App 支持 iPhone 横竖屏及 iPad 四个方向，按内容可用空间布局。
- 首页在窄窗口纵向排列概览和记录，宽窗口并排。发现页在空间充足时增加列表列数，大字辅助功能尺寸回到单列。详情、表单和聊天正文使用最大可读宽度。
- 消息中心使用系统 `NavigationSplitView`，宽窗口并列显示列表和会话，窄窗口折叠为单列。会话选择和小组件跳转共用导航状态。
- 新页面可复用 `AdaptiveScrollPage`、`AdaptiveViewport.fitsColumns` 和 `centeredContent(maximumWidth:)`。内容以系统安全区和实际窗口宽高为准。
- iPhone Duo 的外屏、内屏及开合验收需要在 macOS Tahoe 26.6 或更新版本使用 Xcode 27.1，在 Device Hub 检查合上、半开、全开和旋转时的布局及会话连续性。使用 iOS 27.1 SDK 构建可利用完整内屏。本机的 macOS 15.8.3 和 Xcode 26.2 可用于 iPhone 与 iPad 验证。 [Apple Duo 适配指南](https://developer.apple.com/iphone-duo/prepare/) · [Xcode 27.1 要求](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_1-release-notes)

## 迭代进度

| 迭代 | 状态 | 范围及验收 |
| --- | --- | --- |
| 01 · 本地模板 | 已实现 | 首版功能可在本地演示，已完成模拟器构建与无签名 iPhone Release 构建 |
| 02 · 共享组件与后端接口 | 已实现 | 已接入共享 UI 和可切换的 HTTP 数据源，客户端 API 契约待与客户服务确认 |
| 03 · 主屏幕小组件 | 已实现 | 已嵌入 WidgetKit 扩展，提供概览、共享快照及页面跳转 |
| 04 · 项目预设与导航配置 | 已实现 | 底栏和用户中心由 Swift 配置，提供单机、后端及演示预设 |
| 05 · 全局与页面配色 | 已实现 | 全局色板与单页覆盖由 Swift 配置，内置页面和共享组件已接入 |
| 06 · 头像与内容详情 | 已实现 | 用户中心支持预览和更换头像，详情可组合图文与原生图表 |
| 07 · 多尺寸布局 | 已实现 | Pro Max、iPad Pro 和 iPad mini 模拟器验收通过，Duo 开合待目标环境验收 |
| 08 · 内购商品与订阅 | 已实现 | 商品集中配置，本地购买、恢复和权益变化通过验收，正式商品待客户项目配置 |
| 09 · 资料弹框整合 | 已实现 | 头像、昵称和简介共用编辑弹框，已验证保存、取消和上传失败重试 |
| 10 · 后端账号与本地版分离 | 已实现 | 模拟器验证邮箱流程、Google 回调、会话切换及本地隔离，正式平台授权待联调 |
| 客户项目接入 | 待项目输入 | 由客户项目提供身份、验证码、消息、客服、媒体和奖励的接口与配置 |

在 iPhone 17 模拟器（iOS 26.3）验证了新建记录、横竖图文列表、资料编辑、地址保存、手机和邮箱绑定、密码修改、回复消息、领取奖励、客服入口，以及重启后保留资料、语言和密码。也验证了从系统相册发送图片和视频、打开附件预览，以及模拟接收图片。真机录音和签名安装待设备验收。

第 02 轮通过模拟器构建和无签名 iPhone Release 构建，并在模拟器回归表单、弹框、地址空状态、收件箱和轮播滑动。网络层通过模拟响应和本机 HTTP 测试服务验证路由、令牌、JSON、错误映射、附件上传下载及缓存。

第 03 轮通过模拟器构建和无签名 iPhone Release 构建。在 iPhone 17 模拟器的小组件库确认小号和中号，添加了中号，并验证 App Group 指标同步和三个跳转路由。

第 04 轮通过无签名 iPhone Release 构建，并在 iPhone 17 模拟器验证自定义标签、用户中心选项、单机重启后的记录、移除标签后的跳转回退及小组件记录同步。后端预设连接本机测试服务，验证了配置地址和 Bearer 令牌。

第 05 轮通过无签名 iPhone Release 构建。在 iPhone 17 模拟器比对浅色与深色截图，验证全局背景和卡片、页面和自定义标签覆盖、表单继承、导航栏及底栏背景。

第 06 轮通过模拟器构建和无签名 iPhone Release 构建。在 iPhone 17 模拟器验证了头像和资料各自的点按入口、照片预览和取消、替换后的重启恢复，以及详情中的资源图片、段落和两种图表。后端头像上传、读取及移除已通过本机测试服务核验。

第 07 轮通过无签名 iOS Release 构建，主 App 和小组件均包含 iPhone 与 iPad 设备族。在 iPhone 17 Pro Max、13 英寸 iPad Pro（M5）和 iPad mini（A17 Pro）的 iOS 26.3 模拟器上验证横竖屏布局、图表、资料头像入口、会话选择和小组件消息跳转。iPhone 17 模拟器另验证了自定义底栏的浅色与深色配色，以及旋转后保留表单草稿。Duo 内屏和开合待 Xcode 27.1 环境验收。

第 08 轮通过模拟器和无签名 iOS Release 构建。iPhone 17 Pro Max（iOS 26.1）的本地 StoreKit 测试验证了三个商品的展示、月订阅和一次购买、重启与恢复购买、订阅到期及退款。待批准的商品只在批准后获得权益。iOS 26.3 命令行测试无法加载 StoreKit 测试配置，本轮本地交易验收在 iOS 26.1 完成。

第 09 轮通过模拟器和无签名 iOS Release 构建。iPhone 17 模拟器验证了弹框内点按头像、选图预览、取消草稿、资料与头像保存、重启恢复、换图和只读配置。本机测试服务验证了头像上传失败后保留草稿、重试只上传头像，以及更新后的图片读取和移除。

第 10 轮通过模拟器和无签名 iOS Release 构建。iPhone 17 模拟器与本机测试服务验证了默认登录页、邮箱注册后的验证提示、邮箱登录、Bearer 业务读写、钥匙串会话恢复、退出登录及业务 401 后返回登录页。还验证了本地版无登录入口、重启保留本地记录且未发业务请求，以及 Google 的系统浏览器回调和 PKCE 交换。真实身份提供方和邮件投递待客户后端及签名环境验收。

详细的接续约定见 [AGENTS.md](AGENTS.md)。每次迭代更新本页的状态及验证结果。

## 待审核的补充项

| 候选功能 | 价值 |
| --- | --- |
| 邮箱找回密码 | 为已注册用户提供密码恢复 |
| APNs 推送、红点和通知偏好 | 支持 App 在后台时接收消息和业务通知 |
| 多品牌资源与主题预设 | 为客户成套替换标识、应用显示名称及预定义配色 |
| 隐私同意、账号注销及数据导出 | 便于按客户项目的数据保留和隐私要求接入 |
| 多环境配置与自动构建 | 便于复用开发、验收和生产环境的交付流程 |

每项候选功能经用户确认后，再加入迭代范围。
