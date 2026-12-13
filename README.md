# Whisky Harbor

One Mac app for Wine bottles and Steam games. Whisky runs ordinary Windows apps directly through Wine. The optional HarborPlay engine runs supported Steam titles in SteamOS, including games that support Easy Anti-Cheat through Proton. It starts only when requested.

[Download the tested Apple silicon build](https://github.com/plyght/whisky-harbor/actions/runs/49051766793/artifacts/16650130308) · [View the macOS 26 screenshot](images/harbor-macOS-26.png)

![Whisky Harbor on macOS 27](images/harbor-macOS-27.png)

## Install

Sign in to GitHub and download **Whisky-Harbor-arm64** from the [latest successful app build](https://github.com/plyght/whisky-harbor/actions/workflows/harbor.yml). Extract the artifact and its inner zip. Move **Whisky Harbor.app** to Applications. The Apple silicon app is ad-hoc signed and has no Apple notarization. Install only a build you trust.

The app includes [HarborPlay 2.0.2](https://github.com/Bil0000/harborplay/releases/tag/v2.0.2) as a signed helper. You do not need to install HarborPlay separately. Quit any running copy before switching. The helper uses HarborPlay’s existing preferences and SteamOS disk. It opens the SteamOS VM in its own window. If the helper offers an update, skip it and update Whisky Harbor as a whole to keep the tested versions together.

## Play

- **Wine.** Choose **Set up Wine** and create a bottle. Install the Windows programs or games you want in that bottle.
- **SteamOS.** Choose **Set up HarborPlay** in the empty library or from the game controller menu. On the first run, review Valve’s terms, choose **Create New Disk**, then sign in to Steam. Allow about 20 GB for SteamOS plus game storage. HarborPlay needs Apple silicon, macOS 15 or later and at least 16 GB of memory. SteamOS downloads directly from Valve.
- **Games.** Right-click a Steam game in the library and choose **Play with HarborPlay**. The controller menu also offers **Choose Game…** for a Steam app ID, including a BODYCAM preset. After setup, choose **Play** from the menu to request the game at boot. If SteamOS is running, use the Steam window to start a game. Supported EAC titles use HarborPlay’s default Experimental game support setting.

## Reuse game files

To reuse an APFS Steam library, quit other Steam clients. In the SteamOS window’s HarborPlay settings, open **Advanced**, choose the parent of `SteamLibrary` as **Shared folder**, enable **Use as a Steam library**, then restart HarborPlay. The controller menu lists games discovered under `SteamLibrary/steamapps`. Steam may verify or update platform-specific files. Wine bottles are never shared automatically.

**Sharing is optional.** HarborPlay warns that virtio-fs does not guarantee confinement to the chosen folder. Guest root may read other files available to your Mac account. Only enable it with a trusted guest.

## Verify and build

[Compatibility checks](https://github.com/plyght/whisky-harbor/actions/workflows/compatibility.yml) exercise the original HarborPlay release and temporary Steam libraries. The app build tests the embedded helper, verifies its hypervisor entitlement and checks the nested signatures. The UI workflows capture the native window on [macOS 26.7.3](https://github.com/plyght/whisky-harbor/actions/runs/49051766793) and [macOS 27.0.1](https://github.com/plyght/whisky-harbor/actions/runs/49051766798).

GitHub’s virtual Macs cannot boot this SteamOS guest. A successful build does not confirm a live EAC session, game performance or server acceptance. Compatibility varies by game and update. This project makes no changes to EAC.

Build on Apple silicon with Xcode 26.6 or 27. Run `bash scripts/harbor/build.sh` and open `build/harbor/Whisky Harbor.app`. Xcode downloads the engine from the pinned release during the build and checks the SHA-256 before embedding it. To test launch decisions with Swift 6 and no game download, run

```sh
swiftc -swift-version 6 Whisky/Harbor/HarborPlan.swift scripts/harbor/main.swift -o /tmp/harbor-check
/tmp/harbor-check
```

## Source and licenses

This community fork is based on [frankea/Whisky 3.10.5](https://github.com/frankea/Whisky/tree/db800ed2766d8852b122a3eb56b817e0870c70db), descended from [Whisky-App/Whisky](https://github.com/Whisky-App/Whisky). See [upstream credits](UPSTREAM.md) and [GPL license](LICENSE). December 2026 changes include the integrated SteamOS engine, revised setup, sidebar and library I/O. Upstream Whisky app updates and analytics are disabled. Wine engine downloads still come from the community project. The app has a separate bottle registry and retains the whisky URL scheme, which can conflict with other Whisky installations.

The unmodified [HarborPlay helper](https://github.com/Bil0000/harborplay/tree/d4c228fe1c15fcc5e63348b6abd9dcf1d34c54e6) runs as its own process and retains its license files, settings and version checks. See its [notices](https://github.com/Bil0000/harborplay/blob/v2.0.2/NOTICE) and [corresponding GPL and LGPL sources](https://github.com/Bil0000/harborplay/releases/download/v2.0.2/HarborPlay-2.0.2-gpl-sources.tar). The same source archive is available as **HarborPlay-corresponding-sources** beside the app artifact. SteamOS, Steam and games are not distributed in this app.
