// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// A persistent handoff directory, mounted only on explicit local-game boots.
/// Keep the path stable so Steam's non-Steam shortcuts survive a restart.
struct LocalGames: Sendable {
    static let mount = "/home/steamos/WhiskyGames"
    static let standard = LocalGames(root: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appending(path: "Whisky Harbor/Local Games", directoryHint: .isDirectory))
    let root: URL

    var arguments: [String] {
        ["--share", root.path, "--share-mount", Self.mount, "--no-share-library"]
    }

    enum Problem: LocalizedError {
        case invalid, unsafe, missing, alreadyImported, running
        var errorDescription: String? {
            switch self {
            case .invalid: "Select a Windows .exe or an extracted game folder containing one."
            case .unsafe: "Choose a dedicated game folder with regular files only. Links and special files aren’t supported."
            case .missing: "Choose a game before opening SteamOS."
            case .alreadyImported: "This game is already in Local Games. Open SteamOS to use the existing copy."
            case .running: "Quit HarborPlay completely, then try again. It can attach Local Games only at startup."
            }
        }
    }

    var hasImports: Bool {
        guard isDirectory(root) else { return false }
        let contents = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil,
                                                                   options: .skipsHiddenFiles)
        return contents?.contains(where: isDirectory) == true
    }

    private func isDirectory(_ url: URL) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.type] as? FileAttributeType) == .typeDirectory
    }

    /// Never publish a partial import or replace a game that may contain saves.
    /// Copy each regular file separately so APFS can clone it and links don't escape the selection.
    func stage(_ source: URL) throws -> String {
        let fm = FileManager.default
        let type = try fm.attributesOfItem(atPath: source.path)[.type] as? FileAttributeType
        let folder = type == .typeDirectory
        guard folder || (type == .typeRegular && source.pathExtension.lowercased() == "exe")
        else { throw Problem.invalid }
        let path = source.resolvingSymlinksInPath().standardizedFileURL
        let destination = root.resolvingSymlinksInPath().standardizedFileURL
        let protectedFolders = [fm.homeDirectoryForCurrentUser] +
            [FileManager.SearchPathDirectory.downloadsDirectory, .desktopDirectory, .documentDirectory]
                .flatMap { fm.urls(for: $0, in: .userDomainMask) }
        guard !path.path.hasPrefix(destination.path + "/"), path.path != destination.path else {
            throw Problem.alreadyImported
        }
        guard !destination.path.hasPrefix(path.path + "/"), path.path != "/",
              !protectedFolders.contains(where: { $0.resolvingSymlinksInPath().path == path.path })
        else { throw Problem.unsafe }
        let name = folder ? source.lastPathComponent : source.deletingPathExtension().lastPathComponent
        guard !name.isEmpty, !name.hasPrefix(".") else { throw Problem.invalid }
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        guard isDirectory(root) else { throw Problem.unsafe }
        let temporary = root.deletingLastPathComponent().appending(path: ".import-\(UUID().uuidString)")
        try fm.createDirectory(at: temporary, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: temporary) }

        var found = false
        func copy(_ input: URL, into output: URL) throws {
            try Task.checkCancellation()
            let attrs = try fm.attributesOfItem(atPath: input.path)
            switch attrs[.type] as? FileAttributeType {
            case .typeDirectory:
                try fm.createDirectory(at: output, withIntermediateDirectories: false)
                for file in try fm.contentsOfDirectory(at: input, includingPropertiesForKeys: nil) {
                    try copy(file, into: output.appending(component: file.lastPathComponent))
                }
            case .typeRegular:
                if input.pathExtension.lowercased() == "exe" { found = true }
                try fm.copyItem(at: input, to: output)
            default: throw Problem.unsafe
            }
        }
        if folder {
            for item in try fm.contentsOfDirectory(at: source, includingPropertiesForKeys: nil) {
                try copy(item, into: temporary.appending(component: item.lastPathComponent))
            }
        } else {
            try copy(source, into: temporary.appending(component: source.lastPathComponent))
        }
        try Task.checkCancellation()
        guard found else { throw Problem.invalid }
        var label = name
        var number = 2
        while fm.fileExists(atPath: root.appending(component: label).path) {
            label = "\(name) (\(number))"
            number += 1
        }
        try fm.moveItem(at: temporary, to: root.appending(component: label))
        return label
    }
}
