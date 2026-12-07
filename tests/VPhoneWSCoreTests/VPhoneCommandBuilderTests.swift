import Foundation
import Testing
@testable import VPhoneWSCore

@Test func createArgsMatchInstalledCLI() {
    let b = VPhoneCommandBuilder(libraryRoot: "/lib")
    #expect(
        b.createArgs(name: "a", variant: "jb", iphoneSource: "26.3", cloudosSource: "26.4",
                     diskSizeGB: 128, cpu: 6, memoryMB: 4096, ipswCache: "/ipsws") ==
        ["vm", "create", "a", "--bootstrap", "roothide",
         "--iphone-source", "26.3", "--cloudos-source", "26.4",
         "--disk-size", "128", "--cpu", "6", "--memory", "4096", "-v",
         "--ipsw-cache", "/ipsws", "--library-root", "/lib"])
}

@Test func variantFlagsMapToPresetAndBootstrap() {
    #expect(VPhoneCommandBuilder.variantFlags("less") == ["--preset", "minimal"])
    #expect(VPhoneCommandBuilder.variantFlags("regular") == [])
    #expect(VPhoneCommandBuilder.variantFlags("dev") == [])
    #expect(VPhoneCommandBuilder.variantFlags("jb") == ["--bootstrap", "roothide"])
    #expect(VPhoneCommandBuilder.variantFlags("exp") == ["--preset", "experimental", "--bootstrap", "roothide"])
}

@Test func createInvocationWrapsInSudoAskPass() throws {
    try #require(getuid() != 0, "the sudo wrapping is skipped when already root")
    let b = VPhoneCommandBuilder(libraryRoot: "/lib")
    let inv = b.createInvocation(
        cliPath: "/opt/homebrew/bin/vphone-cli", askPassPath: "/ap/askpass.sh",
        name: "a", variant: "regular", iphoneSource: "s1", cloudosSource: "s2",
        diskSizeGB: 64, cpu: 8, memoryMB: 8192)
    #expect(inv.executable.path == "/usr/bin/sudo")
    #expect(inv.arguments.first == "-A")
    #expect(inv.arguments.count > 2 && inv.arguments[1] == "/bin/sh" && inv.arguments[2] == "-c")
    // sudo -A /bin/sh -c <wrapper> /bin/sh <cliPath> <vm create argv…>
    #expect(inv.arguments[4] == "/bin/sh" && inv.arguments[5] == "/opt/homebrew/bin/vphone-cli")
    #expect(inv.arguments.contains("vm") && inv.arguments.contains("create"))
    // The library root is always explicit — sudo rewrites HOME.
    #expect(inv.arguments.contains("--library-root"))
    #expect(inv.arguments[inv.arguments.count - 1] == "/lib")
    #expect(inv.environment?["SUDO_ASKPASS"] == "/ap/askpass.sh")
}

@Test func exportAndImportArgs() {
    let b = VPhoneCommandBuilder(libraryRoot: nil)
    #expect(b.exportArgs(name: "a", out: "/tmp/a.tar.xz") == ["vm", "export", "a", "-o", "/tmp/a.tar.xz"])
    #expect(b.importArgs(archive: "/tmp/a.tar.xz", name: "restored") == ["vm", "import", "/tmp/a.tar.xz", "-n", "restored"])
}
