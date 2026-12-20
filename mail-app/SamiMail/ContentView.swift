import SwiftUI
import WebKit

struct MailProvider: Identifiable {
    let id = UUID()
    let name: String
    let subtitle: String
    let urlString: String
    let symbol: String
    let color: Color
}

final class BrowserModel: NSObject, ObservableObject, WKNavigationDelegate {
    let webView: WKWebView
    @Published var currentURLString = ""
    @Published var pageTitle = ""
    @Published var isLoading = false
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var desktopMode = false

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.allowsBackForwardNavigationGestures = true
    }

    func load(_ urlString: String) {
        var text = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains("://") { text = "https://" + text }
        guard let url = URL(string: text) else { return }
        webView.load(URLRequest(url: url))
    }

    func goBack() { webView.goBack() }
    func goForward() { webView.goForward() }
    func reload() { webView.reload() }
    func stop() { webView.stopLoading() }

    func toggleDesktopMode() {
        desktopMode.toggle()
        webView.customUserAgent = desktopMode
            ? "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
            : nil
        webView.reload()
    }

    func clearData() {
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        WKWebsiteDataStore.default().removeData(ofTypes: types,
                                                modifiedSince: .distantPast) {}
    }

    private func syncState() {
        currentURLString = webView.url?.absoluteString ?? ""
        pageTitle = webView.title ?? ""
        isLoading = webView.isLoading
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        syncState()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        syncState()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        syncState()
    }

    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        syncState()
    }
}

struct WebViewContainer: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct ContentView: View {
    @StateObject private var browser = BrowserModel()
    @State private var showingHome = true
    @State private var addressText = ""
    @State private var showingClearConfirm = false

    private let providers: [MailProvider] = [
        MailProvider(name: "Gmail", subtitle: "بريد Google",
                     urlString: "https://mail.google.com",
                     symbol: "envelope.fill", color: .red),
        MailProvider(name: "Outlook", subtitle: "بريد Microsoft",
                     urlString: "https://outlook.live.com/mail/",
                     symbol: "envelope.fill", color: .blue),
        MailProvider(name: "iCloud Mail", subtitle: "بريد Apple",
                     urlString: "https://www.icloud.com/mail",
                     symbol: "icloud.fill", color: .cyan),
        MailProvider(name: "Yahoo Mail", subtitle: "بريد Yahoo",
                     urlString: "https://mail.yahoo.com",
                     symbol: "envelope.fill", color: .purple),
        MailProvider(name: "Proton Mail", subtitle: "بريد مشفّر",
                     urlString: "https://mail.proton.me",
                     symbol: "lock.shield.fill", color: .indigo)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if showingHome {
                    homeView
                } else {
                    addressBar
                    if browser.isLoading {
                        ProgressView()
                            .progressViewStyle(.linear)
                    }
                    WebViewContainer(webView: browser.webView)
                        .ignoresSafeArea(edges: .bottom)
                }
            }
            .navigationTitle(showingHome ? "Sami Mail" : (browser.pageTitle.isEmpty ? "Sami Mail" : browser.pageTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingHome = true
                    } label: {
                        Label("الرئيسية", systemImage: "house.fill")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            browser.toggleDesktopMode()
                            showingHome = false
                        } label: {
                            Label(browser.desktopMode ? "وضع الكمبيوتر" : "وضع الكمبيوتر",
                                  systemImage: browser.desktopMode ? "iphone" : "desktopcomputer")
                        }
                        Button(role: .destructive) {
                            showingClearConfirm = true
                        } label: {
                            Label("تسجيل الخروج ومسح البيانات", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button { browser.goBack() } label: {
                        Image(systemName: "chevron.backward")
                    }
                    .disabled(!browser.canGoBack || showingHome)

                    Button { browser.goForward() } label: {
                        Image(systemName: "chevron.forward")
                    }
                    .disabled(!browser.canGoForward || showingHome)

                    Spacer()

                    if browser.isLoading {
                        Button { browser.stop() } label: {
                            Image(systemName: "xmark")
                        }
                    } else {
                        Button { browser.reload() } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .disabled(showingHome)
                    }
                }
            }
            .confirmationDialog("مسح بيانات التصفح وتسجيل الخروج من كل الحسابات؟",
                                isPresented: $showingClearConfirm,
                                titleVisibility: .visible) {
                Button("مسح الكل", role: .destructive) {
                    browser.clearData()
                    showingHome = true
                }
                Button("إلغاء", role: .cancel) {}
            }
            .onChange(of: browser.currentURLString) { _, newValue in
                addressText = newValue
            }
        }
    }

    private var homeView: some View {
        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 10) {
                    Image(systemName: "envelope.circle.fill")
                        .font(.system(size: 76))
                        .foregroundStyle(.blue)
                    Text("Sami Mail")
                        .font(.largeTitle.bold())
                    Text("متصفح بريدك الإلكتروني في مكان واحد")
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 28)

                VStack(spacing: 12) {
                    ForEach(providers) { provider in
                        Button {
                            browser.load(provider.urlString)
                            showingHome = false
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: provider.symbol)
                                    .font(.title2)
                                    .foregroundStyle(.white)
                                    .frame(width: 50, height: 50)
                                    .background(provider.color)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(provider.name)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text(provider.subtitle)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.forward")
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(14)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text("تسجيل الدخول يتم في صفحة مزوّد البريد الرسمية، والتطبيق لا يحفظ كلمة سرك ولا يقرأ رسائلك.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 30)
        }
    }

    private var addressBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("عنوان الموقع", text: $addressText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .submitLabel(.go)
                .onSubmit {
                    browser.load(addressText)
                }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
