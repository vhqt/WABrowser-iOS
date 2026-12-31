import Combine
import Foundation
import SwiftUI
import UIKit
import WebKit

/// Represents a single browser tab in active session memory only.
/// Never persisted to disk (zero browsing history storage).
@MainActor
public final class BrowserTab: ObservableObject, Identifiable {
    public let id: UUID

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

    public init(id: UUID = UUID(), url: URL? = nil, title: String = "Tab mới") {
        self.id = id
        self.url = url
        self.title = title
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
        return domain.isEmpty ? "Tab mới" : domain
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

/// Central session coordinator for tabs, navigation, memory optimization, and Adblock state.
@MainActor
public final class BrowserStore: ObservableObject {
    @Published public private(set) var tabs: [BrowserTab] = []
    @Published public var activeTabID: UUID

    @Published public var adblockEnabled: Bool
    @Published public var searchEngine: SearchEngine
    @Published public var appearanceMode: AppearanceMode

    @Published public var isShowingTabSwitcher: Bool = false
    @Published public var isShowingSettings: Bool = false
    @Published public var isEditingAddressBar: Bool = false
    @Published public var addressInputText: String = ""
    @Published public var toastMessage: String?
    @Published public var activeJavaScriptDialog: JavaScriptDialogRequest?

    public let adblockService: AdblockService
    private let settingsStorage: BrowserSettingsStorage
    private let memoryPolicy: TabMemoryPolicy
    private var cancellables: Set<AnyCancellable> = []
    private var toastClearTask: Task<Void, Never>?

    public init(
        settingsStorage: BrowserSettingsStorage = BrowserSettingsStorage(),
        adblockService: AdblockService? = nil,
        memoryPolicy: TabMemoryPolicy = TabMemoryPolicy(maxLiveWebViews: 6)
    ) {
        let resolvedAdblockService = adblockService ?? AdblockService()
        self.settingsStorage = settingsStorage
        self.adblockService = resolvedAdblockService
        self.memoryPolicy = memoryPolicy

        let initialAdblock = settingsStorage.adblockEnabled
        self.adblockEnabled = initialAdblock
        self.searchEngine = settingsStorage.searchEngine
        self.appearanceMode = settingsStorage.appearanceMode

        let firstTab = BrowserTab()
        self.tabs = [firstTab]
        self.activeTabID = firstTab.id

        // Compile Adblock rules up front if enabled so the very first navigation is protected.
        resolvedAdblockService.prepareRules(enabled: initialAdblock)

        observeSystemMemoryWarnings()
    }

    public var activeTab: BrowserTab {
        if let found = tabs.first(where: { $0.id == activeTabID }) {
            return found
        }
        if let first = tabs.first {
            activeTabID = first.id
            return first
        }
        let fallback = BrowserTab()
        tabs = [fallback]
        activeTabID = fallback.id
        return fallback
    }

    public var tabCount: Int {
        tabs.count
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
        activeTab.webController?.goBack()
    }

    public func goForward() {
        activeTab.webController?.goForward()
    }

    public func reloadOrStop() {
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
        guard let url = activeTab.url else { return }
        UIPasteboard.general.string = url.absoluteString
        showToast("Đã sao chép địa chỉ")
    }

    public func pasteAndGo() {
        guard let pasted = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !pasted.isEmpty else {
            showToast("Bảng nhớ tạm đang trống")
            return
        }
        submitAddressBarInput(pasted)
    }

    // MARK: - Tab Management

    public func createNewTab(select: Bool = true, focusAddressBar: Bool = false) {
        captureThumbnailForActiveTab()
        activeTab.webController?.setMediaSuspended(true)

        let newTab = BrowserTab()
        tabs.append(newTab)
        if select {
            activeTabID = newTab.id
            isShowingTabSwitcher = false
            isEditingAddressBar = focusAddressBar
            addressInputText = ""
        }
        enforceMemoryBudget(underMemoryPressure: false)
    }

    public func openURLInNewTab(_ url: URL, switchToTab: Bool = false) {
        if switchToTab {
            captureThumbnailForActiveTab()
            activeTab.webController?.setMediaSuspended(true)
        }

        let newTab = BrowserTab(url: url, title: URLResolver.displayDomain(for: url))
        tabs.append(newTab)

        if switchToTab {
            activeTabID = newTab.id
            isShowingTabSwitcher = false
            loadURL(url, in: newTab)
        } else {
            // Keep background tab lightweight; mark ready to load immediately on first visit or warm-load if under budget.
            let liveCount = tabs.filter { $0.webController != nil }.count
            if liveCount < memoryPolicy.maxLiveWebViews {
                let controller = ensureWebController(for: newTab)
                controller.setMediaSuspended(true)
                controller.load(url: url)
            } else {
                newTab.isSuspended = true
            }
            showToast("Đã mở trong tab mới")
        }
        enforceMemoryBudget(underMemoryPressure: false)
    }

    public func selectTab(_ id: UUID) {
        guard let target = tabs.first(where: { $0.id == id }) else { return }

        if activeTabID != id {
            captureThumbnailForActiveTab()
            activeTab.webController?.setMediaSuspended(true)
            activeTabID = id
        }

        target.lastAccessedAt = Date()
        isShowingTabSwitcher = false
        isEditingAddressBar = false

        // Resume existing WKWebView without reloading, OR wake a memory-suspended tab restoring scroll offset.
        if let liveController = target.webController {
            liveController.setMediaSuspended(false)
            target.syncFromController()
        } else if let savedURL = target.url {
            let scrollY = target.savedScrollOffsetY
            loadURL(savedURL, in: target, restoreScrollY: scrollY)
        }

        enforceMemoryBudget(underMemoryPressure: false)
    }

    public func closeTab(_ id: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        let removed = tabs.remove(at: index)
        removed.teardown()

        if tabs.isEmpty {
            let fresh = BrowserTab()
            tabs = [fresh]
            activeTabID = fresh.id
            isShowingTabSwitcher = false
            return
        }

        if activeTabID == id {
            let nextIndex = min(index, tabs.count - 1)
            let nextTab = tabs[nextIndex]
            activeTabID = nextTab.id
            nextTab.lastAccessedAt = Date()
            if let liveController = nextTab.webController {
                liveController.setMediaSuspended(false)
            } else if let savedURL = nextTab.url {
                loadURL(savedURL, in: nextTab, restoreScrollY: nextTab.savedScrollOffsetY)
            }
        }
    }

    public func closeAllTabs() {
        for tab in tabs {
            tab.teardown()
        }
        let fresh = BrowserTab()
        tabs = [fresh]
        activeTabID = fresh.id
        isShowingTabSwitcher = false
        isEditingAddressBar = false
    }

    public func openTabSwitcher() {
        isEditingAddressBar = false
        captureThumbnailForActiveTab()
        isShowingTabSwitcher = true
    }

    // MARK: - Settings & Adblock

    public func setAdblockEnabled(_ enabled: Bool) {
        adblockEnabled = enabled
        settingsStorage.adblockEnabled = enabled

        let liveControllers = tabs.compactMap { $0.webController?.userContentController }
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
        case .background:
            // Suspend media across background tabs and trim excess live WebViews to stay friendly to iOS jetsam.
            for tab in tabs where tab.id != activeTabID {
                tab.webController?.setMediaSuspended(true)
            }
            if tabs.count > memoryPolicy.maxLiveWebViews {
                enforceMemoryBudget(underMemoryPressure: false)
            }
        case .active:
            activeTab.webController?.setMediaSuspended(false)
        case .inactive:
            break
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

    private func ensureWebController(for tab: BrowserTab) -> TabWebViewController {
        if let existing = tab.webController {
            return existing
        }

        let controller = TabWebViewController(
            adblockService: adblockService,
            adblockEnabled: adblockEnabled
        )

        controller.onStateChanged = { [weak tab] in
            tab?.syncFromController()
        }

        controller.onLoadError = { [weak tab] error in
            tab?.loadError = error
        }

        controller.onOpenInNewTab = { [weak self] newURL in
            self?.openURLInNewTab(newURL, switchToTab: false)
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
                // Recover gracefully without crashing or leaving a blank white canvas.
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

    private func enforceMemoryBudget(underMemoryPressure: Bool) {
        let metas = tabs.map {
            TabSnapshotMeta(id: $0.id, lastAccessedAt: $0.lastAccessedAt, hasURL: $0.url != nil)
        }
        let liveIDs = Set(tabs.compactMap { $0.webController != nil ? $0.id : nil })
        let toSuspend = Set(
            memoryPolicy.tabIDsToSuspend(
                tabs: metas,
                activeTabID: activeTabID,
                liveTabIDs: liveIDs,
                underMemoryPressure: underMemoryPressure
            )
        )

        guard !toSuspend.isEmpty else { return }
        for tab in tabs where toSuspend.contains(tab.id) {
            tab.suspendToSaveMemory()
            if underMemoryPressure {
                // Drop thumbnails on memory warning to immediately reclaim bitmap RAM.
                tab.thumbnail = nil
            }
        }
    }
}
