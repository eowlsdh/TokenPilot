import Foundation

/// Resolves CLI executables safely inside GUI `.app` processes whose launchd `PATH`
/// is minimal and often excludes Homebrew, nvm, volta, bun, or `~/.local/bin`.
public enum CLIExecutableResolver {
    public static func resolve(
        command: String,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        fileManager: FileManager = .default,
        homeDirectory: URL? = nil
    ) -> URL? {
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        func trustedURL(_ rawPath: String) -> URL? {
            let expanded = (rawPath as NSString).expandingTildeInPath
            guard expanded.hasPrefix("/") else { return nil }
            let url = URL(fileURLWithPath: expanded).resolvingSymlinksInPath().standardizedFileURL
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory),
                  !isDirectory.boolValue,
                  fileManager.isExecutableFile(atPath: url.path) else {
                return nil
            }
            return url
        }

        if trimmed.contains("/") {
            return trustedURL(trimmed)
        }

        var searchDirectories: [String] = []
        let resolvedHomePath = resolvedHomeDirectory(
            environment: environment,
            explicitHome: homeDirectory,
            fileManager: fileManager
        )

        if let homePath = resolvedHomePath {
            let homeURL = URL(fileURLWithPath: homePath, isDirectory: true)
            let directHomeBins = [
                ".local/bin",
                ".bun/bin",
                ".volta/bin",
                ".opencode/bin",
                ".asdf/shims",
                ".mise/shims",
                ".npm-global/bin"
            ]
            for relative in directHomeBins {
                searchDirectories.append(homeURL.appendingPathComponent(relative, isDirectory: true).path)
            }

            // nvm and fnm keep per-version node bins; check newest versions first.
            searchDirectories.append(contentsOf: versionedNodeBinDirectories(
                base: homeURL.appendingPathComponent(".nvm/versions/node", isDirectory: true),
                subpath: "bin",
                fileManager: fileManager
            ))
            searchDirectories.append(contentsOf: versionedNodeBinDirectories(
                base: homeURL.appendingPathComponent(".fnm/node-versions", isDirectory: true),
                subpath: "installation/bin",
                fileManager: fileManager
            ))
        }

        searchDirectories.append(contentsOf: [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/opt/local/bin",
            "/usr/bin",
            "/bin"
        ])

        if let pathValue = environment["PATH"] {
            for directory in pathValue.split(separator: ":").map(String.init) where directory.hasPrefix("/") {
                searchDirectories.append(directory)
            }
        }

        var seen = Set<String>()
        for directory in searchDirectories where seen.insert(directory).inserted {
            let candidate = URL(fileURLWithPath: directory, isDirectory: true)
                .appendingPathComponent(trimmed)
                .path
            if let url = trustedURL(candidate) {
                return url
            }
        }
        return nil
    }

    private static func resolvedHomeDirectory(
        environment: [String: String],
        explicitHome: URL?,
        fileManager: FileManager
    ) -> String? {
        if let explicitHome {
            return explicitHome.standardizedFileURL.path
        }
        if let envHome = environment["HOME"]?.trimmingCharacters(in: .whitespacesAndNewlines),
           envHome.hasPrefix("/") {
            return envHome
        }
        let fallback = fileManager.homeDirectoryForCurrentUser.standardizedFileURL.path
        return fallback.hasPrefix("/") ? fallback : nil
    }

    private static func versionedNodeBinDirectories(
        base: URL,
        subpath: String,
        fileManager: FileManager
    ) -> [String] {
        guard let entries = try? fileManager.contentsOfDirectory(
            at: base,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return entries
            .sorted { $0.lastPathComponent.compare($1.lastPathComponent, options: .numeric) == .orderedDescending }
            .map { $0.appendingPathComponent(subpath, isDirectory: true).path }
    }
}
