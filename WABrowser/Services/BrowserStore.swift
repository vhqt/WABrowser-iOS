import Combine
import Foundation
import SwiftUI
import UIKit
import WebKit

/// Represents a single browser tab (Normal or Private) in active session memory only.
/// Never persisted to disk (zero browsing history storage).
@MainActor
public final class BrowserTab: ObservableObject, Identifiable {
    public let id: UUID
    public let isPrivate: Bool

    @Published public var url: URL?
    @Published public var title: String
    @Published public var isLoading: Bool = false
    @Published public var estimatedProgress: Double = 0
    @Published public var canGoBack: Bool = false
    @Published public var canGoForward: Bool = false
    @Published public var isSuspended: Bool = false
    @Published public var loadError: TabLoadError?
    @Published public var thumbnail: UIImage?

    public var savedScrollOffsetY: Double = 0
    public var lastAccessedAt: Date = Date()
    public var webController: TabWebViewController?

    public init(
        id: UUID = UUID(),
        isPrivate: Bool = false,
        url: URL? = nil,
        title: String? = nil
    ) {
        self.id = id
        self.isPrivate = isPrivate
        self.url = url
        self.title = title ?? (isPrivate ? "Tab ẩn danh" : "Tab mới")
    }

    public var isNewTab: Bool {
        url == nil && loadError == nil
    }

    public var displayDomain: String {
        URLResolver.displayDomain(for: url)
    }

    public var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        let domain = displayDomain
        if !domain.isEmpty {
            return domain
        }
        return isPrivate ? "Tab ẩn danh" : "Tab mới"
    }

    public var isSecure: Bool {
        URLResolver.isSecureHTTPS(url)
    }

    public func syncFromController() {
        guard let controller = webController else { return }
        if let liveURL = controller.currentURL, liveURL.absoluteString != "about:blank" {
            url = liveURL
        }
        let liveTitle = controller.currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !liveTitle.isEmpty {
            title = liveTitle
        } else if let liveURL = controller.currentURL {
            title = URLResolver.displayDomain(for: liveURL)
        }
        isLoading = controller.isLoading
        estimatedProgress = controller.estimatedProgress
        canGoBack = controller.canGoBack
        canGoForward = controller.canGoForward
    }

    public func suspendToSaveMemory() {
        guard let controller = webController else { return }
        savedScrollOffsetY = controller.currentScrollOffsetY()
        if let liveURL = controller.currentURL, liveURL.absoluteString != "about:blank" {
            url = liveURL
        }
        let liveTitle = controller.currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !liveTitle.isEmpty {
            title = liveTitle
        }
        controller.teardown()
        webController = nil
        isLoading = false
        estimatedProgress = 0
        isSuspended = (url != nil)
    }

    public func teardown() {
        webController?.teardown()
        webController = nil
        thumbnail = nil
    }
}

/// Central session coordinator for Normal & Private tabs, navigation, memory optimization,
/// Adblock synchronization, and automatic Face ID / Passcode locking of Private tabs.
@MainActor
public final class BrowserStore: ObservableObject {
    @Published public private(set) var tabs: [BrowserTab] = []
    @Published public private(set) var privateTabs: [BrowserTab] = []

    @Published public private(set) var activeSpace: TabSpace = .normal
    @Published public var activeTabID: UUID
    @Published public var switcherSpace: TabSpace = .normal

    @Published public var adblockEnabled: Bool
    @Published public var searchEngine: SearchEngine
    @Published public var appearanceMode: AppearanceMode

    @Published public private(set) var isPrivateLocked: Bool = false
    @Published public private(set) var isScreenCaptured: Bool = false
    @Published public var privateAuthError: String?

    @Published public var isShowingTabSwitcher: Bool = false
    @Published public var isShowingSettings: Bool = false
    @Published public var isEditingAddressBar: Bool = false
    @Published public var addressInputText: String = ""
    @Published public var toastMessage: String?
    @Published public var activeJavaScriptDialog: JavaScriptDialogRequest?

    public let adblockService: AdblockService
    public let privateAuthService: PrivateAuthService

