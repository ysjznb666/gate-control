# 智行门闸 · 小区门闸控制程序

独立开发的小区门闸系统：微信小程序（住户开门）+ Node.js 后端（零依赖）+ 管理后台 + 门闸控制器适配层。
形态参照常见「注册到小区 → 手机登录 → 开门」流程，品牌、界面、代码均为自有，未对接任何第三方平台。

## 快速启动
```bash
cd server
node server.js          # 默认 http://localhost:3000，管理后台 http://localhost:3000/admin
```
演示模式：任意手机号 + 验证码 `123456` 登录；注册小区后自动获得示例小区（中柳林小区西院，可在后台改名/增删）全部闸口权限；开门走模拟设备（mock），控制台打印继电器吸合日志。
管理后台 Admin Key 默认 `CHANGE_ME_ADMIN_KEY`（config.json 里改）。

小程序：微信开发者工具导入 `miniprogram/` 目录，把 `app.js` 里 baseUrl 改为后端地址（真机需 HTTPS 域名并在小程序后台配置 request 合法域名）。

## 功能
- 小程序：手机号验证码登录 / 快捷登录占位、注册到小区（选小区+绑房屋）、首页大按钮开门（小区大门/西门/单元门切换）、动态开门二维码（30秒刷新）、访客邀请码、开门记录、我的（房屋绑定/家人管理占位）
- 后端 API：发码/登录、小区与门闸列表、用户-房屋-门闸权限校验、远程开门、动态码 HMAC 签名+过期+一次性防重放、访客码创建/校验（限次限时）、开门记录；数据存 `server/data.json`
- 管理后台：设备管理（新增门闸）、用户授权、开门记录查看、手动开门
- 安全：开门前校验用户对该门闸权限；动态码短过期+nonce 一次性；访客码限时限次；接口限流（IP 120次/分钟、发码 1次/分钟/号）；全部开门操作留日志

## 接真实硬件
开门指令统一走 `server/adapter.js` 的 `openGate()`，失败自动重试3次并记录。
1. **道闸/门禁控制器（继电器干接点）**：绝大多数道闸主板、门禁电源都有「开门信号」干接点端子。加一块带继电器的联网控制器（4G/WiFi/网口），继电器 COM/NO 接到道闸的开门端子，吸合1秒即抬杆/开锁。
2. **HTTP 继电器/4G 控制器**：在 `server/config.json` 把 `deviceMode` 改为 `http`，在 `httpDevices` 按 gateId 填控制器地址与密钥；服务端以 POST + HMAC 签名头（X-Timestamp/X-Sign）调用，控制器验签后吸合继电器。
3. **MQTT（可扩展）**：在 adapter.js 增加 mqtt 分支（`npm i mqtt`），向设备 topic publish 开门指令，适合多门闸长连接、设备在线状态上报。
4. **扫码门禁机**：门禁机扫小程序动态码后把 payload POST 到 `/api/qrcode/verify`，返回 ok 即放行（或由服务端直接驱动继电器）。
5. **访客键盘**：访客在门禁键盘输6位码，门禁机 POST `/api/visitor/verify` 校验。

## 上线前必须替换（config.json）
- `jwtSecret` / `qrSecret` / `adminKey`：改成随机强密钥
- 微信 `appId` / `appSecret`：填自己的小程序，服务端实现 code2session 快捷登录；小程序 project.config.json 同步改 appid
- 短信：`demoMode` 改 false 并接入腾讯云/阿里云短信（server.js 发码处替换）
- HTTPS 域名：后端部署到云服务器 + 域名 + HTTPS 证书，小程序后台配置 request 合法域名
- 真实设备地址/密钥；注册小区改为物业审核后后台授权（去掉演示自动授权）
- 数据量大后把 data.json 换成 MySQL/PostgreSQL

## 目录
```
gate-control/
├── server/            # 后端：server.js / adapter.js / config.json / public/admin.html
└── miniprogram/       # 微信小程序原生代码
```

## 蓝牙开门（小程序 + iOS App）

靠近门闸时手机蓝牙直连门闸的 BLE 模块发开门指令，不依赖网络。入口：小程序首页「蓝牙开门」/ iOS App 首页「蓝牙开门」。

### 预置模块匹配参数表
小程序 `miniprogram/config/ble-profiles.js`、iOS `ios-app/ZhiXingGate/BLEProfiles.swift` 内置同一张表：

