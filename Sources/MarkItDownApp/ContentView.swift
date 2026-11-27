import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var model: ConverterModel
    @AppStorage(AppTheme.storageKey) private var theme: AppTheme = .eggy
    @State private var webAddress = ""
    @State private var dropTargeted = false

    private var eggy: Bool { theme == .eggy }

    var body: some View {
        HSplitView {
            sidebar
                .frame(minWidth: 260, idealWidth: 300, maxWidth: 440)
            detail
                .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
                .background(eggy ? Eggy.cream : Color.clear)
        }
        .navigationTitle(theme.appTitle)
        .tint(eggy ? Eggy.beak : nil)
        .fontDesign(eggy ? .rounded : nil)
        .onAppear { theme.applyToApp() }
        .onChange(of: theme) { $0.applyToApp() }
        .toolbar {
            ToolbarItemGroup {
                Toggle(isOn: $model.saveNextToOriginal) {
                    Label("Save .md next to originals", systemImage: "square.and.arrow.down.on.square")
                }
                .help("Automatically save a .md file beside each converted file")

                Button(action: openFiles) {
                    Label("Add Files", systemImage: "plus")
                }
                .help("Choose files or folders to convert (⌘O)")
                .keyboardShortcut("o")

                Button(action: model.clearAll) {
                    Label("Clear", systemImage: "trash")
                }
                .help("Clear the list")
                .disabled(model.jobs.isEmpty)
            }
        }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        VStack(spacing: 0) {
            if eggy {
                EggyBanner()
            }

            HStack {
                TextField(eggy ? "Paste a web address for Eggy…" : "Paste a web address…", text: $webAddress)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(convertWebAddress)
                Button("Convert", action: convertWebAddress)
                    .eggyProminent(eggy)
                    .disabled(webAddress.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(10)

            Divider()

            if model.jobs.isEmpty {
                DropZone(targeted: dropTargeted, eggy: eggy, onChoose: openFiles)
            } else {
                List(selection: $model.selection) {
                    ForEach(model.jobs) { job in
                        JobRow(job: job, eggy: eggy)
                            .tag(job.id)
                            .contextMenu { rowMenu(for: job) }
                    }
                }
                .scrollContentBackground(eggy ? .hidden : .automatic)
                .overlay {
                    if dropTargeted {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.accentColor, lineWidth: 3)
                            .padding(4)
                            .allowsHitTesting(false)
                    }
                }
            }
        }
        .background(eggy ? Eggy.butter.opacity(0.45) : Color.clear)
        .dropDestination(for: URL.self) { urls, _ in
            model.add(urls: urls)
            return !urls.isEmpty
        } isTargeted: { dropTargeted = $0 }
    }

    @ViewBuilder
    private func rowMenu(for job: Job) -> some View {
        if !job.isURL {
            Button("Show Original in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: job.source)])
            }
        }
        if let saved = job.savedTo {
            Button("Show Markdown in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([saved])
            }
        }
        if !job.markdown.isEmpty {
            Button("Copy Markdown") { copy(job.markdown) }
        }
        Divider()
        Button("Convert Again") { model.retry(job.id) }
            .disabled(job.status == .converting)
        Button("Remove") { model.remove(job.id) }
            .disabled(job.status == .converting)
    }

    // MARK: Detail

    @ViewBuilder
    private var detail: some View {
        if let job = model.selectedJob {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text(job.displayName)
                        .font(.headline)
                        .foregroundStyle(eggy ? Eggy.brown : .primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    if let saved = job.savedTo {
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([saved])
                        } label: {
                            Label("Show in Finder", systemImage: "folder")
                        }
                    }
                    Button { copy(job.markdown) } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                    }
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                    .disabled(job.markdown.isEmpty)

                    Button { saveAs(job) } label: {
                        Label("Save As…", systemImage: "square.and.arrow.down")
                    }
                    .eggyProminent(eggy)
                    .keyboardShortcut("s")
                    .disabled(job.markdown.isEmpty)
                }
                .padding(10)

                if !eggy { Divider() }

                if !job.markdown.isEmpty {
                    MarkdownTextView(text: job.markdown, eggy: eggy)
                        .eggyCard(eggy)
                } else {
                    statusPanel(for: job)
                }
            }
        } else if eggy {
            VStack(spacing: 12) {
                EggyImage(.llama, height: 220)
                Text("Eggy's saddled up and ready")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Eggy.brown)
                Text("Pick a file and its Markdown will trot over here.")
                    .foregroundStyle(Eggy.brown.opacity(0.7))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 8) {
                Image(systemName: "doc.text")
                    .font(.system(size: 40))
                    .foregroundStyle(.tertiary)
                Text("Converted Markdown will appear here")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func statusPanel(for job: Job) -> some View {
        VStack(spacing: 12) {
            if eggy {
                eggyStatus(for: job)
            } else {
                classicStatus(for: job)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func classicStatus(for job: Job) -> some View {
        switch job.status {
        case .queued:
            Image(systemName: "clock").font(.system(size: 32)).foregroundStyle(.secondary)
            Text("Waiting…").foregroundStyle(.secondary)
        case .converting:
            ProgressView()
            Text("Converting…").foregroundStyle(.secondary)
        case .failed(let message):
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 32))
                .foregroundStyle(.orange)
            errorText(message)
            Button("Try Again") { model.retry(job.id) }
        case .done:
            Text("The file converted, but contained no text.").foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func eggyStatus(for job: Job) -> some View {
        switch job.status {
        case .queued:
            EggyImage(.tophat, height: 140)
            Text("Eggy will get to this one next")
                .font(.headline)
                .foregroundStyle(Eggy.brown)
        case .converting:
            FlyingEggy()
            Text("Eggy is flying your file over…")
                .font(.headline)
                .foregroundStyle(Eggy.brown)
            ProgressView().controlSize(.small)
        case .failed(let message):
            EggyImage(.no, height: 170)
            errorText(message)
                .foregroundStyle(Eggy.brown)
            Button("Try Again") { model.retry(job.id) }
                .buttonStyle(.borderedProminent)
                .tint(Eggy.tulip)
        case .done:
            EggyImage(.tophat, height: 140)
            Text("Eggy looked everywhere, but this file had no text.")
                .foregroundStyle(Eggy.brown)
        }
    }

    private func errorText(_ message: String) -> some View {
        Text(message)
            .multilineTextAlignment(.center)
            .textSelection(.enabled)
            .frame(maxWidth: 420)
    }

    // MARK: Actions

    private func convertWebAddress() {
        model.addWebAddress(webAddress)
        webAddress = ""
    }

    private func openFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.prompt = "Convert"
        if panel.runModal() == .OK {
            model.add(urls: panel.urls)
        }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func saveAs(_ job: Job) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.nameFieldStringValue = job.suggestedFileName
        if !job.isURL {
            panel.directoryURL = URL(fileURLWithPath: job.source).deletingLastPathComponent()
        }
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try job.markdown.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                NSAlert(error: error).runModal()
            }
        }
    }
}

