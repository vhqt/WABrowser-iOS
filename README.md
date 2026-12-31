# WABrowser (iOS — iPhone)

**WABrowser** là trình duyệt web tối giản, nhẹ, nhanh và ưu tiên quyền riêng tư dành riêng cho **iPhone**, được xây dựng hoàn toàn bằng **Swift**, **SwiftUI** và **WKWebView** mà không sử dụng thư viện bên thứ ba.

Lấy cảm hứng từ sự gọn gàng và quen thuộc của Google Chrome trên iPhone, WABrowser tập trung tuyệt đối vào 4 tiêu chí: **Nhẹ · Nhanh · Đơn giản · Riêng tư**, với nhận diện thương hiệu riêng tông xanh dương nhạt.

---

## 1. Tính năng đã triển khai

### Duyệt web (`WKWebView`)
- **Thanh địa chỉ thống nhất (Omnibox)**: nhập trực tiếp URL (`apple.com`, `https://...`, `localhost:3000`, IPv4) hoặc từ khóa tìm kiếm trên cùng một thanh duy nhất; tự động nhận diện URL so với từ khóa; tự động bôi đen toàn bộ địa chỉ khi nhấn vào để nhập mới; hỗ trợ sao chép/dán & truy cập nhanh.
- **Điều hướng chuẩn iPhone**: nút Quay lại, Tiến tới, Tải lại / Dừng tải, thanh tiến trình tải trang mảnh, vuốt cạnh trái/phải để quay lại/tiến tới (`allowsBackForwardNavigationGestures`), hỗ trợ trang web hiện đại, JavaScript (kèm hộp thoại `alert`/`confirm`/`prompt` an toàn), cuộn/phóng to/thu nhỏ và chuyển hướng hợp lý.
- **Xử lý liên kết thông minh**: nhấn liên kết thông thường mở trong tab hiện tại; nhấn giữ liên kết hiển thị menu ngữ cảnh gốc của iOS (**Mở trong tab mới**, **Mở trong tab hiện tại**, **Sao chép liên kết**); hạn chế pop-up tự động mở tab ngoài ý muốn.
- **Trang New Tab tối giản**: chỉ gồm logo WABrowser và thanh tìm kiếm kiêm thanh địa chỉ; không tin tức, không đề xuất, không quảng cáo.
- **Xử lý lỗi rõ ràng bằng tiếng Việt**: mất mạng, không tìm thấy tên miền, quá thời gian chờ, lỗi chứng chỉ SSL/TLS, quá nhiều chuyển hướng, URL không hợp lệ, hoặc khi hệ thống iOS thu hồi tiến trình WebContent.

### Quản lý nhiều tab & Tối ưu RAM
- **Quản lý tab trực quan**: màn hình quản lý tab dạng lưới thẻ 2 cột gọn gàng, hiển thị số lượng tab đang mở, xem nhanh nội dung qua ảnh thu nhỏ nhẹ, tạo tab mới (`+`), đóng từng tab hoặc đóng toàn bộ tab.
- **Giữ trạng thái khi chuyển tab**: mỗi tab đang hoạt động sở hữu một đối tượng `WKWebView` riêng, giúp chuyển đổi giữa các tab mà không tự tải lại trang hay làm mất vị trí cuộn.
- **Tối ưu bộ nhớ thông minh (`TabMemoryPolicy`)**:
  - Giới hạn số `WKWebView` giữ sống đồng thời (mặc định 6 tab gần nhất).
  - Tạm dừng phát media trên các tab nền (`setAllMediaPlaybackSuspended(true)`) để tiết kiệm CPU và pin.
  - Khi vượt ngưỡng hoặc khi iOS gửi `UIApplication.didReceiveMemoryWarningNotification`, các tab nền ít dùng nhất sẽ lưu URL, tiêu đề và vị trí cuộn (`contentOffset.y`) rồi giải phóng `WKWebView`, sau đó tự động khôi phục khi người dùng quay lại.
  - Giải phóng toàn bộ `WKWebView`, KVO observer, delegate và ảnh thu nhỏ ngay khi đóng tab.

