import AppKit
import Foundation

enum UpdateState: Equatable {
    case idle
    case checking
    case upToDate(version: String)
    case downloading(version: String)
    case readyToInstall(version: String, releaseNotes: String)
    case installing(version: String)
    case failed(message: String)
}

private struct GitHubReleaseResponse: Decodable {
    struct Asset: Decodable {
        let name: String
        let browserDownloadURL: URL

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
        }
    }

    let tagName: String
    let body: String?
    let assets: [Asset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case body
        case assets
    }
}

final class UpdateManager: ObservableObject {
    static let shared = UpdateManager()
    static let githubRepo = "OmTasg/Mac-Tetris"

    @Published private(set) var state: UpdateState = .idle
    @Published private(set) var availableVersion: String?

    private var stagedAppURL: URL?
    private var stagingRootURL: URL?
    private var isRequestInFlight = false
    private let lastCheckKey = "stacker_last_update_check"
    private let checkInterval: TimeInterval = 6 * 3600

    var currentVersion: String {
        let raw = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.0"
        return Self.normalizedVersion(raw)
    }

    private init() {}

    func checkOnLaunch() {
        let last = UserDefaults.standard.double(forKey: lastCheckKey)
        let elapsed = Date().timeIntervalSince1970 - last
        guard last == 0 || elapsed >= checkInterval else { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.checkForUpdates(userInitiated: false)
        }
    }

    func checkForUpdates(userInitiated: Bool) {
        if case .readyToInstall(let version, let notes) = state {
            if userInitiated {
                promptReadyToInstall(version: version, notes: notes)
            }
            return
        }

        guard !isRequestInFlight else { return }
        isRequestInFlight = true
        if userInitiated {
            state = .checking
        }

        guard let apiURL = URL(string: "https://api.github.com/repos/\(Self.githubRepo)/releases/latest") else {
            finishWithError("Invalid release endpoint.", userInitiated: userInitiated)
            return
        }

        var request = URLRequest(url: apiURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Stacker-macOS/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }

            if let error {
                self.finishWithError(error.localizedDescription, userInitiated: userInitiated)
                return
            }

            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                let msg = http.statusCode == 404 ? "No published releases found yet." : "GitHub returned HTTP \(http.statusCode)."
                self.finishWithError(msg, userInitiated: userInitiated)
                return
            }

