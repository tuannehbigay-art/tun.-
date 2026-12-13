import SwiftUI
import WebKit
import UniformTypeIdentifiers
import UIKit

@main
struct TunUnityFSApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

struct ContentView: View {
    @State private var exportURL: URL?
    @State private var showExporter = false

    var body: some View {
        WebAppView { fileName, data in
            let cleanedName = URL(fileURLWithPath: fileName).lastPathComponent
            let safeName = cleanedName.isEmpty ? "exported-file.bin" : cleanedName
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent(safeName)
            do {
                try data.write(to: destination, options: .atomic)
                exportURL = destination
                showExporter = true
            } catch {
                print("Unable to prepare export: \(error.localizedDescription)")
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .fileExporter(
            isPresented: $showExporter,
            document: exportURL.map { ExportedFile(url: $0) },
            contentType: .data,
            defaultFilename: exportURL?.lastPathComponent ?? "exported-file"
        ) { result in
            if case .failure(let error) = result {
                print("Export failed: \(error.localizedDescription)")
            }
        }
    }
}

struct ExportedFile: FileDocument {
    static var readableContentTypes: [UTType] { [.data] }
    let url: URL

    init(url: URL) {
        self.url = url
    }

    init(configuration: ReadConfiguration) throws {
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("imported-file-\(UUID().uuidString)")
        try (configuration.file.regularFileContents ?? Data()).write(to: destination, options: .atomic)
        self.url = destination
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        try FileWrapper(url: url, options: .immediate)
    }
}

struct WebAppView: UIViewRepresentable {
    let onSave: (String, Data) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSave: onSave)
    }

    func makeUIView(context: Context) -> WKWebView {
        let controller = WKUserContentController()
        controller.add(context.coordinator, name: "saveFile")

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = controller

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 9/255, green: 13/255, blue: 22/255, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsBackForwardNavigationGestures = false

        guard let htmlURL = Bundle.main.url(forResource: "index", withExtension: "html") else {
            assertionFailure("index.html is missing from the app bundle")
            return webView
        }
        webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKScriptMessageHandler {
        private let onSave: (String, Data) -> Void

        init(onSave: @escaping (String, Data) -> Void) {
            self.onSave = onSave
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.name == "saveFile",
                  let body = message.body as? [String: Any],
                  let name = body["name"] as? String,
                  let base64 = body["b64"] as? String,
                  let data = Data(base64Encoded: base64) else {
                return
            }
            DispatchQueue.main.async {
                self.onSave(name, data)
            }
        }
    }
}
