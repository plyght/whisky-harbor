# Whisky Harbor

A native SwiftUI game library for Apple silicon. Open Windows software in a Wine bottle or launch a Steam game in a separate SteamOS VM through [HarborPlay](https://github.com/Bil0000/harborplay). BODYCAM is the initial selection.

**Experimental community fork.** HarborPlay reports testing BODYCAM. The app does not certify that any particular server will accept a client. SteamOS support varies by game, update and server policy. This project does not patch games or anti-cheat.

## Getting started

1. Download the Apple silicon build from a successful [Actions run](https://github.com/plyght/whisky-harbor/actions/workflows/harbor.yml), or build locally. Copy **Whisky Harbor.app** into Applications. The development build is ad-hoc signed and has no Apple notarization.
2. Select **SteamOS → Get HarborPlay**. Review the [publisher’s release](https://github.com/Bil0000/harborplay/releases/tag/v2.0.2). The app verifies the 2.0.2 disk image against a pinned SHA-256 before opening it. Install the separate HarborPlay app in Applications. It is also ad-hoc signed. Only install software you trust.
3. Return to Whisky Harbor. Select **Set up SteamOS**, create a disk and sign into Steam in HarborPlay. Allow about 20 GB for the system plus game storage. Wine and Rosetta setup are independent. SteamOS requires at least 16 GB RAM and macOS 15. Use macOS 26 or later for the faster graphics path.
4. Install the game from Steam in the guest. Leave Experimental game support enabled for compatible Easy Anti-Cheat titles. A Wine bottle’s game files do not automatically transfer to this disk.
5. With HarborPlay quit, **Play in SteamOS** requests the game by Steam app ID at boot. If the VM is running, switch to it and use Steam’s Play button. Select **Change game** to save another ID. From the Wine library, right-click a Steam game for **Open in SteamOS**.

## Build and test

Use Xcode 26.4 or newer with its macOS SDK on Apple silicon. Run `bash scripts/harbor/build.sh`. The app and zip are in `build/harbor`. Use `open "build/harbor/Whisky Harbor.app"` to launch. The workflow also exercises the game picker and captures the main window. It does not start a VM in a hosted runner.

The portable launch checks need Swift 6 and no game download.

```sh
swiftc -swift-version 6 Whisky/Harbor/HarborPlan.swift scripts/harbor/main.swift -o /tmp/harbor-check
/tmp/harbor-check
```

## Provenance

Based on [frankea/Whisky 3.10.5](https://github.com/frankea/Whisky/tree/db800ed2766d8852b122a3eb56b817e0870c70db), descended from [Whisky-App/Whisky](https://github.com/Whisky-App/Whisky). See [upstream notes and credits](UPSTREAM.md) and [GPL license](LICENSE). Modified in December 2026 with a SteamOS destination, host checks, game routing, revised first launch and library I/O. Upstream app updates and analytics are disabled in this fork. Wine engine downloads still come from the Whisky community project. The app keeps a separate bottle registry and retains the whisky URL scheme, which can conflict with other Whisky installations.

HarborPlay is installed separately from its publisher. Its source and bundled component licenses are available with its release. Neither Valve, Epic, Apple, the game developer nor the upstream projects endorse this fork.
