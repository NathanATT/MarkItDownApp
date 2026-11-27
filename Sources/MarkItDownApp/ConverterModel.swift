import Foundation
import AppKit

enum JobStatus: Equatable {
    case queued
    case converting
    case done
    case failed(String)
}

struct Job: Identifiable, Equatable {
    let id = UUID()
    let source: String      // a file path, or a web address
    let isURL: Bool
    var status: JobStatus = .queued
    var markdown: String = ""
    var savedTo: URL?

    var displayName: String {
        isURL ? source : (source as NSString).lastPathComponent
    }

    var suggestedFileName: String {
        if isURL {
            let host = URL(string: source)?.host ?? "page"
            return host + ".md"
        }
        let base = ((source as NSString).lastPathComponent as NSString).deletingPathExtension
        return base + ".md"
    }
}

@MainActor
final class ConverterModel: ObservableObject {
    @Published var jobs: [Job] = []
    @Published var selection: Job.ID?

    @Published var saveNextToOriginal: Bool {
        didSet { UserDefaults.standard.set(saveNextToOriginal, forKey: "saveNextToOriginal") }
    }

    @Published var customToolPath: String {
        didSet {
            UserDefaults.standard.set(customToolPath, forKey: "customToolPath")
            resolvedTool = nil
        }
    }

    private var resolvedTool: String?
    private var isProcessing = false

    /// File types MarkItDown can convert. Used when scanning dropped folders.
    static let supportedExtensions: Set<String> = [
        "pdf", "docx", "pptx", "xlsx", "xls", "doc", "ppt",
        "html", "htm", "csv", "json", "xml", "epub", "txt", "rtf",
        "jpg", "jpeg", "png", "gif", "bmp", "tiff", "webp",
        "wav", "mp3", "m4a", "msg", "zip", "ipynb"
    ]

    init() {
        let defaults = UserDefaults.standard
        saveNextToOriginal = defaults.object(forKey: "saveNextToOriginal") as? Bool ?? true
        customToolPath = defaults.string(forKey: "customToolPath") ?? ""
    }

    var selectedJob: Job? {
        jobs.first { $0.id == selection }
    }

    var toolStatus: String {
        if let tool = locateTool() {
            return "Using \(tool)"
        }
        return "markitdown wasn't found. Install it with `uv tool install 'markitdown[all]'` or `pipx install 'markitdown[all]'`, or enter its full path above."
    }

    // MARK: - Adding work

    func add(urls: [URL]) {
        for url in urls {
            if url.isFileURL {
                if isDirectory(url) {
                    for file in scan(folder: url) {
                        enqueue(source: file.path, isURL: false)
                    }
                } else {
                    enqueue(source: url.path, isURL: false)
                }
            } else if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
                enqueue(source: url.absoluteString, isURL: true)
            }
        }
        processQueue()
    }

    func addWebAddress(_ text: String) {
        var address = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !address.isEmpty else { return }
        let lower = address.lowercased()
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            address = "https://" + address
        }
        enqueue(source: address, isURL: true)
        processQueue()
    }

    func retry(_ id: Job.ID) {
        guard let i = jobs.firstIndex(where: { $0.id == id }), jobs[i].status != .converting else { return }
        jobs[i].status = .queued
        jobs[i].markdown = ""
        jobs[i].savedTo = nil
        processQueue()
    }

    func remove(_ id: Job.ID) {
        jobs.removeAll { $0.id == id && $0.status != .converting }
        if selection == id { selection = jobs.first?.id }
    }

    func clearAll() {
        jobs.removeAll { $0.status != .converting }
        selection = jobs.first?.id
    }

    private func enqueue(source: String, isURL: Bool) {
        let job = Job(source: source, isURL: isURL)
        jobs.append(job)
        if selection == nil { selection = job.id }
    }

    private func isDirectory(_ url: URL) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
    }

    private func scan(folder: URL) -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }

        var result: [URL] = []
        for case let url as URL in enumerator
        where Self.supportedExtensions.contains(url.pathExtension.lowercased()) {
            result.append(url)
        }
        return result.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    // MARK: - Converting (one at a time)

    private func processQueue() {
        guard !isProcessing,
              let index = jobs.firstIndex(where: { $0.status == .queued }) else { return }

        guard let tool = locateTool() else {
            for i in jobs.indices where jobs[i].status == .queued {
                jobs[i].status = .failed("markitdown wasn't found. Install it, or set its path in Settings (⌘,).")
            }
            return
        }

        isProcessing = true
        jobs[index].status = .converting
        let job = jobs[index]
        let save = saveNextToOriginal

        Task.detached(priority: .userInitiated) {
            let result = Converter.run(tool: tool, source: job.source)
            await self.finish(jobID: job.id, result: result, save: save)
        }
    }

    private func finish(jobID: UUID, result: Result<String, ConversionError>, save: Bool) {
        isProcessing = false

        if let i = jobs.firstIndex(where: { $0.id == jobID }) {
            switch result {
            case .success(let markdown):
                jobs[i].markdown = markdown
                jobs[i].status = .done
                if save && !jobs[i].isURL {
                    do {
                        jobs[i].savedTo = try writeNextToOriginal(markdown, source: jobs[i].source)
                    } catch {
                        jobs[i].status = .failed("Converted, but couldn't save: \(error.localizedDescription)")
                    }
                }
            case .failure(let error):
                jobs[i].status = .failed(error.message)
            }
        }

        processQueue()
    }

    private func writeNextToOriginal(_ markdown: String, source: String) throws -> URL {
        let src = URL(fileURLWithPath: source)
        var out = src.deletingPathExtension().appendingPathExtension("md")
        if out.path == src.path {
            out = src.deletingPathExtension().appendingPathExtension("converted.md")
        }
        try markdown.write(to: out, atomically: true, encoding: .utf8)
        return out
    }

    // MARK: - Finding the markitdown command

    /// Apps launched from Finder don't see your shell's PATH, so look in the usual places,
    /// then ask your login shell as a last resort.
    func locateTool() -> String? {
        if let tool = resolvedTool { return tool }

        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        var candidates: [String] = []
        if !customToolPath.isEmpty {
            candidates.append((customToolPath as NSString).expandingTildeInPath)
        }
        candidates += [
            "\(home)/.local/bin/markitdown",
            "/opt/homebrew/bin/markitdown",
            "/usr/local/bin/markitdown"
        ]

        if let found = candidates.first(where: { fm.isExecutableFile(atPath: $0) }) {
            resolvedTool = found
            return found
        }
        if let found = Converter.findWithLoginShell("markitdown") {
            resolvedTool = found
            return found
        }
        return nil
    }
}
