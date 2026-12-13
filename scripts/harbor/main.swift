import Foundation

var p = HarborPlan(silicon: true, memory: 16 << 30, version: nil, running: false, hasDisk: false)
let id = String(HarborPlan.bodycam)
precondition(p.action(for: id) == .unavailable)
p.version = "2.0.1"
precondition(p.action(for: id) == .unavailable)
p.version = "2.0.2"
precondition(p.action(for: id).arguments == [])
p.hasDisk = true
precondition(p.action(for: id).arguments == ["--launch-app", "2406770"])
p.version = "2.0.10"
precondition(p.action(for: "  123 ").arguments == ["--launch-app", "123"])
for invalid in ["", "0", "-12", "+12", "4294967296", "0x42", "012", "42;date", "4 2", "٤٢", "42\n--new"] {
    precondition(p.action(for: invalid) == .invalidID)
}
p.running = true
precondition(p.action(for: id) == .resume && p.action(for: id).arguments == nil)
p.memory -= 1
precondition(p.action(for: id) == .unsupported)
p.memory += 1
p.silicon = false
precondition(p.action(for: id) == .unsupported)
print("Harbor launch plan passed")

func checkLocalGames() throws {
    let fm = FileManager.default
    let base = fm.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? fm.removeItem(at: base) }
    let library = LocalGames(root: base.appending(path: "Whisky Harbor/Local Games"))
    let folder = base.appending(path: "My Game")
    let binary = folder.appending(path: "Binaries/Game.EXE")
    let sidecar = folder.appending(path: "data.bin")
    try fm.createDirectory(at: binary.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("fixture".utf8).write(to: binary)
    try Data("assets".utf8).write(to: sidecar)
    precondition(!library.hasImports)
    let first = try library.stage(binary)
    precondition(first == "Game" && library.hasImports)
    precondition(!fm.fileExists(atPath: library.root.appending(path: "Game/data.bin").path))
    let second = try library.stage(folder)
    precondition(second == "My Game")
    for item in ["My Game/data.bin", "My Game/Binaries/Game.EXE", "Game/Game.EXE"] {
        let copy = try Data(contentsOf: library.root.appending(path: item))
        precondition(copy == Data((item.hasSuffix(".bin") ? "assets" : "fixture").utf8))
    }
    let duplicate = try library.stage(binary)
    precondition(duplicate == "Game (2)")
    do { _ = try library.stage(sidecar); fatalError("accepted non-executable") }
    catch LocalGames.Problem.invalid {}
    do { _ = try library.stage(base); fatalError("recursive copy") }
    catch LocalGames.Problem.unsafe {}
    try fm.createSymbolicLink(at: folder.appending(path: "link"), withDestinationURL: base)
    do { _ = try library.stage(folder); fatalError("followed a link") }
    catch LocalGames.Problem.unsafe {}
    let entries = try fm.contentsOfDirectory(atPath: library.root.path)
    precondition(entries.count == 3)
    let leftovers = try fm.contentsOfDirectory(atPath: library.root.deletingLastPathComponent().path)
    precondition(leftovers == ["Local Games"])
    var plan = HarborPlan(silicon: true, memory: 16 << 30, version: "2.0.2", running: false, hasDisk: false)
    precondition(plan.action(for: "", local: true) == .localGames)
    plan.hasDisk = true
    let args = plan.action(for: "2406770", local: true).arguments
    precondition(args == ["--share", LocalGames.standard.root.path, "--share-mount",
                          "/home/steamos/WhiskyGames", "--no-share-library"])
    plan.running = true
    precondition(plan.action(for: "", local: true) == .quitRequired)
    print("Local game staging and launch tests passed")
}
try checkLocalGames()
