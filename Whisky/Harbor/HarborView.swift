// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

extension HarborSession {
    var steamTitle: String {
        if snapshot?.plan.running == true { return "Return to Steam" }
        return snapshot?.plan.hasDisk == true ? "Open Steam" : "Set up HarborPlay"
    }
}

/// The engine is available in the toolbar without taking space in the library.
struct HarborControls: ViewModifier {
    @ObservedObject var session: HarborSession
    @Binding var gameID: String
    let refresh: Bool
    @State private var edit = false
    @State private var draft = ""
    @State private var details = false
    @State private var localGames = false

    private var title: String {
        if gameID == String(HarborPlan.bodycam) { return "BODYCAM" }
        if let id = Int(gameID), let name = session.snapshot?.sharedGames[id] { return name }
        return "Steam #\(gameID)"
    }

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(session.steamTitle) { run(gameID, steamOnly: true) }
                        if session.snapshot?.plan.hasDisk == true && session.snapshot?.plan.running == false {
                            Button("Play \(title)") { run(gameID) }
                        }
                        Button("Install Local Game…") { localGames = true }
                        Button("Choose Game…") {
                            draft = gameID
                            edit = true
                        }
                        if let games = session.snapshot?.sharedGames, !games.isEmpty {
                            Menu("Shared Games") {
                                ForEach(games.keys.sorted(), id: \.self) { id in
                                    Button(games[id] ?? String(id)) {
                                        gameID = String(id)
                                        run(String(id))
                                    }
                                }
                            }
                        }
                        Divider()
                        Button("Setup & Storage…") { details = true }
                    } label: {
                        Label("HarborPlay", systemImage: "gamecontroller")
                    }
                    .disabled(session.busy)
                    .help("HarborPlay")
                    .accessibilityIdentifier("harbor.menu")
                }
            }
            .task(id: refresh) { await session.refresh() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                Task { await session.refresh() }
            }
            .sheet(isPresented: $edit) { editor }
            .sheet(isPresented: $localGames) {
                LocalGameSheet(session: session)
            }
            .sheet(isPresented: $details) { storage }
            .alert("HarborPlay", isPresented: Binding(
                get: { session.failure != nil },
                set: { if !$0 { session.failure = nil } }
            )) {
                Button("OK") { session.failure = nil }
            } message: {
                Text(session.failure ?? "")
            }
    }

    private func run(_ id: String, steamOnly: Bool = false) {
        Task { await session.launch(id, steamOnly: steamOnly) }
    }

    private var storage: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("HarborPlay").font(.title2.bold())
            if let snapshot = session.snapshot {
                Text("Engine \(snapshot.plan.version ?? "unavailable") · \(snapshot.plan.memory >> 30) GB RAM")
                if let free = snapshot.freeGB { Text("\(free) GB free on the home volume") }
            }
            Text("Choose Set up HarborPlay, create a disk and sign in to Steam. Allow about 20 GB for SteamOS plus game storage. Keep Experimental game support on for compatible Easy Anti-Cheat games.")
            Text("To reuse an APFS library, quit other Steam clients. In HarborPlay settings, open Advanced and share the folder containing SteamLibrary. Enable Use as a Steam library, then restart HarborPlay.")
            Text("Only share with a trusted guest. Its administrator may be able to read other files accessible to your Mac account.")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                Link("Runtime release notes", destination: HarborPlan.releases)
                Spacer()
                Button("Done") { details = false }.keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width: 430).fixedSize(horizontal: false, vertical: true)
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
                        session.failure = nil
                        edit = false
                    }
                }.keyboardShortcut(.defaultAction).disabled(HarborPlan.appID(draft) == nil)
            }
        }.padding(24).frame(width: 410)
    }
}