    private let settingsStorage: BrowserSettingsStorage
    private let memoryPolicy: TabMemoryPolicy
    private var lockStateMachine = PrivateLockStateMachine()
    private var privateDataStore: WKWebsiteDataStore = .nonPersistent()
    private var lastNormalTabID: UUID
    private var lastPrivateTabID: UUID?
    private var cancellables: Set<AnyCancellable> = []
    private var toastClearTask: Task<Void, Never>?

    public init(
        settingsStorage: BrowserSettingsStorage = BrowserSettingsStorage(),
        adblockService: AdblockService? = nil,
        privateAuthService: PrivateAuthService? = nil,
        memoryPolicy: TabMemoryPolicy = TabMemoryPolicy(maxLiveWebViews: 6)
    ) {
        let resolvedAdblockService = adblockService ?? AdblockService()
        let resolvedPrivateAuthService = privateAuthService ?? PrivateAuthService()
        self.settingsStorage = settingsStorage
        self.adblockService = resolvedAdblockService
        self.privateAuthService = resolvedPrivateAuthService
        self.memoryPolicy = memoryPolicy

        let initialAdblock = settingsStorage.adblockEnabled
        self.adblockEnabled = initialAdblock
        self.searchEngine = settingsStorage.searchEngine
        self.appearanceMode = settingsStorage.appearanceMode
        self.isScreenCaptured = UIScreen.main.isCaptured

        let firstTab = BrowserTab(isPrivate: false)
        self.tabs = [firstTab]
        self.activeTabID = firstTab.id
        self.lastNormalTabID = firstTab.id

        // Compile Adblock rules up front if enabled so the very first navigation is protected.
        resolvedAdblockService.prepareRules(enabled: initialAdblock)

        observeSystemMemoryWarnings()
        observeScreenCaptureAndScreenshots()
    }

    public var activeTab: BrowserTab {
        if activeSpace == .privateMode,
           let foundPrivate = privateTabs.first(where: { $0.id == activeTabID }) {
            return foundPrivate
        }
        if let foundNormal = tabs.first(where: { $0.id == activeTabID }) {
            return foundNormal
        }
        if let fallbackNormal = tabs.first(where: { $0.id == lastNormalTabID }) ?? tabs.first {
            activeSpace = .normal
            activeTabID = fallbackNormal.id
            lastNormalTabID = fallbackNormal.id
            return fallbackNormal
        }
        let fresh = BrowserTab(isPrivate: false)
        tabs = [fresh]
        activeSpace = .normal
        activeTabID = fresh.id
        lastNormalTabID = fresh.id
        return fresh
    }

    public var allTabs: [BrowserTab] {
        tabs + privateTabs
    }

    public var tabCount: Int {
        tabs.count
    }

    public var privateTabCount: Int {
        privateTabs.count
    }

    /// Count shown on the bottom toolbar badge (matches the currently active space: Normal or Private).
    public var activeSpaceTabCount: Int {
        activeSpace == .privateMode ? max(1, privateTabs.count) : tabs.count
    }

    public var isViewingLockedPrivateTab: Bool {
        activeSpace == .privateMode && isPrivateContentLocked
    }

    public var isPrivateContentLocked: Bool {
        lockStateMachine.shouldProtectPrivateContent(hasPrivateTabs: !privateTabs.isEmpty)
    }

    /// True whenever the user is viewing a Private tab or Private tab list while the screen is being recorded/mirrored.
    public var isPrivateScreenCaptureBlocked: Bool {
        guard isScreenCaptured else { return false }
        if isShowingTabSwitcher {
            return switcherSpace == .privateMode
        }
        return activeSpace == .privateMode
    }

