# Whisky Harbor

A native SwiftUI game library for Apple silicon. Open Windows software in a Wine bottle or launch a Steam game in a separate SteamOS VM through [HarborPlay](https://github.com/Bil0000/harborplay). BODYCAM is the initial selection.

**Experimental community fork.** HarborPlay reports testing BODYCAM. The app does not certify that any particular server will accept a client. SteamOS support varies by game, update and server policy. This project does not patch games or anti-cheat.

![Whisky Harbor library on macOS 27](images/harbor-macOS-27.png)

*Captured during the [macOS 27 UI test](https://github.com/plyght/whisky-harbor/actions/runs/49050409982). The hosted Mac has less than 16 GB of memory, so its HarborPlay button shows the hardware requirement. On a supported Mac it offers setup or Play.*

[View the macOS 26 screenshot](images/harbor-macOS-26.png) · [Download the tested Apple silicon build](https://github.com/plyght/whisky-harbor/actions/runs/49050108120/artifacts/16649116768)

## Getting started

1. Sign into GitHub and open a successful [Actions run](https://github.com/plyght/whisky-harbor/actions/workflows/harbor.yml). Download **Whisky-Harbor-arm64** from Artifacts. Unzip the download, then open the inner app zip. Copy **Whisky Harbor.app** into Applications. The development build is ad-hoc signed and has no Apple notarization.
2. For ordinary Windows apps, choose **Set up Wine**. For the optional SteamOS route, select **Set up HarborPlay** in the library. Review the [publisher’s release](https://github.com/Bil0000/harborplay/releases/tag/v2.0.2). The app verifies the 2.0.2 disk image against a pinned SHA-256 before opening it. Install the separate HarborPlay app in Applications. It is also ad-hoc signed. Only install software you trust.
3. Return to Whisky Harbor. Select **Set up SteamOS**, create a disk and sign into Steam in HarborPlay. Allow about 20 GB for the system plus game storage. Wine and Rosetta setup are independent. SteamOS requires at least 16 GB RAM and macOS 15. Use macOS 26 or later for the faster graphics path.
4. Choose a game in Steam. If you already have files, see shared storage below. Leave Experimental game support enabled for compatible Easy Anti-Cheat titles. A Wine bottle’s game files do not automatically transfer to this disk.
5. With HarborPlay quit, **Play** requests the game by Steam app ID at boot. If the VM is running, switch to it and use Steam’s Play button. Select **Change game** to save another ID. From the Wine library, right-click a Steam game for **Play with HarborPlay**.

## One library

Ordinary games use Wine directly. No VM runs in the background for Wine. The featured Steam game uses HarborPlay only on demand. The first screen offers both choices. Wine setup is optional.

To reuse an APFS Steam library, quit other Steam clients. In HarborPlay → Settings → Advanced, choose the parent of `SteamLibrary` as **Shared folder**, enable **Use as a Steam library**, and restart HarborPlay. The guest and Whisky Harbor can discover `SteamLibrary/steamapps`. Steam may verify or update platform-specific files. A default Wine bottle is not automatically shared. This fork only reads shared app manifests and never moves game folders.

**Sharing is optional.** HarborPlay warns that virtio-fs does not guarantee confinement to the chosen folder. Guest root may read other files available to your Mac account. Only enable it with a trusted guest.

## What was tested

- The [macOS 26.7.3 build and UI test](https://github.com/plyght/whisky-harbor/actions/runs/49050108120) passed on arm64. The inner zip for this build has SHA-256 `4e766a51784dabf22cfb412793dc546e2d256892e7f48f3202626f6cca59b544`.
- The [macOS 27.0.1 UI test](https://github.com/plyght/whisky-harbor/actions/runs/49050409982) launched the app and checked the Wine entry point, game selector, invalid ID rejection and BODYCAM preset. The same workflow ran 45 library and routing tests on macOS 26.
- The [HarborPlay checks](https://github.com/plyght/whisky-harbor/actions/runs/49050108133) verified the publisher’s disk image, app signature, startup options and Steam launch handoff. All 32 setup and 10 shared-library fixture tests passed.

[Compatibility CI](https://github.com/plyght/whisky-harbor/actions/workflows/compatibility.yml) checks the pinned HarborPlay 2.0.2 release on macOS and its Steam setup scripts with synthetic fixtures on Linux. It does not authenticate a protected session. The GitHub-hosted Mac is a VM, so HarborPlay cannot boot its guest there. [Epic’s official client/server sample](https://dev.epicgames.com/docs/epic-online-services/trust-and-safety/anti-cheat-interfaces/anti-cheat-samples) requires an EAC-enabled EOS product. A native macOS sample alone would not exercise this Proton route.

## Build and test

Use Xcode 26.4 or newer with its macOS SDK on Apple silicon. Run `bash scripts/harbor/build.sh`. The app and zip are in `build/harbor`. Use `open "build/harbor/Whisky Harbor.app"` to launch. The workflow also exercises the game picker and captures the main window. It does not start a VM in a hosted runner.

The portable launch checks need Swift 6 and no game download.

```sh
swiftc -swift-version 6 Whisky/Harbor/HarborPlan.swift scripts/harbor/main.swift -o /tmp/harbor-check
/tmp/harbor-check
```

## Provenance

Based on [frankea/Whisky 3.10.5](https://github.com/frankea/Whisky/tree/db800ed2766d8852b122a3eb56b817e0870c70db), descended from [Whisky-App/Whisky](https://github.com/Whisky-App/Whisky). See [upstream notes and credits](UPSTREAM.md) and [GPL license](LICENSE). Modified in December 2026 with an optional SteamOS launch path, host checks, game routing, revised first launch and library I/O. Upstream app updates and analytics are disabled in this fork. Wine engine downloads still come from the Whisky community project. The app keeps a separate bottle registry and retains the whisky URL scheme, which can conflict with other Whisky installations.

HarborPlay is installed separately from its publisher. Its source and bundled component licenses are available with its release. Neither Valve, Epic, Apple, the game developer nor the upstream projects endorse this fork.
