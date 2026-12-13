// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

struct HarborView: View {
    @Binding var gameID: String
    @Binding var refresh: Bool
    @StateObject private var session = HarborSession()
    @State private var edit = false
    @State private var draft = ""
    @State private var confirmDownload = false
    @State private var details = false

    private var bodycam: Bool { HarborPlan.appID(gameID) == UInt32(HarborPlan.bodycam) }
    private var title: String {
        if bodycam { return "BODYCAM" }
        if let id = Int(gameID), let name = session.snapshot?.sharedGames[id] { return name }
        return "Steam #\(gameID)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let snapshot = session.snapshot {
                let action = snapshot.plan.action(for: gameID)
                banner(action)
                if let message = session.message {
                    Label(message, systemImage: "info.circle").foregroundStyle(.secondary)
                }
                if let failure = session.failure {
                    Label(failure, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                }
                DisclosureGroup(isExpanded: $details) {
                    VStack(alignment: .leading, spacing: 16) {
                        overview(snapshot, action)
                        guidance(snapshot.plan)
                    }.padding(14)
                } label: {
                    Text(snapshot.sharing ? "HarborPlay  ·  Library sharing enabled" : "HarborPlay setup & storage")
                        .font(.callout.weight(.medium))
                }
                .padding(.horizontal, 6)
                if !snapshot.sharedGames.isEmpty {
                    sharedLibrary(snapshot.sharedGames)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 242)
            }
        }
        .onChange(of: gameID) {
            session.message = nil
            session.failure = nil
        }
        .task(id: refresh) { await session.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await session.refresh() }
        }
        .alert("Download HarborPlay 2.0.2?", isPresented: $confirmDownload) {
            Button("Cancel", role: .cancel) {}
            Button("Download") {
                if let plan = session.snapshot?.plan { run(plan.action(for: gameID)) }
            }
        } message: {
            Text("Whisky will verify the 91 MB disk image from Bilal Bakr’s GitHub release and open it for you to install. HarborPlay is a separate app and is not notarized by Apple. Only proceed if you trust the publisher.")
        }
        .sheet(isPresented: $edit) { editor }
    }

    private func run(_ action: HarborPlan.Action, steamOnly: Bool = false) {
        let id = gameID
        Task { await session.perform(id, expected: action, steamOnly: steamOnly) }
    }

    private func buttonName(_ action: HarborPlan.Action) -> String {
        switch action {
        case .unsupported: "Requires 16 GB on Apple silicon"
        case .install: "Set up HarborPlay"
        case .update: "Update HarborPlay"
        case .resume: "Return to SteamOS"
        case .setup: "Set up SteamOS"
        case .invalidID: "Choose a game"
        case .launch: "Play"
        }
    }

    private func banner(_ action: HarborPlan.Action) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("STEAM   /   HARBORPLAY", systemImage: "gamecontroller.fill")
                    .font(.caption.bold()).tracking(1.4)
                Spacer()
                Button {
                    draft = gameID
                    edit = true
                } label: {
                    Label("Change game", systemImage: "arrow.left.arrow.right")
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("harbor.changeGame")
            }
            Spacer(minLength: 24)
            Text(title)
                .font(.system(size: 44, weight: .black, design: .rounded))
                .tracking(1.5).lineLimit(1).minimumScaleFactor(0.54)
            if bodycam {
                Text("Easy Anti-Cheat  ·  SteamOS via HarborPlay")
                    .font(.callout.weight(.medium))
            }
            HStack(spacing: 12) {
                Button {
                    switch action {
                    case .install, .update: confirmDownload = true
                    default: run(action)
                    }
                } label: {
                    Label(buttonName(action), systemImage: action == .install || action == .update
                          ? "arrow.down.circle.fill" : "play.fill")
                        .font(.headline).padding(.horizontal, 6)
                }
                .harborPrimary()
                .disabled(action == .unsupported || action == .invalidID || session.busy)
                .accessibilityIdentifier("harbor.primary")
                if session.busy { ProgressView().controlSize(.small) }
                if case .launch = action {
                    Button("Open Steam") { run(action, steamOnly: true) }
                        .buttonStyle(.bordered).disabled(session.busy)
                }
            }
            .controlSize(.large)
            .padding(.top, 4)
        }
        .padding(24)
        .frame(minHeight: 242, alignment: .leading)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .background { HarborLandscape() }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func overview(_ snapshot: HarborService.Snapshot, _ action: HarborPlan.Action) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("System check").font(.title3.bold())
                Spacer()
                Link("Release notes", destination: HarborPlan.releases)
            }
            let plan = snapshot.plan
            HStack(spacing: 14) {
                Label("\(plan.memory >> 30) GB RAM", systemImage: "memorychip")
                if let gb = snapshot.freeGB { Label("\(gb) GB free", systemImage: "internaldrive") }
                Spacer(minLength: 0)
                Text(plan.version.map { "HarborPlay \($0)" } ?? "HarborPlay required")
                    .foregroundStyle(.secondary)
            }
            .font(.callout)
            if action == .unsupported {
                Text("SteamOS requires Apple silicon and 16 GB of memory. Wine bottles are available separately.")
            } else if !plan.hasDisk {
                Text("Allow about 20 GB for SteamOS plus space for your games. You can choose an external disk during setup.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func guidance(_ plan: HarborPlan) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Divider()
            Text(plan.hasDisk ? "Playing in SteamOS" : "First launch").font(.title3.bold())
            if !plan.hasDisk {
                step("1", "Install HarborPlay in Applications", "Return to Whisky and select Set up SteamOS. You can skip the Wine download.")
                step("2", "Create a disk", "Choose Create New Disk in HarborPlay, then sign in to Steam inside the new window.")
            }
            step(plan.hasDisk ? "1" : "3", "Select \(title) in Steam",
                 "Use your shared library or install the game once inside SteamOS. Leave Experimental game support on for supported games.")
            Text("To reuse files, choose the folder containing SteamLibrary in HarborPlay → Settings → Advanced → Shared folder. Enable Use as a Steam library and restart HarborPlay. Use APFS and quit other Steam clients first. Steam may update files.")
                .foregroundStyle(.secondary)
            Text("Only enable sharing with a guest you trust. Its administrator may be able to read other files accessible to your Mac account.")
                .font(.caption).foregroundStyle(.secondary)
            if plan.hasDisk {
                step("2", "Start a game", "Play sends the game ID at boot. If Steam is already open, use Play in its library.")
            }
            Text("Compatibility depends on the game and its current anti-cheat policy. Some games refuse virtual machines.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func step(_ number: String, _ name: String, _ note: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number).font(.callout.bold()).frame(width: 25, height: 25)
                .background(.quaternary, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(.headline)
                Text(note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func sharedLibrary(_ games: [Int: String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Shared Steam games").font(.title3.bold())
            ForEach(games.keys.sorted(), id: \.self) { id in
                HStack {
                    Image(systemName: "gamecontroller").foregroundStyle(.secondary)
                    Text(games[id] ?? String(id))
                    Spacer()
                    Button("Play") {
                        gameID = String(id)
                        if let plan = session.snapshot?.plan {
                            let action = plan.action(for: String(id))
                            switch action {
                            case .launch, .resume:
                                Task { await session.perform(String(id), expected: action) }
                            default: details = true
                            }
                        }
                    }.disabled(session.busy)
                }
            }
        }.padding(.top, 8)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Choose a Steam game").font(.title2.bold())
            Text("Enter the number after /app/ in the game’s Steam store link.")
            TextField("Steam app ID", text: $draft)
                .accessibilityIdentifier("harbor.appID")
            HStack {
                Button("Use BODYCAM") { draft = String(HarborPlan.bodycam) }
                Spacer()
                Button("Cancel") { edit = false }.keyboardShortcut(.cancelAction)
                Button("Choose") {
                    if let id = HarborPlan.appID(draft) {
                        gameID = String(id)
                        session.message = nil
                        session.failure = nil
                        edit = false
                    }
                }.keyboardShortcut(.defaultAction).disabled(HarborPlan.appID(draft) == nil)
            }
        }.padding(24).frame(width: 410)
    }
}

private extension View {
    @ViewBuilder func harborPrimary() -> some View {
        if #available(macOS 26, *) {
            buttonStyle(.glassProminent).tint(.indigo)
        } else {
            buttonStyle(.borderedProminent).tint(.indigo)
        }
    }
}