| 模块 | 常见广播名 | 服务 UUID | 写/通知特征 UUID | 配对 |
|---|---|---|---|---|
| HM-10/HM-11 | HMSoft、BT05 | FFE0 | FFE1（写/通知共用） | 默认无配对 |
| CC2541 通用透传 | BT05、MLT-BT05 | FFE0 | FFE1 | 多数无配对 |
| HC-08 | HC-08 | FFE0 | FFE1 | 默认无配对 |
| JDY-08/JDY-10 | JDY-08、JDY-10 | FFE0 | FFE1 | 默认无配对 |
| JDY 系列 FFF0 版 | JDY-16/18/19 | FFF0 | FFF1 | 默认无配对 |
| ESP32（Nordic UART） | ESP32、Nordic_UART | 6E400001-B5A3-F393-E0A9-E50E24DCCA9E | 写 6E400002…、通知 6E400003… | 视固件 |
| 自定义设备 | — | 手动填 | 手动填 | 按手册 |

注意：以上是各模块公开资料的出厂默认 GATT 参数，用于连接**自有**设备。不同批次/固件/厂商定制版可能改过广播名、UUID 或配对方式，务必以设备手册/厂家参数为准核对；对不上就用「自定义设备」填手册里的 UUID。匹配码与开门指令不在预置之列，填你自己设备设置的：指令支持 ASCII 文本与十六进制两种格式切换，指令里写 `{code}` 会替换为匹配码，不写且填了匹配码时自动拼在指令前（以设备协议为准）。

### 怎么确认自己门闸用的哪种模块
1. 打开蓝牙开门页点「扫描」，站在门闸旁，信号最强（RSSI 最大，如 -40~-60 dBm）的设备通常就是门闸，看它的广播名对照上表，页面也会自动标注「疑似某模块」。
2. 连接成功后选对应模块类型，填设备手册里的开门指令发送；能收到回执或门闸动作即匹配正确。
3. 广播名对不上/连接后报「未找到服务」：查门闸控制器说明书或问厂家要 BLE 参数，用「自定义设备」填 UUID；或拆机看模块丝印型号（HM-10、JDY-xx、ESP32 等）。

### 匹配码保存与同步
每个门闸的模块类型、匹配码、开门指令保存在手机本地，并同步到后端（`POST /api/bluetooth/bind`），换手机登录后自动恢复。后端用 AES-256-GCM 加密存储匹配码（密钥由 `config.json` 的 `bleSecret` 派生，**上线务必改成随机强密钥**，改密钥后旧密文无法解密需重新保存）；管理后台不展示匹配码。蓝牙开门结果会上报后端记入开门记录，来源标记为「蓝牙开门」，与远程/动态码/访客码区分。

### 权限与隐私声明要点
- 小程序：`app.json` 已声明 `scope.bluetooth` 用途；还需在微信公众平台「设置-服务内容声明/用户隐私保护指引」中勾选蓝牙相关接口（openBluetoothAdapter、startBluetoothDevicesDiscovery、createBLEConnection 等）并填写用途，否则真机调用会被拦截。
- iOS：`Info.plist` 已含 `NSBluetoothAlwaysUsageDescription`；上架 App Store 时隐私标签需声明蓝牙用途。
- Android：小程序蓝牙需用户授予位置权限（系统限制，扫描 BLE 需要），引导用户开启定位+蓝牙；Android 12+ 还需「附近设备」权限。

### 真机调试步骤（小程序）
1. 后端先跑起来，小程序 `app.js` 的 baseUrl 改为可达地址（真机需 HTTPS 合法域名；开发者工具里可勾「不校验合法域名」先调蓝牙，蓝牙功能本身在开发者工具里不可用，必须真机预览/真机调试）。
2. 微信开发者工具点「真机调试」扫码，手机打开蓝牙（Android 另开定位），进蓝牙开门页扫描。
3. 靠近门闸选中设备连接，核对模块类型，填匹配码与开门指令，点「蓝牙开门」看门闸动作与回执。

## iOS App（原生 SwiftUI）

`ios-app/` 是原生 iOS 工程（SwiftUI + CoreBluetooth，最低 iOS 16）：登录、注册小区、开门大按钮、动态码（30 秒刷新）、访客码、开门记录、蓝牙开门页（扫描/连接/按同一张预置模块参数表发指令、匹配码保存同步），对接同一套后端 API，服务器地址在「我的-服务器设置」里配置。含 Info.plist 蓝牙/本地网络权限说明与 App 图标占位。用 Xcode 打开 `ios-app/ZhiXingGate.xcodeproj` 即可。

