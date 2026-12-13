// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct LocalGameSheet: View {
    @ObservedObject var session: HarborSession
    @Environment(\.dismiss) private var dismiss
    @State private var imported: String?
    @State private var available = LocalGames.standard.hasImports
    @State private var error: String?
    @State private var transfer: Task<String, Error>?
    private let games = LocalGames.standard

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Install Local Game").font(.title2.bold())
            Text("Choose a Windows .exe, or its whole game folder if it needs other files. Whisky copies it to Local Games on this Mac.")
            HStack {
                Button("Choose File or Folder…", action: choose)
                    .disabled(transfer != nil)
                if transfer != nil {
                    ProgressView().controlSize(.small)
                    Text("Copying…")
                } else if available {
                    Button("Show in Finder") { NSWorkspace.shared.open(games.root) }
                }
            }
            if let error {
                Text(error).foregroundStyle(.red)
            }
            if available {
                Divider()
                Text("In SteamOS, choose Power → Switch to Desktop. In Steam, choose Games → Add a Non-Steam Game → Browse.")
                HStack {
                    Text(guestPath).font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled).lineLimit(2).truncationMode(.middle)
                    Spacer()
                    Button("Copy Path") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(guestPath, forType: .string)
                    }
                }
                Text("Add the .exe. In Properties → Compatibility, force Proton Experimental, then press Play.")
                DisclosureGroup("After running an installer") {
                    Text("Install to Z:\\home\\steamos\\Games\\MyGame. In the same shortcut’s Properties, set Target to the game’s .exe in /home/steamos/Games/MyGame and Start In to its folder. Portable games can use the original shortcut.")
                        .font(.callout).textSelection(.enabled).padding(.top, 4)
                }
            }
            Text("This session shares Local Games in place of your usual shared folder. Use only trusted games. A SteamOS administrator could access other files on your Mac.")
                .font(.callout).foregroundStyle(.secondary)
            if session.snapshot?.plan.running == true {
                Text("Quit HarborPlay before opening Local Games.").font(.callout)
            }
            HStack {
                Spacer()
                Button(transfer == nil ? "Close" : "Cancel Copy") {
                    if let transfer { transfer.cancel() } else { dismiss() }
                }.keyboardShortcut(.cancelAction).accessibilityIdentifier("local.close")
                Button("Open in HarborPlay") {
                    dismiss()
                    Task { await session.launch("", local: true) }
                }
                .disabled(!available || transfer != nil || session.busy || session.snapshot?.plan.running == true)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22).frame(width: 460).fixedSize(horizontal: false, vertical: true)
        .interactiveDismissDisabled(transfer != nil)
        .task { await session.refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { event in
            guard let app = event.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == HarborPlan.bundleID else { return }
            Task { await session.refresh() }
        }
    }

    private var guestPath: String {
        LocalGames.mount + (imported.map { "/" + $0 } ?? "")
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.exe, .folder]
        panel.prompt = "Copy to Local Games"
        panel.message = "For a multi-file installer, select its dedicated folder with all data files."
        guard panel.runModal() == .OK, let source = panel.url else { return }
        error = nil
        let job = Task.detached(priority: .userInitiated) { try LocalGames.standard.stage(source) }
        transfer = job
        Task {
            defer { transfer = nil }
            do {
                imported = try await job.value
                available = true
            } catch is CancellationError {
                self.error = nil
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
