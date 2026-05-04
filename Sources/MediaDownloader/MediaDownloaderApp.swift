import SwiftUI
import AppKit
private enum AppWindowMetrics {
    static let minWidth: CGFloat = 458
    static let defaultWidth: CGFloat = 458
    static let minHeight: CGFloat = 601
}

private final class WindowSizeModel: ObservableObject {
    @Published var size: CGSize = CGSize(width: AppWindowMetrics.defaultWidth, height: AppWindowMetrics.minHeight)

    var formattedSize: String {
        "Window: \(Int(size.width.rounded())) × \(Int(size.height.rounded()))"
    }
}

@main
struct MediaDownloaderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var windowSizeModel = WindowSizeModel()

    init() {
        AppArtwork.installApplicationIcon()
    }

    var body: some Scene {
        WindowGroup {
            DownloaderView()
                .environmentObject(windowSizeModel)
                .background(WindowConfigurator(windowSizeModel: windowSizeModel))
                .frame(minWidth: AppWindowMetrics.minWidth, minHeight: AppWindowMetrics.minHeight)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            TextEditingCommands()
        }
    }
}

private struct WindowConfigurator: NSViewRepresentable {
    @ObservedObject var windowSizeModel: WindowSizeModel

    final class Coordinator {
        var configuredWindowNumbers = Set<Int>()
        var resizeObserver: NSObjectProtocol?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            configureWindow(for: view, coordinator: context.coordinator)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            configureWindow(for: nsView, coordinator: context.coordinator)
        }
    }

    private func configureWindow(for view: NSView, coordinator: Coordinator) {
        guard let window = view.window else { return }

        window.minSize = NSSize(width: AppWindowMetrics.minWidth, height: AppWindowMetrics.minHeight)
        let newSize = window.frame.size
        if windowSizeModel.size != newSize {
            windowSizeModel.size = newSize
        }

        if coordinator.resizeObserver == nil {
            coordinator.resizeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification,
                object: window,
                queue: .main
            ) { _ in
                windowSizeModel.size = window.frame.size
            }
        }

        guard coordinator.configuredWindowNumbers.insert(window.windowNumber).inserted else { return }
        guard window.frame.width > AppWindowMetrics.defaultWidth else { return }

        var frame = window.frame
        let widthDelta = frame.width - AppWindowMetrics.defaultWidth
        frame.size.width = AppWindowMetrics.defaultWidth
        frame.origin.x += widthDelta / 2
        window.setFrame(frame, display: true)
    }
}

