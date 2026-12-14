import SwiftUI
import WebKit
import UniformTypeIdentifiers

@main
struct TunUnityFSApp: App {
    var body: some Scene {
        WindowGroup {
            WebContainerView()
                .ignoresSafeArea(.container, edges: .bottom)
        }
    }
}

struct WebContainerView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> WebViewController {
        return WebViewController()
    }
    func updateUIViewController(_ uiViewController: WebViewController, context: Context) {}
}

class WebViewController: UIViewController, WKScriptMessageHandler, WKUIDelegate, UIDocumentPickerDelegate {
    var webView: WKWebView!
    var pendingExportURL: URL?

    override func viewDidLoad() {
        super.viewDidLoad()
        let bgColor = UIColor(red: 9/255, green: 13/255, blue: 22/255, alpha: 1)
        view.backgroundColor = bgColor

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.userContentController.add(self, name: "saveFile")

        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.uiDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = bgColor
        webView.scrollView.backgroundColor = bgColor
        view.addSubview(webView)

        loadBundledHTML()
    }

    private func loadBundledHTML() {
        let candidateURL = Bundle.main.url(forResource: "index", withExtension: "html")
            ?? Bundle.main.urls(forResourcesWithExtension: "html", subdirectory: nil)?.first

        if let htmlURL = candidateURL,
           let htmlString = try? String(contentsOf: htmlURL, encoding: .utf8),
           !htmlString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            webView.loadHTMLString(htmlString, baseURL: htmlURL.deletingLastPathComponent())
        } else {
            let files = (try? FileManager.default.contentsOfDirectory(atPath: Bundle.main.bundlePath))?.joined(separator: ", ") ?? "none"
            let errHTML = """
            <html><body style="background:#090D16;color:#F87171;font-family:-apple-system;padding:24px;">
            <h3>Không tìm thấy nội dung index.html</h3>
            <p style="color:#94A3B8;font-size:13px;">Files trong app bundle: \(files)</p>
            </body></html>
            """
            webView.loadHTMLString(errHTML, baseURL: nil)
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "saveFile",
              let dict = message.body as? [String: Any],
              let name = dict["name"] as? String,
              let b64 = dict["b64"] as? String,
              let data = Data(base64Encoded: b64) else { return }

        let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: tmpURL, options: .atomic)
            pendingExportURL = tmpURL
            let picker = UIDocumentPickerViewController(forExporting: [tmpURL], asCopy: true)
            picker.delegate = self
            present(picker, animated: true)
        } catch {
            print("Export error: \(error)")
        }
    }
}