### Chặn quảng cáo (`Adblock` bằng `WKContentRuleList`)
- Tích hợp sẵn bộ quy tắc chặn quảng cáo & trình theo dõi gọn nhẹ (`WABrowser/Resources/AdblockRules.json`, biên dịch trực tiếp qua `WKContentRuleListStore` của Apple WebKit).
- **Bật mặc định** ở lần mở đầu tiên, lưu trạng thái vào `UserDefaults` qua các lần khởi động lại.
- Nút bật/tắt trong **Cài đặt** áp dụng đồng bộ lên toàn bộ tab đang mở và tab tạo mới, hiển thị **trạng thái thực tế sau khi WebKit biên dịch quy tắc** (không hiển thị trạng thái bật giả nếu biên dịch thất bại), và tự động tải lại trang hiện tại để áp dụng thay đổi.

### Cài đặt tối giản (5 mục thiết yếu)
1. Bật/tắt **Adblock** và xem trạng thái thực tế.
2. Chọn **công cụ tìm kiếm mặc định** (`Google` mặc định, `DuckDuckGo`, `Bing`, `Yahoo`).
3. Chọn **giao diện** (`Theo hệ thống`, `Sáng`, `Tối`).
4. **Quyền riêng tư & Thông tin ứng dụng**.
5. **Phiên bản ứng dụng**.

---

## 2. Những gì WABrowser KHÔNG xây dựng (Cam kết tối giản & riêng tư)

- Không có tài khoản người dùng, đăng nhập ứng dụng hay đồng bộ đám mây.
- Không lưu lịch sử duyệt web vào bộ nhớ lâu dài, không có màn hình lịch sử hay dấu trang (bookmarks).
- Không có bảng tin, bài viết đề xuất, mạng xã hội, AI tích hợp hay cửa hàng tiện ích.
- Không gửi dữ liệu duyệt web tới máy chủ bên ngoài, không SDK phân tích hành vi, không quảng cáo trong ứng dụng.
- Không vô hiệu hóa App Transport Security (ATS) hay bỏ qua xác thực chứng chỉ HTTPS/TLS của iOS.

> **Lưu ý minh bạch về dữ liệu & cookies:** WABrowser không lưu lịch sử duyệt web. Tuy nhiên, `WKWebView` sử dụng `WKWebsiteDataStore.default()` tiêu chuẩn của iOS để các trang web bên thứ ba vẫn hoạt động bình thường (ví dụ: duy trì phiên đăng nhập do chính website đó cung cấp).

---

## 3. Giới hạn kỹ thuật của Adblock trên `WKWebView`

- WABrowser sử dụng cơ chế `WKContentRuleList` chuẩn của Apple WebKit vì tốc độ biên dịch nhanh, chạy trực tiếp trong tiến trình WebKit bằng C++ và hầu như không gây tốn thêm CPU/RAM.
- Do giới hạn vốn có của `WKContentRuleList` trên iOS:
  - Không thể chặn **100%** mọi quảng cáo trên Internet.
  - Một số quảng cáo tải trực tiếp từ cùng tên miền gốc (`first-party`), quảng cáo nhúng động qua script chống chặn nâng cao hoặc quảng cáo chèn trong luồng video (như video streaming) có thể vẫn xuất hiện.
  - Bộ quy tắc được chọn lọc ưu tiên an toàn để tránh làm hỏng chức năng đăng nhập, thanh toán hoặc hiển thị nội dung chính của website.

---

## 4. Cấu trúc mã nguồn

