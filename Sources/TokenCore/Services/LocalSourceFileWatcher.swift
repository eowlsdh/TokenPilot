import Foundation
import Dispatch
#if canImport(CoreServices)
import CoreServices
#endif
import os

/// Watches local provider root directories recursively using macOS `FSEvents` (with debounce + cooldown)
/// so atomic renames, newly created daily folders (`~/.codex/sessions/YYYY/MM/DD`), and project logs
/// trigger refreshes within ~1–2 seconds using zero extra file descriptors.
public final class LocalSourceFileWatcher: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.tokenpilot.source-watcher", qos: .utility)
    private let lock = OSAllocatedUnfairLock()
    private let debounceInterval: TimeInterval
    private let minimumCooldown: TimeInterval

    #if canImport(CoreServices)
    private var stream: FSEventStreamRef?
    #endif
    private var watchedPaths: Set<String> = []
    private var debounceWorkItem: DispatchWorkItem?
    private var lastFiredAt: Date = .distantPast
    private var onChangeHandler: (@Sendable () -> Void)?

    public init(debounceInterval: TimeInterval = 1.5, minimumCooldown: TimeInterval = 3.0) {
        self.debounceInterval = max(debounceInterval, 0.05)
        self.minimumCooldown = max(minimumCooldown, 0)
    }

    deinit {
        stop()
    }

    public func start(directories: [URL], onChange: @escaping @Sendable () -> Void) {
        let existingDirectories = Self.normalizedExistingDirectories(from: directories)
        let nextPaths = Set(existingDirectories.map(\.path))

        queue.async { [weak self] in
            guard let self else { return }
            self.lock.withLock {
                self.onChangeHandler = onChange
            }
            if nextPaths == self.watchedPaths, self.hasActiveStreamOnQueue {
                return
            }
            self.teardownStreamOnQueue()
            self.watchedPaths = nextPaths
            guard !existingDirectories.isEmpty else { return }
            self.attachStreamOnQueue(for: existingDirectories)
        }
    }

    public func stop() {
        queue.sync {
            debounceWorkItem?.cancel()
            debounceWorkItem = nil
            lock.withLock {
                onChangeHandler = nil
            }
            watchedPaths.removeAll()
            teardownStreamOnQueue()
        }
    }

    public static func defaultWatchedDirectories(
        settings: AppSettings,
        pathResolver: DefaultPathResolver = DefaultPathResolver(),
        fileManager: FileManager = .default
    ) -> [URL] {
        var directories: [URL] = []

        func appendParentOrDirectory(_ path: String) {
            let expanded = expandTilde(path.trimmingCharacters(in: .whitespacesAndNewlines))
            guard !expanded.isEmpty else { return }
            let url = URL(fileURLWithPath: expanded)
            var isDir: ObjCBool = false
            if fileManager.fileExists(atPath: url.path, isDirectory: &isDir) {
                directories.append(isDir.boolValue ? url : url.deletingLastPathComponent())
            } else {
                let parent = url.deletingLastPathComponent()
                if fileManager.fileExists(atPath: parent.path, isDirectory: &isDir), isDir.boolValue {
                    directories.append(parent)
                }
            }
        }

        // FSEvents is recursive, so watching top-level roots automatically captures
        // newly created daily subdirectories (e.g. ~/.codex/sessions/2026/11/28) and projects.
        if settings.isProviderEnabled(.claude) {
            appendParentOrDirectory(settings.claudeStatusFilePath)
            appendParentOrDirectory(pathResolver.claudeStatuslineURL.path)
            let projectRoots = pathResolver.resolveDefaultPaths(for: .claude)
                .filter { ["projects", "config_projects"].contains($0.kind) && $0.exists && $0.readable }
                .map { URL(fileURLWithPath: $0.path, isDirectory: true) }
            directories.append(contentsOf: projectRoots)
        }

        if settings.isProviderEnabled(.gemini) {
            appendParentOrDirectory(settings.geminiTelemetryLogPath)
        }

        if settings.isProviderEnabled(.codex) {
            let sessionRoots = pathResolver.resolveDefaultPaths(for: .codex)
                .filter { ["sessions", "archived_sessions"].contains($0.kind) && $0.exists && $0.readable }
                .map { URL(fileURLWithPath: $0.path, isDirectory: true) }
            directories.append(contentsOf: sessionRoots)
        }

        if settings.isProviderEnabled(.opencode) {
            let dbDirs = pathResolver.resolveDefaultPaths(for: .opencode)
                .filter { ["database", "database_next"].contains($0.kind) && $0.exists && $0.readable }
                .map { URL(fileURLWithPath: $0.path).deletingLastPathComponent() }
            directories.append(contentsOf: dbDirs)
        }

        return normalizedExistingDirectories(from: directories, fileManager: fileManager)
    }

    private var hasActiveStreamOnQueue: Bool {
        #if canImport(CoreServices)
        return stream != nil
        #else
        return false
        #endif
    }

    private static func normalizedExistingDirectories(
        from candidates: [URL],
        fileManager: FileManager = .default
    ) -> [URL] {
        var seen = Set<String>()
        var result: [URL] = []
        for url in candidates {
            let standardized = url.standardizedFileURL
            var isDir: ObjCBool = false
            guard fileManager.fileExists(atPath: standardized.path, isDirectory: &isDir),
                  isDir.boolValue,
                  seen.insert(standardized.path).inserted else {
                continue
            }
            result.append(standardized)
        }
        return result
    }

    #if canImport(CoreServices)
    private final class CallbackContext {
        weak var watcher: LocalSourceFileWatcher?
        init(watcher: LocalSourceFileWatcher) {
            self.watcher = watcher
        }
    }

    private static let eventStreamCallback: FSEventStreamCallback = { _, clientCallBackInfo, numEvents, eventPaths, eventFlags, _ in
        guard let clientCallBackInfo else { return }
        let context = Unmanaged<CallbackContext>.fromOpaque(clientCallBackInfo).takeUnretainedValue()
        guard let watcher = context.watcher else { return }

        guard let cfPaths = unsafeBitCast(eventPaths, to: CFArray.self) as? [String] else {
            watcher.handleRelevantEventsOnQueue()
            return
        }

        let count = min(numEvents, cfPaths.count)
        let shouldNotify = (0..<count).contains { index in
            let path = cfPaths[index]
            let flags = eventFlags[index]
            return LocalSourceFileWatcher.isRelevantEvent(path: path, flags: flags)
        }
        if shouldNotify {
            watcher.handleRelevantEventsOnQueue()
        }
    }

    private static func isRelevantEvent(path: String, flags: FSEventStreamEventFlags) -> Bool {
        if (flags & FSEventStreamEventFlags(kFSEventStreamEventFlagItemIsDir)) != 0 {
            return true
        }
        let lower = path.lowercased()
        let allowedSuffixes = [".json", ".jsonl", ".log", ".db", ".db-wal", ".db-shm"]
        return allowedSuffixes.contains { lower.hasSuffix($0) }
    }
    #endif

    private func attachStreamOnQueue(for directories: [URL]) {
        #if canImport(CoreServices)
        let paths = directories.map(\.path) as CFArray
        let contextBox = CallbackContext(watcher: self)
        var streamContext = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passRetained(contextBox).toOpaque(),
            retain: nil,
            release: { pointer in
                guard let pointer else { return }
                Unmanaged<CallbackContext>.fromOpaque(pointer).release()
            },
            copyDescription: nil
        )

        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagUseCFTypes
                | kFSEventStreamCreateFlagFileEvents
                | kFSEventStreamCreateFlagNoDefer
        )
        let latency = min(debounceInterval, 0.25)

        guard let created = FSEventStreamCreate(
            kCFAllocatorDefault,
            Self.eventStreamCallback,
            &streamContext,
            paths,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            latency,
            flags
        ) else {
            Unmanaged<CallbackContext>.fromOpaque(streamContext.info!).release()
            return
        }

        FSEventStreamSetDispatchQueue(created, queue)
        if FSEventStreamStart(created) {
            stream = created
        } else {
            FSEventStreamInvalidate(created)
            FSEventStreamRelease(created)
        }
        #endif
    }

    private func teardownStreamOnQueue() {
        #if canImport(CoreServices)
        guard let activeStream = stream else { return }
        stream = nil
        FSEventStreamStop(activeStream)
        FSEventStreamInvalidate(activeStream)
        FSEventStreamRelease(activeStream)
        #endif
    }

    private func handleRelevantEventsOnQueue() {
        scheduleDebouncedNotificationOnQueue()
    }

    private func scheduleDebouncedNotificationOnQueue() {
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let now = Date()
            if now.timeIntervalSince(self.lastFiredAt) < self.minimumCooldown {
                return
            }
            self.lastFiredAt = now
            let handler = self.lock.withLock { self.onChangeHandler }
            handler?()
        }
        debounceWorkItem = work
        queue.asyncAfter(deadline: .now() + debounceInterval, execute: work)
    }
}