@available(iOS 13.0, *)
private struct DownloaderView: View {
    @StateObject private var viewModel = DownloadViewModel()
    @EnvironmentObject private var windowSizeModel: WindowSizeModel
    @State private var isLogExpanded = false

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.leading, 72)
                .padding(.trailing, 16)
                .padding(.vertical, 14)
            
            VStack(alignment: .leading, spacing: 10) {
                Text("Video URL")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
                
                urlCard
                
                downloadButton
                    .padding(.top, 8)
            }
            .padding(.horizontal, 24)
            
            Spacer()
            
            debugConsole
            
            statusBar
        }
        .background(Color(red: 0.12, green: 0.12, blue: 0.12))
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 40, height: 40)
                    Image(systemName: "arrow.down")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                }
                
                Text("Video Downloader")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
            }
            
            Spacer()
            
            Button(action: { /* settings */ }) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .buttonStyle(.plain)
        }
    }

    private var urlCard: some View {
        VStack(spacing: 0) {
            urlInputRow
            
            Divider()
                .background(Color.white.opacity(0.08))
            
            controlsRow
            
            Divider()
                .background(Color.white.opacity(0.08))
            
            saveToRow
        }
        .background(Color.white.opacity(0.04))
        .cornerRadius(20)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .disabled(viewModel.isRunning)
    }

    private var urlInputRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "link")
                .font(.system(size: 18))
                .foregroundStyle(.white.opacity(0.6))
            
            TextField("Paste URL here...", text: $viewModel.urlText)
                .textFieldStyle(.plain)
                .font(.system(size: 17))
                .foregroundStyle(.white)
        }
        .padding(18)
    }

    private var controlsRow: some View {
        HStack(spacing: 12) {
            // Segmented Toggle
            HStack(spacing: 0) {
                Button(action: { 
                    if viewModel.selectedPreset.arguments.contains("--extract-audio") {
                        viewModel.selectedPreset = .mp4_1080 
                    }
                }) {
                    Text("Video")
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(!viewModel.selectedPreset.arguments.contains("--extract-audio") ? Color.blue : Color.clear)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
                
                Button(action: { 
                    if !viewModel.selectedPreset.arguments.contains("--extract-audio") {
                        viewModel.selectedPreset = .audioMP3 
                    }
                }) {
                    Text("Audio")
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(viewModel.selectedPreset.arguments.contains("--extract-audio") ? Color.blue : Color.clear)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
            .background(Color.white.opacity(0.08))
            .cornerRadius(10)
            .padding(4)
            
            Spacer()
            
            // Format Dropdown
            HStack(spacing: 10) {
                Text("Format")
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.6))
                
                Menu {
                    let isAudioTab = viewModel.selectedPreset.isAudio
                    ForEach(DownloadPreset.allCases.filter { $0.isAudio == isAudioTab }) { preset in
                        Button(preset.label) {
                            viewModel.selectedPreset = preset
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text(viewModel.selectedPreset.shortLabel)
                            .font(.system(size: 15, weight: .medium))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 12))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(10)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    private var saveToRow: some View {
        HStack {
            Text("Save to")
                .font(.system(size: 15))
                .foregroundStyle(.white.opacity(0.6))
            
            Spacer()
            
            Button(action: viewModel.chooseDestination) {
                Text(viewModel.destinationFolder.lastPathComponent)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.blue)
            }
            .buttonStyle(.plain)
        }
        .padding(18)
    }

    private var downloadButton: some View {
        Button(action: viewModel.startDownload) {
            ZStack(alignment: .leading) {
                // Background Base
                RoundedRectangle(cornerRadius: 20)
                    .fill(viewModel.isRunning ? Color.white.opacity(0.12) : 
                          (viewModel.urlText.isEmpty ? Color.white.opacity(0.15) : Color.white.opacity(0.85)))
                
                // Progress Fill Overlay
                if viewModel.isRunning, let fraction = viewModel.progressFraction {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color.blue)
                        .scaleEffect(x: CGFloat(fraction), y: 1.0, anchor: .leading)
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: fraction)
                }
                
                // Main Content
                HStack(spacing: 12) {
                    if viewModel.isRunning {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    } else {
                        Image(systemName: viewModel.urlText.isEmpty ? "arrow.down.circle" : "arrow.down.circle.fill")
                            .font(.system(size: 24, weight: .semibold))
                    }
                    
                    VStack(alignment: .center, spacing: 2) {
                        Text(buttonMainTitle)
                            .font(.system(size: 18, weight: .bold))
                        
                        if viewModel.isRunning && !viewModel.speedText.isEmpty {
                            Text("\(viewModel.speedText) • \(viewModel.etaText)")
                                .font(.system(size: 12, weight: .medium))
                                .opacity(0.9)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .foregroundStyle(viewModel.isRunning ? .white : (viewModel.urlText.isEmpty ? .white.opacity(0.4) : .black))
            }
            .frame(height: 54)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isRunning || viewModel.urlText.isEmpty)
    }

    private var buttonMainTitle: String {
        guard viewModel.isRunning else { return "Download" }

        let downloadingStatuses: Set<String> = ["Downloading"]
        if downloadingStatuses.contains(viewModel.statusText) {
            return "Download \(viewModel.progressText)"
        } else if let fraction = viewModel.progressFraction, fraction > 0 {
            return "\(viewModel.statusText) \(viewModel.progressText)"
        } else {
            return viewModel.statusText + "..."
        }
    }

    @available(iOS 15.0, *)
    private var debugConsole: some View {
        VStack(spacing: 0) {
            Button(action: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { 
                    isLogExpanded.toggle() 
                }
            }) {
                HStack(spacing: 12) {
                    Image(systemName: isLogExpanded ? "chevron.down" : "chevron.up")
                        .font(.system(size: 14, weight: .bold))
                    Text("Show Debug Console")
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                }
                .padding(18)
                .foregroundStyle(.white.opacity(0.8))
            }
            .buttonStyle(.plain)
            
            if isLogExpanded {
                ScrollView {
                    Text(viewModel.logText)
                        .font(.system(size: 13, weight: .regular, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .frame(height: 220)
                .background(Color.black.opacity(0.4))
            }
        }
        .background(Color.white.opacity(0.04))
    }

    private var statusBar: some View {
        HStack {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.green)
                Text(viewModel.statusText)
                    .font(.system(size: 14, weight: .medium))
            }
            
            Spacer()
            
            Text("Save to: \(viewModel.destinationFolder.lastPathComponent)")
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.5))

            Text(windowSizeModel.formattedSize)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.65))
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.6))
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    private var activationObserver: NSObjectProtocol?

    func applicationWillFinishLaunching(_ notification: Notification) {
        AppArtwork.installApplicationIcon()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppArtwork.installApplicationIcon()
        AppArtwork.scheduleIconRefresh()

        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: NSApplication.shared,
            queue: .main
        ) { _ in
            AppArtwork.installApplicationIcon()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let activationObserver {
            NotificationCenter.default.removeObserver(activationObserver)
        }
    }
}