    public var preferredColorScheme: ColorScheme? {
        switch appearanceMode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    // MARK: - Navigation

    public func submitAddressBarInput(_ rawInput: String) {
        isEditingAddressBar = false
        guard !isViewingLockedPrivateTab else { return }

        let result = URLResolver.resolve(rawInput, searchEngine: searchEngine)
        switch result {
        case .url(let url):
            loadURL(url, in: activeTab)
        case .search(let searchURL, _):
            loadURL(searchURL, in: activeTab)
        case .invalid(let reason):
            showToast(reason)
        }
    }

    public func loadURL(_ url: URL, in tab: BrowserTab, restoreScrollY: Double? = nil) {
        tab.url = url
        tab.loadError = nil
        tab.isSuspended = false
        tab.lastAccessedAt = Date()

        let controller = ensureWebController(for: tab)
        controller.setMediaSuspended(false)
        controller.load(url: url, restoreScrollOffsetY: restoreScrollY)
        enforceMemoryBudget(underMemoryPressure: false)
    }

    public func goBack() {
        guard !isViewingLockedPrivateTab else { return }
        activeTab.webController?.goBack()
    }

    public func goForward() {
        guard !isViewingLockedPrivateTab else { return }
        activeTab.webController?.goForward()
    }

    public func reloadOrStop() {
        guard !isViewingLockedPrivateTab else { return }
        let tab = activeTab
        if tab.isLoading {
            tab.webController?.stopLoading()
            return
        }

        if let controller = tab.webController, controller.currentURL != nil {
            tab.loadError = nil
            controller.reload()
        } else if let url = tab.url {
            loadURL(url, in: tab)
        } else if let failing = tab.loadError?.failingURLString, let retryURL = URL(string: failing) {
            loadURL(retryURL, in: tab)
        }
    }

    public func copyActiveAddress() {
        guard !isViewingLockedPrivateTab, let url = activeTab.url else { return }
        UIPasteboard.general.string = url.absoluteString
        showToast("Đã sao chép địa chỉ")
    }

    public func pasteAndGo() {
        guard !isViewingLockedPrivateTab else { return }
        guard let pasted = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !pasted.isEmpty else {
            showToast("Bảng nhớ tạm đang trống")
            return
        }
        submitAddressBarInput(pasted)
    }

    // MARK: - Tab Management (Normal & Unlimited Private Tabs)

    /// Creates a new tab in the currently active space (Normal or Private).
    public func createNewTab(select: Bool = true, focusAddressBar: Bool = false) {
        if activeSpace == .privateMode && !isPrivateContentLocked {
            createNewPrivateTab(select: select, focusAddressBar: focusAddressBar)
        } else {
            createNewNormalTab(select: select, focusAddressBar: focusAddressBar)
        }
    }

    public func createNewNormalTab(select: Bool = true, focusAddressBar: Bool = false) {
        if activeSpace == .privateMode {
            lockPrivateModeOnExit()
        }
        captureThumbnailForActiveTab()
        activeTab.webController?.setMediaSuspended(true)

        let newTab = BrowserTab(isPrivate: false)
        tabs.append(newTab)
        if select {
            activeSpace = .normal
            activeTabID = newTab.id
            lastNormalTabID = newTab.id
            switcherSpace = .normal
            isShowingTabSwitcher = false
            isEditingAddressBar = focusAddressBar
            addressInputText = ""
        }
        enforceMemoryBudget(underMemoryPressure: false)
    }

    /// Creates a new Private (Incognito) tab. Users can open unlimited private tabs.
    /// Blocked only if existing private tabs are currently locked until unlocked.
    public func createNewPrivateTab(select: Bool = true, focusAddressBar: Bool = false) {
        if isPrivateContentLocked {
            switcherSpace = .privateMode
            isShowingTabSwitcher = true
            return
        }

        captureThumbnailForActiveTab()
        activeTab.webController?.setMediaSuspended(true)

        let newTab = BrowserTab(isPrivate: true)
        privateTabs.append(newTab)
        if select {
            activeSpace = .privateMode
            activeTabID = newTab.id
            lastPrivateTabID = newTab.id
            switcherSpace = .privateMode
            isShowingTabSwitcher = false
            isEditingAddressBar = focusAddressBar
            addressInputText = ""
        }
        enforceMemoryBudget(underMemoryPressure: false)
    }

    public func openURLInNewTab(_ url: URL, switchToTab: Bool = false, isPrivate: Bool? = nil) {
        let targetPrivate = isPrivate ?? (activeSpace == .privateMode)
        if targetPrivate && isPrivateContentLocked {
            showToast("Mở khóa mục ẩn danh để mở tab ẩn danh mới")
            return
        }

        if switchToTab {
            if activeSpace == .privateMode && !targetPrivate {
                lockPrivateModeOnExit()
            }
            captureThumbnailForActiveTab()
            activeTab.webController?.setMediaSuspended(true)
        }

        let newTab = BrowserTab(
            isPrivate: targetPrivate,
            url: url,
            title: URLResolver.displayDomain(for: url)
        )
        if targetPrivate {
            privateTabs.append(newTab)
        } else {
            tabs.append(newTab)
        }

        if switchToTab {
            activeSpace = targetPrivate ? .privateMode : .normal
            activeTabID = newTab.id
            if targetPrivate {
                lastPrivateTabID = newTab.id
            } else {
                lastNormalTabID = newTab.id
            }
            switcherSpace = activeSpace
            isShowingTabSwitcher = false
            loadURL(url, in: newTab)
        } else {
            let liveCount = allTabs.filter { $0.webController != nil }.count
            if liveCount < memoryPolicy.maxLiveWebViews {
                let controller = ensureWebController(for: newTab)
                controller.setMediaSuspended(true)
                controller.load(url: url)
            } else {
                newTab.isSuspended = true
            }
            showToast(targetPrivate ? "Đã mở trong tab ẩn danh mới" : "Đã mở trong tab mới")
        }
        enforceMemoryBudget(underMemoryPressure: false)
    }

    public func selectTab(_ id: UUID) {
        if let targetNormal = tabs.first(where: { $0.id == id }) {
            let wasInPrivate = (activeSpace == .privateMode || switcherSpace == .privateMode)
            if activeTabID != id {
                captureThumbnailForActiveTab()
                activeTab.webController?.setMediaSuspended(true)
            }

            activeSpace = .normal
            activeTabID = targetNormal.id
            lastNormalTabID = targetNormal.id
            switcherSpace = .normal
            isShowingTabSwitcher = false
            isEditingAddressBar = false

            if wasInPrivate {
                lockPrivateModeOnExit()
            }

            resumeOrWakeTab(targetNormal)
            enforceMemoryBudget(underMemoryPressure: false)
            return
        }

        if let targetPrivate = privateTabs.first(where: { $0.id == id }) {
            guard !isPrivateContentLocked else {
                switcherSpace = .privateMode
                isShowingTabSwitcher = true
                return
            }

            if activeTabID != id {
                captureThumbnailForActiveTab()
                activeTab.webController?.setMediaSuspended(true)
            }

            activeSpace = .privateMode
            activeTabID = targetPrivate.id
            lastPrivateTabID = targetPrivate.id
            switcherSpace = .privateMode
            isShowingTabSwitcher = false
            isEditingAddressBar = false

            resumeOrWakeTab(targetPrivate)
            enforceMemoryBudget(underMemoryPressure: false)
        }
    }

    /// Closes an individual tab (Normal or Private) without affecting any other open tabs.
    public func closeTab(_ id: UUID) {
        if let normalIdx = tabs.firstIndex(where: { $0.id == id }) {
            let removed = tabs.remove(at: normalIdx)
            removed.teardown()

            if tabs.isEmpty {
                let fresh = BrowserTab(isPrivate: false)
                tabs = [fresh]
                lastNormalTabID = fresh.id
                if activeSpace == .normal {
                    activeTabID = fresh.id
                }
                return
            }

            if lastNormalTabID == id {
                let nextIdx = min(normalIdx, tabs.count - 1)
                lastNormalTabID = tabs[nextIdx].id
            }

            if activeSpace == .normal && activeTabID == id {
                let nextIdx = min(normalIdx, tabs.count - 1)
                let nextTab = tabs[nextIdx]
                activeTabID = nextTab.id
                lastNormalTabID = nextTab.id
                resumeOrWakeTab(nextTab)
            }
            return
        }

        if let privateIdx = privateTabs.firstIndex(where: { $0.id == id }) {
            let removed = privateTabs.remove(at: privateIdx)
            removed.teardown()

            if privateTabs.isEmpty {
                resetPrivateSessionAfterAllClosed()
                if activeSpace == .privateMode {
                    switchToNormalTabWithoutLocking()
                }
                return
            }

            if lastPrivateTabID == id {
                let nextIdx = min(privateIdx, privateTabs.count - 1)
                lastPrivateTabID = privateTabs[nextIdx].id
            }

            if activeSpace == .privateMode && activeTabID == id {
                let nextIdx = min(privateIdx, privateTabs.count - 1)
                let nextTab = privateTabs[nextIdx]
                activeTabID = nextTab.id
                lastPrivateTabID = nextTab.id
                resumeOrWakeTab(nextTab)
            }
        }
    }

    /// Closes the currently active tab cleanly (convenience action).
    public func closeActiveTab() {
        closeTab(activeTab.id)
    }

    /// Closes all Normal tabs and opens a clean fresh Normal New Tab.
    /// Does not delete open Private tabs.
    public func closeAllTabs() {
        for tab in tabs {
            tab.teardown()
        }
        let fresh = BrowserTab(isPrivate: false)
        tabs = [fresh]
        lastNormalTabID = fresh.id
        if activeSpace == .normal {
            activeTabID = fresh.id
            isShowingTabSwitcher = false
            isEditingAddressBar = false
        }
    }

    /// Closes all Private tabs and immediately wipes the ephemeral `WKWebsiteDataStore`.
    /// Does not affect open Normal tabs.
    public func closeAllPrivateTabs() {
        for tab in privateTabs {
            tab.teardown()
        }
        privateTabs.removeAll()
        resetPrivateSessionAfterAllClosed()

        if activeSpace == .privateMode {
            switchToNormalTabWithoutLocking()
        }
    }

    public func openTabSwitcher() {
        isEditingAddressBar = false
        captureThumbnailForActiveTab()
        switcherSpace = activeSpace
        privateAuthError = nil
        isShowingTabSwitcher = true
    }

    /// Switches between Normal and Private tabs inside the Tab Switcher.
    /// Exiting the Private tab section immediately auto-locks Private tabs if enabled.
    public func setSwitcherSpace(_ space: TabSpace) {
        guard switcherSpace != space else { return }
        let leavingPrivate = (switcherSpace == .privateMode && space == .normal)
        switcherSpace = space
        privateAuthError = nil

        if leavingPrivate {
            lockPrivateModeOnExit()
        }
    }

    /// Leaves a locked Private tab and returns safely to the user's Normal browsing session.
    public func returnToNormalBrowsing() {
        lockPrivateModeOnExit()
        switchToNormalTabWithoutLocking()
        switcherSpace = .normal
        isShowingTabSwitcher = false
        isEditingAddressBar = false
    }

    /// Dismisses the Tab Switcher cleanly. If the user is on the Normal section while their
    /// previously active tab was Private, safely switches into Normal mode and locks Private tabs.
    public func dismissTabSwitcher() {
        if switcherSpace == .normal && activeSpace == .privateMode {
            returnToNormalBrowsing()
            return
        }
        if switcherSpace == .privateMode && (privateTabs.isEmpty || isPrivateContentLocked) {
            if activeSpace == .privateMode {
                returnToNormalBrowsing()
            } else {
                isShowingTabSwitcher = false
            }
            return
        }
        isShowingTabSwitcher = false
    }

    // MARK: - Private Mode Lock & Authentication (Face ID / Touch ID / Passcode)

    public func unlockPrivateWithSystemAuth() async {
        privateAuthError = nil
        let outcome = await privateAuthService.authenticateWithSystem()
        switch outcome {
        case .authenticated:
            completePrivateUnlock()
        case .cancelled:
            break
        case .unavailable(let message), .failed(let message):
            privateAuthError = message
        }
    }

    public func unlockPrivateWithCustomPasscode(_ rawPasscode: String) -> Bool {
        if privateAuthService.verifyCustomPasscode(rawPasscode) {
            privateAuthError = nil
            completePrivateUnlock()
            return true
        }
        privateAuthError = "Mật khẩu ẩn danh không đúng. Vui lòng thử lại."
        return false
    }

    // MARK: - Settings & Adblock

    public func setAdblockEnabled(_ enabled: Bool) {
        adblockEnabled = enabled
        settingsStorage.adblockEnabled = enabled

        let liveControllers = allTabs.compactMap { $0.webController?.userContentController }
        let reloadTabID = (activeTab.url != nil) ? activeTab.id : nil

        adblockService.syncAll(controllers: liveControllers, enabled: enabled) { [weak self] in
            guard let self, let reloadTabID, self.activeTabID == reloadTabID else { return }
            let tab = self.activeTab
            if let controller = tab.webController, controller.currentURL != nil {
                tab.loadError = nil
                controller.reload()
            } else if let url = tab.url {
                self.loadURL(url, in: tab)
            }
        }
    }

    public func setSearchEngine(_ engine: SearchEngine) {
        searchEngine = engine
        settingsStorage.searchEngine = engine
    }

    public func setAppearanceMode(_ mode: AppearanceMode) {
        appearanceMode = mode
        settingsStorage.appearanceMode = mode
    }

    // MARK: - Lifecycle & Memory Optimization

    public func handleScenePhaseChange(_ phase: ScenePhase) {
        switch phase {
        case .inactive:
            // Immediately lock private tabs when switching apps or locking iPhone so App Switcher never leaks them.
            lockPrivateModeOnBackground()
        case .background:
            lockPrivateModeOnBackground()
            for tab in allTabs where tab.id != activeTabID {
                tab.webController?.setMediaSuspended(true)
            }
            if allTabs.count > memoryPolicy.maxLiveWebViews {
                enforceMemoryBudget(underMemoryPressure: false)
            }
        case .active:
            if !isViewingLockedPrivateTab {
                activeTab.webController?.setMediaSuspended(false)
            }
        @unknown default:
            break
        }
    }

    public func showToast(_ message: String) {
        toastMessage = message
        toastClearTask?.cancel()
        toastClearTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }
            self?.toastMessage = nil
        }
    }

    // MARK: - Private Helpers

    private func completePrivateUnlock() {
        lockStateMachine.handleAuthenticationSucceeded()
        syncPublishedLockState()
        if activeSpace == .privateMode, let currentPrivate = privateTabs.first(where: { $0.id == activeTabID }) {
            resumeOrWakeTab(currentPrivate)
        }
    }

    private func lockPrivateModeOnExit() {
        lockStateMachine.handleExitPrivateMode(hasPrivateTabs: !privateTabs.isEmpty)
        syncPublishedLockState()
        if isPrivateLocked {
            for tab in privateTabs {
                tab.webController?.setMediaSuspended(true)
            }
        }
    }

    private func lockPrivateModeOnBackground() {
        lockStateMachine.handleAppWillResignOrBackground(hasPrivateTabs: !privateTabs.isEmpty)
        syncPublishedLockState()
        if isPrivateLocked {
            isEditingAddressBar = false
            for tab in privateTabs {
                tab.webController?.setMediaSuspended(true)
            }
        }
    }

    private func resetPrivateSessionAfterAllClosed() {
        lastPrivateTabID = nil
        privateDataStore = .nonPersistent()
        privateAuthError = nil
        lockStateMachine.handleAllPrivateTabsClosed()
        syncPublishedLockState()
    }

    private func switchToNormalTabWithoutLocking() {
        let targetNormal = tabs.first(where: { $0.id == lastNormalTabID }) ?? tabs.first
        if let normal = targetNormal {
            activeSpace = .normal
            activeTabID = normal.id
            lastNormalTabID = normal.id
            resumeOrWakeTab(normal)
        } else {
            let fresh = BrowserTab(isPrivate: false)
            tabs = [fresh]
            activeSpace = .normal
            activeTabID = fresh.id
            lastNormalTabID = fresh.id
        }
    }

    private func syncPublishedLockState() {
        let protected = lockStateMachine.shouldProtectPrivateContent(hasPrivateTabs: !privateTabs.isEmpty)
        if isPrivateLocked != protected {
            isPrivateLocked = protected
        }
    }

    private func resumeOrWakeTab(_ tab: BrowserTab) {
        tab.lastAccessedAt = Date()
        if let liveController = tab.webController {
            liveController.setMediaSuspended(false)
            tab.syncFromController()
        } else if let savedURL = tab.url {
            loadURL(savedURL, in: tab, restoreScrollY: tab.savedScrollOffsetY)
        }
    }

    private func ensureWebController(for tab: BrowserTab) -> TabWebViewController {
        if let existing = tab.webController {
            return existing
        }

        let store = tab.isPrivate ? privateDataStore : WKWebsiteDataStore.default()
        let controller = TabWebViewController(
            adblockService: adblockService,
            adblockEnabled: adblockEnabled,
            websiteDataStore: store,
            isPrivate: tab.isPrivate
        )

        controller.onStateChanged = { [weak tab] in
            tab?.syncFromController()
        }

        controller.onLoadError = { [weak tab] error in
            tab?.loadError = error
        }

        let tabIsPrivate = tab.isPrivate
        controller.onOpenInNewTab = { [weak self] newURL in
            self?.openURLInNewTab(newURL, switchToTab: false, isPrivate: tabIsPrivate)
        }

        controller.onCopyLink = { [weak self] _ in
            self?.showToast("Đã sao chép liên kết")
        }

        controller.onJavaScriptDialog = { [weak self] request in
            self?.activeJavaScriptDialog = request
        }

        controller.onWebContentProcessTerminated = { [weak self, weak tab] in
            guard let self, let tab else { return }
            let savedURL = tab.url
            if tab.id == self.activeTabID, let reloadURL = savedURL {
                tab.loadError = WebErrorFormatter.webProcessTerminatedError(url: reloadURL)
                tab.isLoading = false
                tab.estimatedProgress = 0
            } else {
                tab.suspendToSaveMemory()
            }
        }

        tab.webController = controller
        return controller
    }

    private func captureThumbnailForActiveTab() {
        guard !isViewingLockedPrivateTab else { return }
        let tab = activeTab
        guard !tab.isNewTab, let controller = tab.webController else { return }
        tab.savedScrollOffsetY = controller.currentScrollOffsetY()
        controller.captureThumbnail { [weak tab] image in
            if let image {
                tab?.thumbnail = image
            }
        }
    }

    private func observeSystemMemoryWarnings() {
        NotificationCenter.default
            .publisher(for: UIApplication.didReceiveMemoryWarningNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.enforceMemoryBudget(underMemoryPressure: true)
            }
            .store(in: &cancellables)
    }

    private func observeScreenCaptureAndScreenshots() {
        NotificationCenter.default
            .publisher(for: UIScreen.capturedDidChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.isScreenCaptured = UIScreen.main.isCaptured
            }
            .store(in: &cancellables)

        NotificationCenter.default
            .publisher(for: UIApplication.userDidTakeScreenshotNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                let inPrivateContext = self.isShowingTabSwitcher
                    ? (self.switcherSpace == .privateMode)
                    : (self.activeSpace == .privateMode)
                if inPrivateContext {
                    self.showToast("Chụp màn hình đã bị chặn trong tab ẩn danh")
                }
            }
            .store(in: &cancellables)
    }

    private func enforceMemoryBudget(underMemoryPressure: Bool) {
        let combined = allTabs
        let metas = combined.map {
            TabSnapshotMeta(id: $0.id, lastAccessedAt: $0.lastAccessedAt, hasURL: $0.url != nil)
        }
        let liveIDs = Set(combined.compactMap { $0.webController != nil ? $0.id : nil })
        let toSuspend = Set(
            memoryPolicy.tabIDsToSuspend(
                tabs: metas,
                activeTabID: activeTabID,
                liveTabIDs: liveIDs,
                underMemoryPressure: underMemoryPressure
            )
        )

        guard !toSuspend.isEmpty else { return }
        for tab in combined where toSuspend.contains(tab.id) {
            tab.suspendToSaveMemory()
            if underMemoryPressure {
                tab.thumbnail = nil
            }
        }
    }
}
