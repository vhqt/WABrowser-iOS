import SwiftUI

/// Root browser screen orchestrating the top Address Bar, active tab viewport (New Tab / WebView / Error),
/// bottom one-hand toolbar, Tab Switcher (Normal & Private), Settings sheet,
/// automatic Private Lock Shield, and safe JavaScript dialog presentation.
public struct BrowserRootView: View {
    @ObservedObject public var store: BrowserStore
    @State private var jsPromptInput: String = ""

    public init(store: BrowserStore) {
        self.store = store
    }

    public var body: some View {
        ZStack {
            ActiveTabChromeContainer(store: store, tab: store.activeTab)

            if store.isViewingLockedPrivateTab {
                PrivateLockOverlayView(store: store, showReturnToNormalButton: true)
                    .zIndex(10)
            } else if store.activeSpace == .privateMode && store.isScreenCaptured {
                ScreenRecordingBlockedOverlayView(
                    showReturnToNormalButton: true,
                    onReturnToNormal: { store.returnToNormalBrowsing() }
                )
                .zIndex(10)
            }
        }
        .fullScreenCover(isPresented: $store.isShowingTabSwitcher) {
            TabSwitcherView(store: store)
                .preferredColorScheme(store.preferredColorScheme)
        }
        .sheet(isPresented: $store.isShowingSettings) {
            SettingsView(
                store: store,
                adblockService: store.adblockService,
                privateAuthService: store.privateAuthService
            )
            .preferredColorScheme(store.preferredColorScheme)
        }
        .alert(
            store.activeJavaScriptDialog?.hostTitle ?? "Trang web",
            isPresented: Binding(
                get: { store.activeJavaScriptDialog != nil },
                set: { isPresented in
                    if !isPresented {
                        dismissActiveJSDialogAsCancel()
                    }
                }
            ),
            presenting: store.activeJavaScriptDialog
        ) { dialog in
            jsDialogButtons(for: dialog)
        } message: { dialog in
            Text(jsDialogMessage(for: dialog))
        }
        .onChange(of: store.activeJavaScriptDialog?.id) { _ in
            if case .prompt(_, let defaultText, _) = store.activeJavaScriptDialog?.kind {
                jsPromptInput = defaultText ?? ""
            } else {
                jsPromptInput = ""
            }
        }
    }

    @ViewBuilder
    private func jsDialogButtons(for dialog: JavaScriptDialogRequest) -> some View {
        switch dialog.kind {
        case .alert(_, let completion):
            Button("OK") {
                store.activeJavaScriptDialog = nil
                completion()
            }
        case .confirm(_, let completion):
            Button("Hủy", role: .cancel) {
                store.activeJavaScriptDialog = nil
                completion(false)
            }
            Button("Đồng ý") {
                store.activeJavaScriptDialog = nil
                completion(true)
            }
        case .prompt(_, _, let completion):
            TextField("Nhập nội dung", text: $jsPromptInput)
            Button("Hủy", role: .cancel) {
                store.activeJavaScriptDialog = nil
                completion(nil)
            }
            Button("OK") {
                let text = jsPromptInput
                store.activeJavaScriptDialog = nil
                completion(text)
            }
        }
    }

    private func jsDialogMessage(for dialog: JavaScriptDialogRequest) -> String {
        switch dialog.kind {
        case .alert(let msg, _), .confirm(let msg, _), .prompt(let msg, _, _):
            return msg
        }
    }

    private func dismissActiveJSDialogAsCancel() {
        guard let dialog = store.activeJavaScriptDialog else { return }
        store.activeJavaScriptDialog = nil
        switch dialog.kind {
        case .alert(_, let completion):
            completion()
        case .confirm(_, let completion):
            completion(false)
        case .prompt(_, _, let completion):
            completion(nil)
        }
    }
}

/// Observes the currently active `BrowserTab` directly so progress/title/loading updates
/// refresh only the active tab chrome without redrawing inactive tab state.
private struct ActiveTabChromeContainer: View {
    @ObservedObject var store: BrowserStore
    @ObservedObject var tab: BrowserTab

    private var shouldShowTopAddressBar: Bool {
        !tab.isNewTab || store.isEditingAddressBar
    }

    var body: some View {
        VStack(spacing: 0) {
            if shouldShowTopAddressBar {
                if tab.isPrivate {
                    SecureCaptureContainer(isProtected: true) {
                        AddressBarView(
                            tab: tab,
                            isEditing: $store.isEditingAddressBar,
                            inputText: $store.addressInputText,
                            onSubmit: { store.submitAddressBarInput($0) },
                            onReloadOrStop: { store.reloadOrStop() },
                            onCopyAddress: { store.copyActiveAddress() },
                            onPasteAndGo: { store.pasteAndGo() }
                        )
                    }
                    .frame(height: 58)
                } else {
                    AddressBarView(
                        tab: tab,
                        isEditing: $store.isEditingAddressBar,
                        inputText: $store.addressInputText,
                        onSubmit: { store.submitAddressBarInput($0) },
                        onReloadOrStop: { store.reloadOrStop() },
                        onCopyAddress: { store.copyActiveAddress() },
                        onPasteAndGo: { store.pasteAndGo() }
                    )
                }
            }

            ZStack(alignment: .bottom) {
                viewportContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let toast = store.toastMessage {
                    Text(toast)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.black.opacity(0.82))
                        )
                        .padding(.bottom, 12)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.18), value: store.toastMessage != nil)

            BottomToolbarView(
                tab: tab,
                tabCount: store.activeSpaceTabCount,
                isPrivateMode: store.activeSpace == .privateMode,
                onBack: { store.goBack() },
                onForward: { store.goForward() },
                onNewTab: { store.createNewTab(select: true, focusAddressBar: false) },
                onNewPrivateTab: { store.createNewPrivateTab(select: true, focusAddressBar: false) },
                onCloseCurrentTab: { store.closeActiveTab() },
                onShowTabs: { store.openTabSwitcher() },
                onShowSettings: {
                    store.isEditingAddressBar = false
                    store.isShowingSettings = true
                }
            )
        }
        .background(WATheme.primaryBackground.ignoresSafeArea())
    }

    @ViewBuilder
    private var viewportContent: some View {
        if let error = tab.loadError {
            if tab.isPrivate {
                SecureCaptureContainer(isProtected: true) {
                    WebErrorView(error: error) {
                        store.reloadOrStop()
                    }
                }
            } else {
                WebErrorView(error: error) {
                    store.reloadOrStop()
                }
            }
        } else if tab.isNewTab {
            if tab.isPrivate {
                SecureCaptureContainer(isProtected: true) {
                    NewTabView(
                        isPrivate: true,
                        onTapSearchBar: {
                            store.addressInputText = ""
                            store.isEditingAddressBar = true
                        },
                        onPasteAndGo: {
                            store.pasteAndGo()
                        }
                    )
                }
            } else {
                NewTabView(
                    isPrivate: false,
                    onTapSearchBar: {
                        store.addressInputText = ""
                        store.isEditingAddressBar = true
                    },
                    onPasteAndGo: {
                        store.pasteAndGo()
                    }
                )
            }
        } else if let controller = tab.webController {
            WebViewContainerView(webView: controller.webView, isProtected: tab.isPrivate)
        } else {
            VStack(spacing: 12) {
                ProgressView()
                    .tint(tab.isPrivate ? WATheme.privateAccent : WATheme.accent)
                Text("Đang khôi phục trang...")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WATheme.primaryBackground)
        }
    }
}