private enum AppArtwork {
    static func installApplicationIcon() {
        guard let image = iconImage() else { return }
        image.isTemplate = false
        image.size = NSSize(width: 512, height: 512)
        NSApplication.shared.applicationIconImage = image
    }

    static func scheduleIconRefresh() {
        let delays: [UInt64] = [150_000_000, 600_000_000, 1_500_000_000]
        for delay in delays {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: delay)
                installApplicationIcon()
            }
        }
    }

    static func iconImage() -> NSImage? {
        var candidates: [(Bundle, String, String)] = [
            (.main, "AppIcon", "icns"),
            (.main, "AppIcon", "png")
        ]

#if SWIFT_PACKAGE
        candidates.append((.module, "AppIcon", "icns"))
        candidates.append((.module, "AppIcon", "png"))
#endif

        for (bundle, name, ext) in candidates {
            if let url = bundle.url(forResource: name, withExtension: ext),
               let image = NSImage(contentsOf: url) {
                return image
            }
        }

        return nil
    }
}

private struct AppLogoView: View {
    let size: CGFloat

    var body: some View {
        Group {
            if let image = AppArtwork.iconImage() {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
            } else {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.orange.opacity(0.7))
                    .overlay(Image(systemName: "arrow.down.circle.fill").font(.system(size: size * 0.42)))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.28), radius: 18, y: 8)
    }
}

private struct StatTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.44))

            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
    }
}

private struct ActionButtonStyle: ButtonStyle {
    let fill: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(fill.opacity(configuration.isPressed ? 0.78 : 1.0))
            )
    }
}

private enum DownloadPreset: CaseIterable, Identifiable {
    case mp4_1080
    case mp4_720
    case mp4_480
    case mp4_360
    case audioMP3
    case audioM4A
    case audioOpus

    var id: Self { self }

    var label: String { configuration.label }
    var shortLabel: String { configuration.shortLabel }
    var commandDescription: String { arguments.joined(separator: " ") }
    var arguments: [String] { configuration.arguments }
    var isAudio: Bool { configuration.isAudio }