```text
WABrowser-iOS/
├── WABrowser.xcodeproj/
│   ├── project.pbxproj                  # Project Xcode (iPhone-only, iOS 16.0+, 0 dependency ngoài)
│   └── xcshareddata/xcschemes/
│       └── WABrowser.xcscheme           # Scheme build & test chuẩn
├── WABrowser/
│   ├── App/
│   │   └── WABrowserApp.swift           # Entry point SwiftUI & theo dõi scenePhase
│   ├── Core/                            # Logic thuần Swift (Foundation-only, dễ unit test)
│   │   ├── URLResolver.swift            # Phân tích URL vs từ khóa, SearchEngine, displayDomain
│   │   ├── BrowserSettings.swift        # Lưu đúng 3 tùy chọn cài đặt vào UserDefaults
│   │   ├── AdblockRuleCatalog.swift     # Tải & kiểm tra schema/regex WKContentRuleList
│   │   └── TabState.swift               # Định dạng lỗi tiếng Việt & chính sách LRU TabMemoryPolicy
│   ├── Services/                        # Tầng WebKit & điều phối trạng thái
│   │   ├── AdblockService.swift         # Biên dịch & đồng bộ WKContentRuleList trên mọi tab
│   │   ├── TabWebViewController.swift   # Quản lý vòng đời WKWebView, delegate, context menu, snapshot
│   │   └── BrowserStore.swift           # Điều phối tab, bộ nhớ, memory warning & cài đặt
│   ├── Views/                           # Giao diện SwiftUI tối giản chuẩn iPhone
│   │   ├── Theme.swift                  # Bảng màu xanh dương nhạt & nền sáng/tối
│   │   ├── OmniboxTextField.swift       # UITextField tự bôi đen khi nhấn & hỗ trợ copy/paste
│   │   ├── AddressBarView.swift         # Thanh địa chỉ hợp nhất + progress bar + tải lại/dừng
│   │   ├── BottomToolbarView.swift      # Thanh công cụ 5 nút tối ưu thao tác một tay
│   │   ├── NewTabView.swift             # Trang Tab mới siêu tối giản
│   │   ├── WebViewContainerView.swift   # Host WKWebView không bị khởi tạo lại khi SwiftUI render
│   │   ├── WebErrorView.swift           # Màn hình lỗi kết nối tiếng Việt thân thiện
│   │   ├── TabSwitcherView.swift        # Lưới thẻ quản lý tab 2 cột gọn nhẹ
│   │   ├── SettingsView.swift           # Màn hình cài đặt 5 mục & Quyền riêng tư
│   │   └── BrowserRootView.swift        # Màn hình chính & xử lý hộp thoại JS an toàn
│   └── Resources/
│       ├── Info.plist                   # Cấu hình iOS chuẩn (giữ nguyên ATS mặc định)
│       ├── AdblockRules.json            # Bộ quy tắc WKContentRuleList gọn nhẹ
│       └── Assets.xcassets/             # AppIcon (1024x1024), WABrowserLogo, AccentColor, LaunchBackground
├── WABrowserTests/                      # Bộ XCTest (URLResolver, Settings, Adblock, TabMemoryPolicy, BrowserStore)
└── .github/workflows/
    ├── build-ipa.yml                    # Build tự động file .ipa (unsigned) và tải về từ GitHub Actions Artifacts
    └── ios-ci.yml                       # CI build & chạy XCTest tự động trên macOS / Xcode Simulator
```

---

## 5. Build file `.ipa` tự động qua GitHub Actions (`build-ipa`)

