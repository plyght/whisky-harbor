//
//  LibraryView.swift
//  Whisky
//
//  This file is part of Whisky.
//
//  Whisky is free software: you can redistribute it and/or modify it under the terms
//  of the GNU General Public License as published by the Free Software Foundation,
//  either version 3 of the License, or (at your option) any later version.
//
//  Whisky is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY;
//  without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
//  See the GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License along with Whisky.
//  If not, see https://www.gnu.org/licenses/.
//

import AppKit
import SwiftUI
import WhiskyKit

/// Everything worth launching, across every bottle, most recently played first.
///
/// This is the home screen because it is the thing people open Whisky to do. A
/// bottle is a Wine prefix, which is an implementation detail of running a
/// Windows program on a Mac, and it only earns space on screen once there is
/// more than one of them.
///
/// Entries come from ``LibraryCatalogue``, so Steam games sit beside pinned
/// programs and a future launcher needs no change here.
struct LibraryView: View {
    @EnvironmentObject var bottleVM: BottleVM
    @Binding var selectedBottle: URL?
    /// Toggled by the toolbar's refresh button. Folded into the reload trigger
    /// because the bottle list is unchanged by a refresh, so watching only that
    /// left the button spinning without rebuilding anything.
    @Binding var refresh: Bool
    let needsWine: Bool
    let addWindowsApp: () -> Void
    @AppStorage("harbor.game.id") private var gameID = String(HarborPlan.bodycam)
    @State private var showGame = false

    @AppStorage("librarySort") private var sort: LibrarySort = .recent

    @StateObject private var model = LibraryModel()
    @State private var search: String = ""

    private var bottles: [Bottle] { bottleVM.bottles.filter(\.isAvailable) }

    private var visible: [LibraryRow] {
        guard !search.isEmpty else { return model.rows }
        return model.rows.filter { $0.item.name.localizedCaseInsensitiveContains(search) }
    }

    /// Every input that changes what the grid should contain. Pins live in
    /// bottle settings, so a program pinned in the bottle screen shows up here
    /// without a relaunch.
    private var reloadTrigger: String {
        let pins = bottles.flatMap { $0.settings.pins.map(\.name) }
        return (bottles.map(\.url.path) + pins + ["\(refresh)"]).joined(separator: "\u{1F}")
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if search.isEmpty {
                        HarborView(gameID: $gameID, refresh: $refresh)
                            .id("featuredGame")
                    }
                    if model.rows.isEmpty && search.isEmpty {
                        onboarding
                    } else if visible.isEmpty {
                        ContentUnavailableView.search(text: search)
                    } else {
                        Text("Games & apps").font(.title2.bold())
                        grid
                    }
                }
                .frame(maxWidth: 1160, alignment: .leading)
                .padding(22).frame(maxWidth: .infinity)
            }
            .onChange(of: showGame) {
                withAnimation { proxy.scrollTo("featuredGame", anchor: .top) }
            }
        }
        .navigationTitle("library.title")
        .searchable(text: $search, prompt: Text("library.search"))
        .toolbar { sortMenu }
        .toast($model.toast)
        .task(id: reloadTrigger) {
            if !bottles.isEmpty { await model.reload(bottles: bottles) }
            else { model.clearLibrary() }
        }
        .onChange(of: sort, initial: true) {
            model.sort = sort
        }
        .onDisappear {
            model.stopTracking()
        }
        .alert(
            "library.launch.failed",
            isPresented: Binding(
                get: { model.launchError != nil },
                set: { if !$0 { model.launchError = nil } }
            )
        ) {
            Button("button.ok") { model.launchError = nil }
        } message: {
            Text(model.launchError ?? "")
        }
    }

    private var sortMenu: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Picker("library.sort", selection: $sort) {
                    ForEach(LibrarySort.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                Label("library.sort", systemImage: "arrow.up.arrow.down")
            }
            .accessibilityIdentifier("library.sort")
        }
    }

    private func openSteamOS(_ id: Int) {
        search = ""
        gameID = String(id)
        showGame.toggle()
    }

    private var grid: some View {
        LazyVGrid(
            // 180 rather than 220 so two columns fit at the window's own
            // minimum width, where the sidebar leaves about 330pt: one
            // column of landscape cards is a list with wasted space.
            columns: [GridItem(.adaptive(minimum: 180, maximum: 320), spacing: 14)],
            spacing: 14
        ) {
            ForEach(visible) { row in
                LibraryCard(
                    item: row.item,
                    bottleName: row.bottleName,
                    lastPlayed: row.lastPlayed,
                    state: model.state(for: row.item),
                    launch: {
                        if case let .steam(id) = row.item.launch, id == HarborPlan.bodycam {
                            openSteamOS(id)
                        } else {
                            model.launch(row, bottles: bottles)
                        }
                    }
                )
                .contextMenu { menu(for: row) }
            }
        }
    }

    @ViewBuilder
    private func menu(for row: LibraryRow) -> some View {
        if case let .steam(id) = row.item.launch {
            Button("Play with HarborPlay…") { openSteamOS(id) }
            Button("Run with Wine") { model.launch(row, bottles: bottles) }
        } else {
            Button("button.run") { model.launch(row, bottles: bottles) }
        }
        if model.state(for: row.item) == .running {
            Button("library.card.stop") { model.stop(row, bottles: bottles) }
        }
        Divider()
        if case let .program(url) = row.item.launch {
            Button("button.showInFinder") {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
            Button("library.card.unpin", role: .destructive) { unpin(url, in: row.item.bottleURL) }
        }
        // Per-program settings live inside the bottle's own navigation stack,
        // which the library cannot push onto, so this is as close as the menu
        // gets without a deep link into it.
        Button("library.card.configure") {
            selectedBottle = row.item.bottleURL
        }
    }

    private func unpin(_ url: URL, in bottleURL: URL) {
        guard let bottle = bottles.first(where: { $0.url == bottleURL }) else { return }
        // Recorded here and not only by `pinned`'s setter: the library lists
        // pins straight from bottle settings, so the bottle may have no
        // `Program` for this one, and the Start Menu scan would pin it again.
        bottle.settings.unpin(url)
        if let program = bottle.programs.first(where: { $0.url == url }) {
            program.pinned = false
        }
    }

    private var onboarding: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("Games & apps").font(.title2.bold())
            HStack(spacing: 15) {
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 25)).foregroundStyle(.indigo)
                    .frame(width: 52, height: 52).background(.indigo.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 4) {
                    Text(bottles.isEmpty ? "Run Windows apps with Wine" : "Add a game to your library").font(.headline)
                    Text(bottles.isEmpty ? "Install Steam or a Windows app in a bottle. No virtual machine required."
                         : "Pin a program in a bottle or install a game in Steam.")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if let bottle = bottles.first {
                    Button("Open bottle") { selectedBottle = bottle.url }
                } else {
                    Button(needsWine ? "Set up Wine" : "New bottle", action: addWindowsApp)
                        .controlSize(.large).accessibilityIdentifier("library.wine")
                }
            }
            .padding(16)
            .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 18))
        }
    }
}