    private var configuration: PresetConfiguration {
        switch self {
        case .mp4_1080:
            return .init(label: "MP4 1080p",  shortLabel: "1080P", isAudio: false, arguments: ["-f", "137+140", "--merge-output-format", "mp4"])
        case .mp4_720:
            return .init(label: "MP4 720p",   shortLabel: "720P",  isAudio: false, arguments: ["-f", "136+140", "--merge-output-format", "mp4"])
        case .mp4_480:
            return .init(label: "MP4 480p",   shortLabel: "480P",  isAudio: false, arguments: ["-f", "135+140", "--merge-output-format", "mp4"])
        case .mp4_360:
            return .init(label: "MP4 360p",   shortLabel: "360P",  isAudio: false, arguments: ["-f", "18"])
        case .audioMP3:
            return .init(label: "Audio MP3",  shortLabel: "MP3",   isAudio: true,  arguments: ["--extract-audio", "--audio-format", "mp3"])
        case .audioM4A:
            return .init(label: "Audio M4A",  shortLabel: "M4A",   isAudio: true,  arguments: ["-f", "140"])
        case .audioOpus:
            return .init(label: "Audio Opus", shortLabel: "OPUS",  isAudio: true,  arguments: ["-f", "251"])
        }
    }

    private struct PresetConfiguration {
        let label: String
        let shortLabel: String
        let isAudio: Bool
        let arguments: [String]
    }
}

@MainActor
private final class DownloadViewModel: ObservableObject {
    @Published var urlText = ""
    @Published var selectedPreset: DownloadPreset = .mp4_1080
    @Published var destinationFolder: URL
    @Published var statusText = "Ready"
    @Published var progressText = "0.0%"
    @Published var speedText = "--"
    @Published var etaText = "--"
    @Published var progressFraction: Double? = 0
    @Published var logText = "Waiting for a URL.\n"
    @Published var downloadedFile: URL?
    @Published var noticeText: String?

    @Published private(set) var isRunning = false
    private(set) var binaryPath: String?

    private var process: Process?
    private var outputBuffer = ""
    private var didCancel = false
    private let logLimit = 400
    private var logLines: [String] = []
    private var downloadStartTime: Date?
    private var phaseStartTime: Date?
    private var firstProgressLogged = false
    private var connectingLogged = false
    private var preparationPhaseLogged = false
    private var lastLoggedSpeed = ""
    private var connectingTimer: Timer?
    private var connectingCounter = 0