### 关于 IPA：如实说明
**本工程没有附带可直接安装的 IPA 文件。** 原因是 iOS 应用必须用苹果开发者证书签名后才能安装到真机，本开发环境没有 Xcode、也没有你的苹果开发者证书，无法编译出已签名的 IPA；任何声称「免签直装」的 IPA 都不可信。下面三条是正规安装路径：

**路径① Xcode 真机调试安装（免费 Apple ID，推荐先试）**
1. Mac 上装 Xcode（App Store 免费），用数据线连 iPhone，手机点「信任此电脑」。
2. Xcode 打开 `ios-app/ZhiXingGate.xcodeproj`，选中工程 Target → Signing & Capabilities，勾选 Automatically manage signing，Team 选你的免费 Apple ID（没有就点 Add Account 登录），Bundle Identifier 改成自己独一无二的（如 com.你的名字.zhixinggate）。
3. 顶部设备选你的 iPhone，点 ▶ 运行，App 就装到手机上了。
4. 首次打开若提示「未受信任的开发者」：手机 设置 → 通用 → VPN与设备管理 → 信任你的 Apple ID。
5. 限制：免费账号签名 **7 天有效**，过期需连电脑重新运行一次；同一 Apple ID 最多同时装 3 个自签 App。

**路径② TestFlight（付费开发者账号，适合长期用/发给住户测试）**
1. 注册 Apple Developer Program（99 美元/年），在 App Store Connect 新建 App（Bundle ID 与工程一致）。
2. Xcode 里 Product → Archive → Distribute App → TestFlight，上传构建。
3. App Store Connect 里把测试员邮箱加入 TestFlight，测试员装 TestFlight App 后点邀请链接安装；每个构建 90 天有效，可反复上传新构建。
4. 正式上架 App Store 也是同一账号走审核流程。

**路径③ AltStore / 侧载签名（无 Mac 时的备选）**
1. 先在有 Xcode 的环境或云构建服务（如 Codemagic、GitHub Actions macOS runner）把工程编译打包出未签名/自签 IPA。
2. 电脑装 AltServer，手机装 AltStore，用免费 Apple ID 签名安装 IPA；AltStore 会在同一 Wi-Fi 下自动续签（仍是 7 天签名周期，靠自动刷新）。
3. 注意：侧载工具只解决签名安装，不改变 7 天有效期本质；不要用来源不明的「企业证书」签名包，有被封与安全风险。

本地调试后端：iOS 默认要求 HTTPS。`Info.plist` 已预置 `NSAllowsLocalNetworking` 放行局域网 http，调试时服务器地址填电脑局域网 IP（如 `http://192.168.1.10:3000`，手机与电脑同一 Wi-Fi，首次会弹本地网络权限）；正式使用请部署 HTTPS 域名并移除该例外。

### 自动匹配开门（协议自动识别 + 已保存匹配码）
蓝牙页有「靠近自动匹配开门」开关（默认开）。工作方式：
1. 扫描时按广播名与广播携带的服务 UUID **自动识别模块类型**（HM-10/JDY/ESP32/HC-08/CC2541/AT-09/DX-BT05/nRF52 等预置表），自动套用对应 GATT 参数（服务/写/通知 UUID）与指令组帧格式（HEX/ASCII）。
2. **首次使用**：手动连接你的门闸、核对模块类型、录入该门闸的匹配码与开门指令并保存（按设备名称/标识绑定到门闸，本地+后端同步）。
3. **之后**：打开蓝牙页点扫描，靠近门闸扫描到已保存设备且信号足够强（> -75 dBm）时，自动连接、自动套用已保存协议与匹配码、自动发送开门指令，并上报开门记录。

说明：这里的「匹配码」是你自有门闸设备端设置的匹配码/开门指令，靠「自动识别协议 + 已保存匹配码」实现自动匹配；程序不含、也不会提供绕过他人门禁的万能码或他人设备口令。换门闸/换模块后重新手动连接保存一次即可。

### 未签名 IPA（自己签名安装）
本开发环境为 Linux、无 Xcode 与 iOS SDK，无法在此直接编译 IPA，也不提供伪造的空壳 IPA。在任意一台装了 Xcode 的 Mac 上：
```bash
cd ios-app
./build-unsigned-ipa.sh   # 产物 build/ZhiXingGate-unsigned.ipa（未签名）
```
然后任选方式签名安装（手机先开开发者模式：设置 → 隐私与安全性 → 开发者模式，重启确认）：
- **AltStore**：电脑装 AltServer、手机装 AltStore，同一 Wi-Fi 下用免费 Apple ID 签名安装，7 天自动续签。
- **爱思助手**：数据线连接，工具箱 → IPA 签名，用自己的 Apple ID 签名后安装（免费 ID 同样 7 天有效，到期重签）。
- **Xcode 自签**：不用 IPA，Xcode 打开工程选自己的 Team 直接运行到手机（见上文路径①）。

