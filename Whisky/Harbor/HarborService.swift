// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import Foundation
import WhiskyKit

enum HarborService {
    struct Snapshot: Sendable {
        var plan: HarborPlan
        var application: URL?
        var freeGB: Int64?
        var sharedGames: [Int: String] = [:]
    }

    static let helper = Bundle.main.bundleURL.appending(path: "Contents/Helpers/HarborPlay.app")

    static func inspect() -> Snapshot {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        var found: URL?
        var version: String?
        if let bundle = Bundle(url: helper), bundle.bundleIdentifier == HarborPlan.bundleID,
           let binary = bundle.executableURL, binary.lastPathComponent == "harborplay-vm",
           fm.isExecutableFile(atPath: binary.path) {
            found = helper
            version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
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

}

@MainActor
final class HarborSession: ObservableObject {
    @Published private(set) var snapshot: HarborService.Snapshot?
    @Published private(set) var busy = false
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

    func launch(_ input: String, steamOnly: Bool = false, local: Bool = false) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        failure = nil
        let current = await refresh()
        let action = current.plan.action(for: input, local: local)
        switch action {
        case .unsupported:
            failure = "HarborPlay needs Apple silicon and at least 16 GB of memory."
        case .unavailable:
            failure = "The bundled engine is missing or outdated. Reinstall the complete Whisky Harbor app."
        case .invalidID:
            failure = "Choose a valid Steam app ID."
        case .resume:
            _ = running?.activate(options: [])
        case .quitRequired:
            failure = LocalGames.Problem.running.localizedDescription
        case .setup, .launch, .localGames:
            if action == .localGames && !LocalGames.standard.hasImports {
                failure = LocalGames.Problem.missing.localizedDescription
                return
            }
            guard let target = current.application, let args = action.arguments else {
                failure = "The bundled engine could not be located."
                return
            }
            let config = NSWorkspace.OpenConfiguration()
            config.createsNewApplicationInstance = false
            config.arguments = steamOnly && !local ? [] : args
            do {
                _ = try await NSWorkspace.shared.openApplication(at: target, configuration: config)
                await refresh()
            } catch {
                failure = error.localizedDescription
            }
        }
    }
}