Không cần máy Mac cục bộ — repository đã tích hợp sẵn workflow [`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml) chạy trên `macos-15`:

1. Mở tab **Actions** trên GitHub → chọn workflow **Build IPA**.
2. Workflow tự động chạy mỗi khi push lên `main` (hoặc nhấn **Run workflow** để build thủ công).
3. Sau khi hoàn tất, tải tệp **`WABrowser-IPA`** (`WABrowser-v1.0.0-b1-unsigned.ipa`) trong mục **Artifacts** (kèm dung lượng và mã SHA-256 trong trang tóm tắt).
4. Cài `.ipa` lên iPhone bằng **Sideloadly**, **AltStore**, **SideStore**, **Feather** hoặc **TrollStore** (hoặc ký lại bằng chứng chỉ Apple Developer của bạn).
5. Khi đẩy tag dạng `v1.0.0`, workflow sẽ tự động đính kèm file `.ipa` vào **GitHub Releases**.

---

## 6. Hướng dẫn mở bằng Xcode, build và cài đặt lên iPhone

### Yêu cầu môi trường
- **macOS** với **Xcode 15.0 trở lên** (khuyến nghị Xcode 16).
- **iPhone** chạy **iOS 16.0 trở lên** (hoặc iOS Simulator trong Xcode).

### Các bước build & chạy
1. Clone repository:
   ```bash
   git clone https://github.com/vhqt/WABrowser-iOS.git
   cd WABrowser-iOS
   ```
2. Mở project bằng Xcode:
   ```bash
   open WABrowser.xcodeproj
   ```
3. Chọn target **WABrowser** → tab **Signing & Capabilities**:
   - Đánh dấu **Automatically manage signing**.
   - Chọn **Team** (Apple ID cá nhân hoặc tài khoản Apple Developer).
   - Nếu Bundle Identifier `com.vhqt.WABrowser` bị trùng, đổi sang định danh riêng của bạn (ví dụ `com.<ten-cua-ban>.WABrowser`).
4. Chọn thiết bị **iPhone** (đã cắm cáp và bật *Developer Mode* trên iPhone) hoặc chọn **iPhone Simulator**.
5. Nhấn **⌘R** (Run) để biên dịch và cài đặt lên iPhone, hoặc **⌘U** (Test) để chạy toàn bộ `WABrowserTests`.

### Chạy bằng dòng lệnh trên macOS (`xcodebuild`)
```bash
# Chạy kiểm thử trên iPhone Simulator
xcodebuild test \
  -project WABrowser.xcodeproj \
  -scheme WABrowser \
  -destination 'platform=iOS Simulator,name=iPhone 16'

# Build bản Release (không ký) để kiểm tra lỗi biên dịch
xcodebuild build \
  -project WABrowser.xcodeproj \
  -scheme WABrowser \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO
```

---

## 7. Trạng thái kiểm thử & những hạng mục cần xác minh trên máy Mac/iPhone thật

- **Đã kiểm thử trực tiếp trong môi trường phát triển (Windows + Swift 6.4.4)**:
  - Kiểm tra cú pháp Swift (`swiftc -parse`) toàn bộ 23 tệp `.swift` (`WABrowser/` và `WABrowserTests/`).
  - Biên dịch và thực thi bộ kiểm thử đơn vị cho tầng Core (`URLResolver`, `BrowserSettingsStorage`, `AdblockRuleCatalog`, `WebErrorFormatter`, `TabMemoryPolicy`) và xác thực toàn bộ 105 quy tắc trong `AdblockRules.json` theo đúng giới hạn regex ASCII của Apple `WKContentRuleList`.
  - Kiểm tra tính toàn vẹn cấu trúc tệp `WABrowser.xcodeproj/project.pbxproj`, `Info.plist`, `Assets.xcassets`, và `WABrowser.xcscheme`.
- **Chưa thể kiểm thử cục bộ (do môi trường phát triển chạy Windows, không có macOS/Xcode/iPhone vật lý)**:
  - Biên dịch đầy đủ với `UIKit`/`SwiftUI`/`WebKit` SDK và chạy `WABrowserTests` trên iPhone Simulator/iPhone thật (đã tích hợp sẵn `.github/workflows/ios-ci.yml` để Xcode trên GitHub Actions `macos-15` tự động build & chạy toàn bộ test ngay khi push).
  - Đo kiểm thực tế RAM, CPU, pin, thời gian khởi động, dung lượng `.ipa` và so sánh hiệu năng trực tiếp với Google Chrome trên cùng thiết bị iPhone vật lý.
