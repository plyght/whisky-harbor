// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import CryptoKit
import Foundation
import WhiskyKit

enum HarborService {
    struct Snapshot: Sendable {
        var plan: HarborPlan
        var application: URL?
        var freeGB: Int64?
        var sharedGames: [Int: String] = [:]
        var sharing = false
    }

    /// Only discover installed copies. The release is ad-hoc signed, so a
    /// matching bundle identifier alone is not proof of origin.
    static func inspect() -> Snapshot {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let folders = [URL(fileURLWithPath: "/Applications"), home.appending(path: "Applications")]
        var found: URL?
        var version: String?
        for folder in folders {
            let app = folder.appending(path: "HarborPlay.app")
            guard let bundle = Bundle(url: app), bundle.bundleIdentifier == HarborPlan.bundleID,
                  let binary = bundle.executableURL, binary.lastPathComponent == "harborplay-vm",
                  fm.isExecutableFile(atPath: binary.path),
                  let short = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            else { continue }
            found = app
            version = short
            break
        }
        let prefs = UserDefaults.standard.persistentDomain(forName: HarborPlan.bundleID)
        let custom = prefs?["diskImage"] as? String ?? ""
        let standard = home.appending(path: "Library/Application Support/\(HarborPlan.bundleID)/steamos.img")
        let disk = custom.isEmpty ? standard : URL(fileURLWithPath: custom)
        let size = try? disk.resourceValues(forKeys: [.fileSizeKey]).fileSize
        let storage = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        #if arch(arm64)
        let silicon = true
        #else
        let silicon = false
        #endif
        var snapshot = Snapshot(
            plan: HarborPlan(silicon: silicon, memory: ProcessInfo.processInfo.physicalMemory,
                             version: version, running: false, hasDisk: (size ?? 0) > 0),
            application: found, freeGB: storage?.volumeAvailableCapacityForImportantUsage.map { $0 / 1_000_000_000 }
        )
        // Read only manifests in the shared library the user enabled in HarborPlay.
        // Never register, move, write or automatically share a Wine prefix.
        if let path = prefs?["sharedFolder"] as? String, !path.isEmpty,
           (prefs?["sharedLibrary"] as? Bool) != false {
            snapshot.sharing = true
            let apps = URL(fileURLWithPath: path).appending(path: "SteamLibrary/steamapps")
            let files = (try? fm.contentsOfDirectory(at: apps, includingPropertiesForKeys: nil)) ?? []
            for url in files where url.lastPathComponent.hasPrefix("appmanifest_") && url.pathExtension == "acf" {
                guard let game = SteamAppManifest(contentsOf: url), game.isFullyInstalled,
                      !game.installDir.contains("/"), ![".", "..", ""].contains(game.installDir),
                      fm.fileExists(atPath: apps.appending(path: "common").appending(path: game.installDir).path)
                else { continue }
                snapshot.sharedGames[game.appId] = game.name
            }
        }
        return snapshot
    }

    enum Failure: LocalizedError {
        case download, mismatch, missing, open
        var errorDescription: String? {
            switch self {
            case .download: "GitHub did not return the disk image. Check your connection or use the release page."
            case .mismatch: "The image did not match the published SHA-256. It was discarded."
            case .missing: "HarborPlay changed location. Refresh and try again."
            case .open: "macOS could not open the disk image. Check the release instructions."
            }
        }
    }

    /// Leave Gatekeeper and the user's application folder under macOS control.
    static func verifiedImage() async throws -> URL {
        let (url, response) = try await URLSession.shared.download(from: HarborPlan.download)
        defer { try? FileManager.default.removeItem(at: url) }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.download }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hash = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            try Task.checkCancellation()
            hash.update(data: chunk)
        }
        let digest = hash.finalize().map { String(format: "%02x", $0) }.joined()
        guard digest == HarborPlan.imageDigest else { throw Failure.mismatch }
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        let destination = folder.appending(path: HarborPlan.download.lastPathComponent)
        try FileManager.default.moveItem(at: url, to: destination)
        return destination
    }
}

@MainActor
final class HarborSession: ObservableObject {
    @Published private(set) var snapshot: HarborService.Snapshot?
    @Published private(set) var busy = false
    @Published var message: String?
    @Published var failure: String?
    private var revision = 0

    @discardableResult
    func refresh() async -> HarborService.Snapshot {
        revision += 1
        let token = revision
        var current = await Task.detached(priority: .userInitiated) { HarborService.inspect() }.value
        current.plan.running = running != nil
        if token == revision { snapshot = current }
        return current
    }

    private var running: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: HarborPlan.bundleID)
            .first { !$0.isTerminated }
    }

    func perform(_ input: String, expected: HarborPlan.Action, steamOnly: Bool = false) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        message = nil
        failure = nil
        let current = await refresh()
        let action = current.plan.action(for: input)
        guard expected == action else {
            message = "Your setup changed. Check the updated action and try again."
            return
        }
        do {
            switch action {
            case .install, .update:
                message = "Downloading HarborPlay 2.0.2 and checking its SHA-256…"
                let image = try await HarborService.verifiedImage()
                guard NSWorkspace.shared.open(image) else { throw HarborService.Failure.open }
                message = "Drag HarborPlay to Applications. Return here after the copy finishes."
            case .resume:
                _ = running?.activate(options: [])
                message = "Select the game in the running Steam session. Direct launch works on a fresh boot."
            case .setup, .launch:
                guard let target = current.application, let args = action.arguments else {
                    throw HarborService.Failure.missing
                }
                let config = NSWorkspace.OpenConfiguration()
                config.createsNewApplicationInstance = false
                config.arguments = steamOnly ? [] : args
                _ = try await NSWorkspace.shared.openApplication(at: target, configuration: config)
                message = "Continue in HarborPlay. Steam handles installation, sign-in and game startup."
                await refresh()
            case .invalidID, .unsupported: return
            }
        } catch {
            message = nil
            failure = error.localizedDescription
        }
    }
}
