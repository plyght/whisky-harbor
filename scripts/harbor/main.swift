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