// MARK: - Pieces

struct DropZone: View {
    let targeted: Bool
    let eggy: Bool
    let onChoose: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            if eggy {
                EggyImage(.tulips, height: 150)
                    .scaleEffect(targeted ? 1.08 : 1)
                    .rotationEffect(.degrees(targeted ? -4 : 0))
                    .animation(.spring(response: 0.35, dampingFraction: 0.55), value: targeted)
                Text(targeted ? "Ooh, for me?" : "Drop files for Eggy!")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Eggy.brown)
            } else {
                Image(systemName: "arrow.down.doc")
                    .font(.system(size: 40))
                    .foregroundStyle(targeted ? Color.accentColor : .secondary)
                Text("Drop files or folders here")
                    .font(.headline)
            }
            Text("PDF, Word, PowerPoint, Excel, HTML, images and more")
                .font(.caption)
                .foregroundStyle(eggy ? Eggy.brown.opacity(0.7) : .secondary)
                .multilineTextAlignment(.center)
            Button("Choose Files…", action: onChoose)
                .eggyProminent(eggy)
                .padding(.top, 4)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: eggy ? 18 : 12, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: eggy ? 2.5 : 2, dash: eggy ? [8, 6] : [6]))
                .foregroundStyle(borderColor)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(eggy ? Eggy.paper.opacity(targeted ? 0.9 : 0.6) : .clear)
                )
                .padding(12)
        )
    }

    private var borderColor: Color {
        if eggy { return targeted ? Eggy.beak : Eggy.yolk }
        return targeted ? Color.accentColor : Color.secondary.opacity(0.4)
    }
}

struct JobRow: View {
    let job: Job
    var eggy: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            statusIcon
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(job.displayName)
                    .foregroundStyle(eggy ? Eggy.brown : .primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if case .failed(let message) = job.status {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(eggy ? Eggy.tulip : .red)
                        .lineLimit(2)
                } else if let saved = job.savedTo {
                    Text("Saved as \(saved.lastPathComponent)")
                        .font(.caption)
                        .foregroundStyle(eggy ? Eggy.brown.opacity(0.65) : .secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch job.status {
        case .queued:
            Image(systemName: "clock").foregroundStyle(eggy ? Eggy.ribbon : .secondary)
        case .converting:
            ProgressView().controlSize(.small)
        case .done:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(eggy ? Eggy.leaf : .green)
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(eggy ? Eggy.tulip : .orange)
        }
    }
}

/// A fast, read-only, selectable text view (handles very large documents better than SwiftUI Text).
struct MarkdownTextView: NSViewRepresentable {
    let text: String
    var eggy: Bool = false

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        if let textView = scrollView.documentView as? NSTextView {
            textView.isEditable = false
            textView.isSelectable = true
            textView.isRichText = false
            textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
            textView.textContainerInset = NSSize(width: 12, height: 12)
            textView.string = text
            applyColors(scrollView, textView)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        if textView.string != text {
            textView.string = text
            textView.scrollToBeginningOfDocument(nil)
        }
        applyColors(scrollView, textView)
    }

    private func applyColors(_ scrollView: NSScrollView, _ textView: NSTextView) {
        let background: NSColor = eggy ? Eggy.paperNS : .textBackgroundColor
        textView.backgroundColor = background
        scrollView.backgroundColor = background
        textView.textColor = eggy ? Eggy.brownNS : .textColor
        textView.textContainerInset = eggy ? NSSize(width: 18, height: 16) : NSSize(width: 12, height: 12)
    }
}

struct SettingsView: View {
    @EnvironmentObject var model: ConverterModel
    @AppStorage(AppTheme.storageKey) private var theme: AppTheme = .eggy

    var body: some View {
        Form {
            Picker("Theme:", selection: $theme) {
                ForEach(AppTheme.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .fixedSize()
            Toggle("Save a .md file next to each converted file", isOn: $model.saveNextToOriginal)
            TextField("markitdown location:", text: $model.customToolPath, prompt: Text("Find automatically"))
            Text(model.toolStatus)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(width: 520)
    }
}
