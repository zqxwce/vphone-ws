import Foundation

/// sudo's askpass helper for privileged commands. `vm create` needs root (CFW
/// host-mount) and the CLI no longer elevates itself, so the app runs it under
/// `sudo -A` with this helper: it shows the native macOS auth dialog via
/// osascript and prints the password for sudo only — the app never sees it.
public enum SudoAskPass {
    /// Install (or refresh) the helper script and return its path. The file is
    /// deterministic and rewritten idempotently, owned 0700 like its directory.
    public static func install() -> URL? {
        let fm = FileManager.default
        guard let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("vphone-ws", isDirectory: true)
        else { return nil }
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true,
                                attributes: [.posixPermissions: 0o700])
        let url = dir.appendingPathComponent("askpass.sh")
        guard fm.createFile(atPath: url.path, contents: Data(script.utf8),
                            attributes: [.posixPermissions: 0o700]) else { return nil }
        return url
    }

    static let script = """
        #!/bin/sh
        # vphone-ws askpass: the native macOS auth dialog, printed for sudo only.
        exec /usr/bin/osascript -e 'text returned of (display dialog "vphone-ws needs your administrator password to install the custom firmware:" with title "vphone-ws" with icon caution default answer "" with hidden answer)'
        """
}