### Windows + Sideloadly 签名安装（无 Mac 的推荐路径）

Windows 不能编译 iOS 程序，所以先借 GitHub 的 macOS 云机器编译出**未签名 IPA**，再在 Windows 上用 Sideloadly 用你自己的 Apple ID 签名安装。全程免费（GitHub 公开仓库 Actions 免费；私有仓库有每月免费额度，一般够用）。

**第一步：把工程推到 GitHub**
1. 在 GitHub 新建一个仓库（公开或私有均可）。
2. 把本工程目录 `gate-control/` 的全部内容作为仓库根目录推送上去（注意 `.github/workflows/build-unsigned-ipa.yml` 必须在仓库根目录下，工程里已放好；若你把工程放在仓库子目录里，需把 workflow 文件移到仓库根 `.github/workflows/`，并把文件里 `ios-app/...` 路径改成 `<子目录>/ios-app/...`）。
3. 用 Git 命令行示例（在 `gate-control/` 目录里执行，把仓库地址换成你自己的）：
   ```bash
   git init
   git add .
   git commit -m "gate control"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/<仓库名>.git
   git push -u origin main
   ```
   不会用命令行也可以装 GitHub Desktop 图形界面操作，或在 GitHub 网页上 Upload files 上传（文件多时不推荐）。

**第二步：在 Actions 里手动编译**
1. 打开仓库页面 → 顶部 **Actions** 标签。
2. 左侧选择 **Build unsigned IPA** 工作流 → 右侧 **Run workflow** → 分支选 `main` → 点绿色 **Run workflow** 确认。
3. 等几分钟，运行变绿勾后点进这次运行记录，页面下方 **Artifacts** 里下载 `ZhiXingGate-unsigned-ipa`（一个 zip），解压得到 `ZhiXingGate-unsigned.ipa`，这就是未签名 IPA。
4. 若编译失败，点进失败的步骤看日志，常见原因是代码或工程配置问题，把日志发给开发人员排查；改完代码重新推送、重新 Run workflow 即可。

**第三步：Windows 装 Sideloadly 前置组件**
1. Sideloadly 依赖苹果的驱动组件：先安装 **iTunes** 和 **iCloud**。注意要用苹果官网下载的版本（apple.com/itunes、apple.com/icloud），**不要用微软商店版**，商店版缺 Sideloadly 需要的组件，会连不上手机。
2. 到 sideloadly.io 下载 Windows 版 Sideloadly 并安装。

**第四步：签名安装到 iPhone**
1. iPhone 先开开发者模式：设置 → 隐私与安全性 → 开发者模式 → 打开并按提示重启确认（iOS 16 及以上需要；没开的话装好的 App 打不开）。
2. 数据线把 iPhone 连到 Windows，手机上点「信任此电脑」并输锁屏密码。
3. 打开 Sideloadly，顶部设备栏确认选中的是你的 iPhone；把 `ZhiXingGate-unsigned.ipa` 拖进 Sideloadly 窗口（或点 IPA 区域选择文件）。
4. 填你的 Apple ID 邮箱，点 **Start**，按提示输入 Apple ID 密码（开了双重认证的账号会要求输手机上收到的验证码）。Sideloadly 用你的账号现场签名并安装，不放心的可以用一个备用 Apple ID。
5. 装完后手机桌面出现「智行门闸」；首次打开若提示未受信任：设置 → 通用 → VPN与设备管理 → 点你的 Apple ID → 信任。再打开 App 即可。

**注意事项**
- 免费 Apple ID 签名 **7 天有效**，过期 App 打不开，需连电脑用 Sideloadly 重新签名安装一次（数据一般保留）；同一免费账号最多同时装 3 个自签 App。
- 想省去每周重签：付费开发者账号签名 1 年有效，或改走上文 TestFlight 路径。
- 每次改完 iOS 代码，都要重复「推送 GitHub → Run workflow → 下载 IPA → Sideloadly 重签」这一套。
- Sideloadly 只解决签名安装，App 里的蓝牙/开门功能不受影响；后端服务器地址在 App「我的-服务器设置」里填，局域网调试填 Windows 电脑的局域网 IP（如 `http://192.168.1.10:3000`，先在电脑上跑 `node server.js`，手机电脑同一 Wi-Fi）。