    init() {
        destinationFolder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory())
        binaryPath = Self.findExecutable(named: "yt-dlp")
    }

    func chooseDestination() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose Folder"
        panel.directoryURL = destinationFolder
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                self?.destinationFolder = url
            }
        }
    }

    func pasteURL() {
        guard let value = NSPasteboard.general.string(forType: .string) else { return }
        urlText = value
    }

    func clearURL() {
        urlText = ""
    }

    func startDownload() {
        guard !isRunning else { return }

        let trimmedURL = normalizeURL(urlText)
        guard let ytDLP = binaryPath ?? Self.findExecutable(named: "yt-dlp") else {
            noticeText = "Install `yt-dlp` in `/opt/homebrew/bin` or `/usr/local/bin` before running downloads."
            statusText = "Missing yt-dlp"
            appendLog("ERROR: yt-dlp binary not found.")
            return
        }

        guard let url = URL(string: trimmedURL), let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme) else {
            noticeText = "Enter a full `http` or `https` URL."
            statusText = "Invalid URL"
            appendLog("ERROR: invalid URL: \(urlText)")
            return
        }

        binaryPath = ytDLP
        noticeText = nil
        downloadedFile = nil
        didCancel = false
        outputBuffer = ""
        logLines.removeAll(keepingCapacity: true)
        progressFraction = 0
        progressText = "0.0%"
        speedText = "--"
        etaText = "--"
        statusText = "Starting"
        downloadStartTime = nil
        phaseStartTime = nil
        firstProgressLogged = false
        connectingLogged = false
        preparationPhaseLogged = false
        lastLoggedSpeed = ""

        let outputPipe = Pipe()
        let newProcess = Process()
        newProcess.executableURL = URL(fileURLWithPath: ytDLP)
        newProcess.standardOutput = outputPipe
        newProcess.standardError = outputPipe
        newProcess.environment = [
            "PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        ]
        newProcess.arguments = buildArguments(for: trimmedURL)

        outputPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            Task { @MainActor in
                self?.consumeOutput(data)
            }
        }

        newProcess.terminationHandler = { [weak self] process in
            Task { @MainActor in
                guard let self else { return }
                outputPipe.fileHandleForReading.readabilityHandler = nil
                self.process = nil
                self.isRunning = false
                self.stopConnectingTimer()
                self.flushOutputBuffer()

                let totalElapsed = self.downloadStartTime.map { String(format: "%.1fs", Date().timeIntervalSince($0)) } ?? "?"
                if self.didCancel {
                    self.statusText = "Cancelled"
                    self.noticeText = "Download stopped before completion."
                    self.appendLog("PERF: Cancelled after \(totalElapsed).")
                    self.appendLog("Download cancelled by user.")
                } else if process.terminationStatus == 0 {
                    self.statusText = "Completed"
                    self.progressFraction = 1
                    self.progressText = "100.0%"
                    self.noticeText = self.downloadedFile == nil ? "Download finished. Check the destination folder for the final file." : nil
                    self.appendLog("PERF: Total time \(totalElapsed).")
                    self.appendLog("Download completed successfully.")
                } else {
                    self.statusText = "Failed"
                    self.noticeText = "yt-dlp exited with code \(process.terminationStatus). Review the log for details."
                    self.appendLog("PERF: Failed after \(totalElapsed).")
                    self.appendLog("Download failed with exit code \(process.terminationStatus).")
                }
            }
        }

        appendLog("$ \(ytDLP) \(newProcess.arguments?.joined(separator: " ") ?? "")")

        do {
            try newProcess.run()
            process = newProcess
            isRunning = true
            downloadStartTime = Date()
            phaseStartTime = Date()
            statusText = "Connecting"
            urlText = trimmedURL
            appendLog("PERF: Download started — preset: \(selectedPreset.label), destination: \(destinationFolder.path)")
            startConnectingTimer()
        } catch {
            outputPipe.fileHandleForReading.readabilityHandler = nil
            process = nil
            isRunning = false
            statusText = "Launch Error"
            noticeText = error.localizedDescription
            appendLog("ERROR: \(error.localizedDescription)")
        }
    }

    func cancelDownload() {
        guard let process, process.isRunning else { return }
        didCancel = true
        stopConnectingTimer()
        statusText = "Cancelling"
        noticeText = nil
        appendLog("Cancelling download...")
        process.terminate()
    }

    private func buildArguments(for url: String) -> [String] {
        var arguments = [
            "--ignore-config",
            "--no-update",
            "--newline",
            "--no-mtime",
            "--no-playlist",
            "--max-downloads", "1",
            "--no-warnings",
            "--progress",
            "--progress-template",
            "download:%(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s",
            "--print",
            "info:Title: %(title)s",
            "--print",
            "info:Uploader: %(uploader)s",
            "--print",
            "info:Duration: %(duration_string)s",
            "--print",
            "after_move:%(filepath)s",
            "-P",
            destinationFolder.path,
            "-o",
            "%(title).140B [%(id)s].%(ext)s"
        ]

        if isYouTubeURL(url) {
            // The android_vr client currently avoids the web/SABR 403 path on many YouTube URLs.
            arguments.append(contentsOf: [
                "--extractor-args",
                "youtube:player_client=android_vr"
            ])
        }

        arguments.append(contentsOf: selectedPreset.arguments)
        arguments.append(url)
        return arguments
    }

    private func consumeOutput(_ data: Data) {
        guard let string = String(data: data, encoding: .utf8), !string.isEmpty else { return }
        outputBuffer.append(string)

        while let newlineRange = outputBuffer.range(of: "\n") {
            let line = String(outputBuffer[..<newlineRange.lowerBound])
            outputBuffer.removeSubrange(outputBuffer.startIndex...newlineRange.lowerBound)
            handleLine(line.trimmingCharacters(in: .newlines))
        }
    }

    private func flushOutputBuffer() {
        let remaining = outputBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if !remaining.isEmpty {
            handleLine(remaining)
        }
        outputBuffer = ""
    }

    private func handleLine(_ line: String) {
        guard !line.isEmpty else { return }

        if !connectingLogged {
            connectingLogged = true
            stopConnectingTimer()
            let connecting = downloadStartTime.map { String(format: "%.2fs", Date().timeIntervalSince($0)) } ?? "?"
            appendLog("PERF: Connected in \(connecting) — yt-dlp responded.")
            appendLog("DEBUG: Button was at \(connectingCounter)% when real output arrived.")
        }

        if line.hasPrefix("download:") {
            let payload = String(line.dropFirst("download:".count))
            let parts = payload.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            if let percent = parts.first?.trimmingCharacters(in: .whitespaces), !percent.isEmpty {
                progressText = percent
                if let val = percentValue(percent), val > 0 {
                    progressFraction = min(max(val / 100, 0), 1)
                    if !firstProgressLogged {
                        firstProgressLogged = true
                        let startup = downloadStartTime.map { String(format: "%.2fs", Date().timeIntervalSince($0)) } ?? "?"
                        appendLog("PERF: First data received in \(startup) — startup/extraction latency.")
                        phaseStartTime = Date()
                    }
                }
            }
            let speed = parts.indices.contains(1) ? cleanedField(parts[1]) : "--"
            let eta   = parts.indices.contains(2) ? cleanedField(parts[2]) : "--"
            speedText = speed
            etaText   = eta
            // Log speed whenever it changes meaningfully (every new value)
            if speed != "--" && speed != lastLoggedSpeed {
                lastLoggedSpeed = speed
                appendLog("PERF: Speed \(speed) — ETA \(eta)")
            }
            statusText = "Downloading"
            return // Do NOT log template progress
        }
        
        // Fallback: scan any line for progress (some yt-dlp versions omit the prefix)
        if line.contains("%") && (line.contains("|") || line.contains("[download]")) {
            if let range = line.range(of: #"(\d+\.?\d*)%"#, options: .regularExpression) {
                let match = String(line[range]).replacingOccurrences(of: "%", with: "")
                if let val = Double(match), val > 0 {
                    progressText = String(format: "%.1f%%", val)
                    progressFraction = min(max(val / 100, 0), 1)
                    statusText = "Downloading"
                }
            }
            return // Do NOT log fallback progress
        }

        if line.contains("[ExtractAudio]") {
            let elapsed = phaseStartTime.map { String(format: "%.1fs", Date().timeIntervalSince($0)) } ?? "?"
            appendLog("PERF: Download phase took \(elapsed) — entering Converting.")
            phaseStartTime = Date()
            statusText = "Converting"
        }
        if line.contains("[Merger]") {
            let elapsed = phaseStartTime.map { String(format: "%.1fs", Date().timeIntervalSince($0)) } ?? "?"
            appendLog("PERF: Previous phase took \(elapsed) — entering Finalizing (merge).")
            phaseStartTime = Date()
            statusText = "Finalizing"
        }
        if line.contains("Extracting URL:") { statusText = "Extracting" }
        if line.contains("Destination:") { statusText = "Starting" }

        if line.hasPrefix("info:") {
            if !preparationPhaseLogged {
                preparationPhaseLogged = true
                let prep = downloadStartTime.map { String(format: "%.2fs", Date().timeIntervalSince($0)) } ?? "?"
                appendLog("PERF: Preparation (URL resolve + info fetch) took \(prep).")
                phaseStartTime = Date()
            }
            appendLog("METADATA: \(line.dropFirst("info:".count))")
            return
        }
        
        if line.hasPrefix("after_move:") {
            let path = String(line.dropFirst("after_move:".count))
            downloadedFile = URL(fileURLWithPath: path)
            progressFraction = 1.0
            progressText = "100%"
            let dlElapsed = phaseStartTime.map { String(format: "%.1fs", Date().timeIntervalSince($0)) } ?? "?"
            appendLog("PERF: Download + postprocess phase took \(dlElapsed).")
            appendLog("Saved to \(path)")
            return
        }

        appendLog(line)
    }

    private func cleanedField(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty || trimmed == "NA" ? "--" : trimmed
    }

    private func percentValue(_ value: String) -> Double? {
        let filtered = value.filter { $0.isNumber || $0 == "." || $0 == "," }.replacingOccurrences(of: ",", with: ".")
        return Double(filtered)
    }

    private static let logDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    private func startConnectingTimer() {
        connectingCounter = 0
        appendLog("DEBUG: Connecting timer started.")
        connectingTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.connectingLogged == false else { return }
                self.connectingCounter = min(self.connectingCounter + 1, 15)
                self.progressText = "\(self.connectingCounter)%"
                self.progressFraction = Double(self.connectingCounter) / 100.0
                self.appendLog("DEBUG: Connecting tick → \(self.connectingCounter)% (progressFraction=\(String(format: "%.2f", self.progressFraction ?? 0)))")
            }
        }
    }

    private func stopConnectingTimer() {
        guard connectingTimer != nil else { return }
        connectingTimer?.invalidate()
        connectingTimer = nil
        appendLog("DEBUG: Connecting timer stopped at \(connectingCounter)%.")
    }

    private func appendLog(_ line: String) {
        let timestamp = Self.logDateFormatter.string(from: Date())
        logLines.append("[\(timestamp)] \(line)")
        if logLines.count > logLimit {
            logLines.removeFirst(logLines.count - logLimit)
        }
        logText = logLines.joined(separator: "\n")
    }

    private func normalizeURL(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }

        let withScheme = trimmed.contains("://") ? trimmed : "https://\(trimmed)"

        // For YouTube URLs that have a video ID (`v=`), strip playlist-related
        // params so yt-dlp doesn't accidentally treat a Radio/Mix URL as a playlist.
        guard var components = URLComponents(string: withScheme),
              isYouTubeURL(withScheme),
              let queryItems = components.queryItems,
              queryItems.contains(where: { $0.name == "v" }) else {
            return withScheme
        }

        let playlistParams: Set<String> = ["list", "start_radio", "index", "ab_channel"]
        components.queryItems = queryItems.filter { !playlistParams.contains($0.name) }
        // If all query items were stripped, set to nil for a cleaner URL
        if components.queryItems?.isEmpty == true { components.queryItems = nil }

        return components.url?.absoluteString ?? withScheme
    }

    private func isYouTubeURL(_ value: String) -> Bool {
        guard let host = URL(string: value)?.host?.lowercased() else {
            return false
        }

        return host == "youtube.com"
            || host == "www.youtube.com"
            || host == "m.youtube.com"
            || host == "youtu.be"
    }

    private static func findExecutable(named name: String) -> String? {
        let candidates = [
            "/opt/homebrew/bin/\(name)",
            "/usr/local/bin/\(name)",
            "/usr/bin/\(name)",
            "/tmp/ytbench/bin/\(name)"
        ]

        let manager = FileManager.default
        return candidates.first(where: manager.isExecutableFile(atPath:))
    }
}
