import Foundation

public struct VPhoneCommandBuilder: Sendable {
    public let libraryRoot: String?
    public init(libraryRoot: String?) { self.libraryRoot = libraryRoot }

    // Display chips (mockup task console). The CLI's `=== … ===` banners map to these.
    public static let createStages = ["Prepare", "Patch", "Restore", "Install CFW", "First boot"]

    // CLI banner (inner text of `=== … ===`) → display chip. Banners absent here
    // ("vm new", "JB Finalize", "Done", "Boot analysis") don't drive a chip.
    public static let createStageMap: [String: String] = [
        "fw prepare": "Prepare",
        "fw patch": "Patch",
        "Restore phase": "Restore",
        "CFW install (host-mount)": "Install CFW",
        "First boot": "First boot",
    ]

    /// The wizard's create variants mapped onto what v1.0.7+ `vm create` can
    /// express (the old `-V <variant>` is gone): patches come from `--preset`
    /// and the jailbreak from `--bootstrap roothide` (Irisin bootstrap +
    /// owngoal-bootstrap-vphone installed on first boot). regular and dev both
    /// use the CLI default — the standard preset already carries the
    /// entitlement & debug bypasses the "dev" card described.
    public static func variantFlags(_ variant: String) -> [String] {
        switch variant {
        case "less": return ["--preset", "minimal"]
        case "jb": return ["--bootstrap", "roothide"]
        case "exp": return ["--preset", "experimental", "--bootstrap", "roothide"]
        default: return []
        }
    }

    public func createArgs(
        name: String, variant: String, iphoneSource: String, cloudosSource: String,
        diskSizeGB: Int, cpu: Int, memoryMB: Int, ipswCache: String? = nil
    ) -> [String] {
        // v1.0.7+ dropped `-V <variant>` and `--root-popup`; `vm create` must run
        // as root and sets the resources itself (--cpu/--memory). The library
        // root and IPSW cache are always passed explicitly because sudo rewrites
        // HOME — without them the create would land in root's ~/.vphone.
        ["vm", "create", name] + Self.variantFlags(variant)
            + ["--iphone-source", iphoneSource, "--cloudos-source", cloudosSource,
               "--disk-size", String(diskSizeGB), "--cpu", String(cpu), "--memory", String(memoryMB),
               "-v", "--ipsw-cache", ipswCache ?? Self.defaultIPSWCache(),
               "--library-root", libraryRoot ?? AppEnvironment.defaultLibraryRoot()]
    }

    /// `vm create` needs root for the CFW host-mount. Wrap it in `sudo -A` with
    /// an askpass helper so the native macOS dialog provides the password — the
    /// app never sees it — while the task PTY still streams the CLI's output.
    /// The sh wrapper restores the Homebrew PATH (sudo resets PATH to its
    /// secure_path, which hides zstd/bsdtar and the Python restore bridge) and
    /// then execs the CLI. When the app itself already runs as root, run the
    /// CLI directly.
    static let sudoWrapper = """
        export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
        export PYTHONUNBUFFERED=1
        [ -n "$TERM" ] || export TERM=xterm-256color
        exec "$@"
        """

    public func createInvocation(
        cliPath: String, askPassPath: String?, name: String, variant: String,
        iphoneSource: String, cloudosSource: String, diskSizeGB: Int, cpu: Int, memoryMB: Int
    ) -> PrivilegedCommand {
        let argv = createArgs(name: name, variant: variant, iphoneSource: iphoneSource,
                              cloudosSource: cloudosSource, diskSizeGB: diskSizeGB,
                              cpu: cpu, memoryMB: memoryMB)
        if getuid() == 0 {
            return PrivilegedCommand(executable: URL(fileURLWithPath: cliPath), arguments: argv)
        }
        return PrivilegedCommand(
            executable: URL(fileURLWithPath: "/usr/bin/sudo"),
            arguments: ["-A", "/bin/sh", "-c", Self.sudoWrapper, "/bin/sh", cliPath] + argv,
            environment: askPassPath.map { ["SUDO_ASKPASS": $0] })
    }

    public static func defaultIPSWCache() -> String {
        if let root = ProcessInfo.processInfo.environment["VPHONE_ROOT"], !root.isEmpty {
            return root + "/ipsws"
        }
        return NSHomeDirectory() + "/.vphone/ipsws"
    }

    public func exportArgs(name: String, out: String) -> [String] {
        withLibraryRoot(["vm", "export", name, "-o", out])
    }

    public func importArgs(archive: String, name: String) -> [String] {
        withLibraryRoot(["vm", "import", archive, "-n", name])
    }

    private func withLibraryRoot(_ argv: [String]) -> [String] {
        guard let libraryRoot else { return argv }
        return argv + ["--library-root", libraryRoot]
    }
}

/// An argv plus the environment it must run with (askpass for sudo).
public struct PrivilegedCommand: Sendable {
    public let executable: URL
    public let arguments: [String]
    public let environment: [String: String]?

    public init(executable: URL, arguments: [String], environment: [String: String]? = nil) {
        self.executable = executable
        self.arguments = arguments
        self.environment = environment
    }
}