            guard let data,
                  let release = try? JSONDecoder().decode(GitHubReleaseResponse.self, from: data) else {
                self.finishWithError("Could not parse release metadata.", userInitiated: userInitiated)
                return
            }

            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: self.lastCheckKey)
            let remoteVersion = Self.normalizedVersion(release.tagName)

            guard Self.isVersion(remoteVersion, newerThan: self.currentVersion) else {
                DispatchQueue.main.async {
                    self.isRequestInFlight = false
                    self.availableVersion = nil
                    self.state = .upToDate(version: self.currentVersion)
                    if userInitiated {
                        self.presentInfoAlert(
                            title: "Stacker is Up to Date",
                            message: "You are running the latest version (v\(self.currentVersion))."
                        )
                    }
                }
                return
            }

            guard let zipAsset = release.assets.first(where: { $0.name.lowercased().hasSuffix(".zip") }) else {
                self.finishWithError("Release v\(remoteVersion) has no macOS .zip update asset.", userInitiated: userInitiated)
                return
            }

            DispatchQueue.main.async {
                self.availableVersion = remoteVersion
                self.state = .downloading(version: remoteVersion)
            }

            self.downloadAndStage(
                assetURL: zipAsset.browserDownloadURL,
                version: remoteVersion,
                notes: release.body ?? "",
                userInitiated: userInitiated
            )
        }.resume()
    }

    private func downloadAndStage(assetURL: URL, version: String, notes: String, userInitiated: Bool) {
        var req = URLRequest(url: assetURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 60)
        req.setValue("Stacker-macOS/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.downloadTask(with: req) { [weak self] tmpZipURL, _, error in
            guard let self else { return }

            if let error {
                self.finishWithError("Download failed: \(error.localizedDescription)", userInitiated: userInitiated)
                return
            }
            guard let tmpZipURL else {
                self.finishWithError("Missing downloaded update archive.", userInitiated: userInitiated)
                return
            }

            let root = FileManager.default.temporaryDirectory
                .appendingPathComponent("stacker-update-\(version)-\(UUID().uuidString.prefix(6))", isDirectory: true)
            let archiveCopy = root.appendingPathComponent("Stacker-macOS.zip")
            let extractDir = root.appendingPathComponent("extracted", isDirectory: true)

            do {
                try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: tmpZipURL, to: archiveCopy)
            } catch {
                self.finishWithError("Staging failed: \(error.localizedDescription)", userInitiated: userInitiated)
                return
            }

            let dittoStatus = Self.runSync("/usr/bin/ditto", args: ["-xk", archiveCopy.path, extractDir.path])
            guard dittoStatus == 0 else {
                try? FileManager.default.removeItem(at: root)
                self.finishWithError("Failed to extract update archive.", userInitiated: userInitiated)
                return
            }

            let candidateApp = extractDir.appendingPathComponent("Stacker.app", isDirectory: true)
            let binaryPath = candidateApp.appendingPathComponent("Contents/MacOS/Stacker").path
            guard FileManager.default.isExecutableFile(atPath: binaryPath) else {
                try? FileManager.default.removeItem(at: root)
                self.finishWithError("Update archive missing executable Stacker.app.", userInitiated: userInitiated)
                return
            }

            _ = Self.runSync("/usr/bin/xattr", args: ["-cr", candidateApp.path])

            DispatchQueue.main.async {
                if let oldRoot = self.stagingRootURL, oldRoot != root {
                    try? FileManager.default.removeItem(at: oldRoot)
                }
                self.stagingRootURL = root
                self.stagedAppURL = candidateApp
                self.isRequestInFlight = false
                self.state = .readyToInstall(version: version, releaseNotes: notes)
                if userInitiated {
                    self.promptReadyToInstall(version: version, notes: notes)
                }
            }
        }.resume()
    }

    func installStagedUpdateAndRelaunch() {
        guard !StudyLockManager.shared.isLocked else {
            presentInfoAlert(
                title: "Study Lock Active",
                message: "Finish your Study Lock session before installing the update."
            )
            return
        }
        guard case .readyToInstall(let version, _) = state,
              let staged = stagedAppURL,
              FileManager.default.fileExists(atPath: staged.path) else {
            return
        }

        let targetApp = Bundle.main.bundleURL
        guard targetApp.pathExtension == "app" else {
            presentInfoAlert(
                title: "Development Build",
                message: "Auto-replace only applies when running Stacker.app. Pull the latest release or run ./run.sh."
            )
            return
        }

        let parentDir = targetApp.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: parentDir.path) else {
            presentInfoAlert(
                title: "Move Stacker to Applications",
                message: "Stacker cannot update itself inside \(parentDir.path) (read-only or restricted). Move Stacker.app to /Applications and try again."
            )
            return
        }

        state = .installing(version: version)
        AppDelegate.shared?.persistStateBeforeTermination()
        spawnDetachedReplacer(stagedApp: staged, targetApp: targetApp, relaunch: true)
        NSApp.terminate(nil)
    }

    /// Silently applies an already-staged update when the user quits cleanly (unless Study Lock is active).
    func applyStagedUpdateOnQuitIfReady() {
        guard !StudyLockManager.shared.isLocked,
              let staged = stagedAppURL,
              FileManager.default.fileExists(atPath: staged.path) else {
            return
        }
        let targetApp = Bundle.main.bundleURL
        guard targetApp.pathExtension == "app",
              FileManager.default.isWritableFile(atPath: targetApp.deletingLastPathComponent().path) else {
            return
        }
        spawnDetachedReplacer(stagedApp: staged, targetApp: targetApp, relaunch: false)
    }

    private func spawnDetachedReplacer(stagedApp: URL, targetApp: URL, relaunch: Bool) {
        let pid = ProcessInfo.processInfo.processIdentifier
        let stagingCleanup = stagingRootURL?.path ?? stagedApp.deletingLastPathComponent().path
        let relaunchCmd = relaunch ? "open -n \"$TARGET_APP\"" : ":"

        let script = """
        PID="$1"
        STAGED_APP="$2"
        TARGET_APP="$3"
        CLEANUP_DIR="$4"

        while kill -0 "$PID" 2>/dev/null; do
            sleep 0.2
        done

        BACKUP_APP="${TARGET_APP}.bak"
        rm -rf "$BACKUP_APP"
        if mv "$TARGET_APP" "$BACKUP_APP"; then
            if /usr/bin/ditto "$STAGED_APP" "$TARGET_APP"; then
                rm -rf "$BACKUP_APP"
                /usr/bin/xattr -cr "$TARGET_APP" 2>/dev/null || true
                \(relaunchCmd)
            else
                mv "$BACKUP_APP" "$TARGET_APP" 2>/dev/null || true
            fi
        fi
        rm -rf "$CLEANUP_DIR"
        """

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script, "stacker-updater", "\(pid)", stagedApp.path, targetApp.path, stagingCleanup]
        try? process.run()
    }

    private func promptReadyToInstall(version: String, notes: String) {
        let alert = NSAlert()
        alert.messageText = "Update Ready: Stacker v\(version)"
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let preview = trimmedNotes.isEmpty
            ? "A new version of Stacker is downloaded and ready to install."
            : String(trimmedNotes.prefix(360))
        alert.informativeText = "\(preview)\n\nYour scores, analytics, and current game state are preserved."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Install & Relaunch")
        alert.addButton(withTitle: "Later")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            installStagedUpdateAndRelaunch()
        }
    }

    private func presentInfoAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    private func finishWithError(_ message: String, userInitiated: Bool) {
        DispatchQueue.main.async {
            self.isRequestInFlight = false
            self.state = .failed(message: message)
            if userInitiated {
                self.presentInfoAlert(title: "Update Check Failed", message: message)
            }
        }
    }

    private static func runSync(_ launchPath: String, args: [String]) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: launchPath)
        p.arguments = args
        do {
            try p.run()
            p.waitUntilExit()
            return p.terminationStatus
        } catch {
            return -1
        }
    }

    static func normalizedVersion(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^[vV]", with: "", options: .regularExpression)
    }

    static func isVersion(_ lhs: String, newerThan rhs: String) -> Bool {
        let a = normalizedVersion(lhs).split(separator: ".").map { Int($0) ?? 0 }
        let b = normalizedVersion(rhs).split(separator: ".").map { Int($0) ?? 0 }
        let count = max(a.count, b.count)
        for i in 0..<count {
            let va = i < a.count ? a[i] : 0
            let vb = i < b.count ? b[i] : 0
            if va != vb { return va > vb }
        }
        return false
    }
}
