// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The public launch contract of HarborPlay 2.0.2. No Steam credentials, shell
/// commands, user-supplied flags or changes to the guest are involved.
struct HarborPlan: Equatable, Sendable {
    static let bundleID = "io.github.bil0000.harborplay"
    static let bodycam = 2_406_770
    static let minimumVersion = "2.0.2"
    static let ramFloor: UInt64 = 16 << 30
    static let imageDigest = "412504156bcbef12a54f8450aeab6d48f5d82049775cd817f96986c2a1b50777"
    static let download = URL(string: "https://github.com/Bil0000/harborplay/releases/download/v2.0.2/HarborPlay-2.0.2.dmg")!
    static let releases = URL(string: "https://github.com/Bil0000/harborplay/releases/tag/v2.0.2")!

    var silicon: Bool
    var memory: UInt64
    var version: String?
    var running: Bool
    var hasDisk: Bool

    static func appID(_ text: String) -> UInt32? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.utf8.count <= 10, value.first != "0",
              value.utf8.allSatisfy({ (48...57).contains($0) }),
              let id = UInt32(value), id > 0 else { return nil }
        return id
    }

    enum Action: Equatable {
        case unsupported, install, update, resume, setup, invalidID, launch(UInt32)
        var arguments: [String]? {
            switch self {
            case .setup: []
            case let .launch(id): ["--launch-app", String(id)]
            default: nil
            }
        }
    }

    func action(for input: String) -> Action {
        guard silicon, memory >= Self.ramFloor else { return .unsupported }
        if running { return .resume }
        guard let version else { return .install }
        guard version.compare(Self.minimumVersion, options: .numeric) != .orderedAscending else { return .update }
        guard hasDisk else { return .setup }
        guard let id = Self.appID(input) else { return .invalidID }
        return .launch(id)
    }
}
