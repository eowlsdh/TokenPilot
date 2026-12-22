import XCTest

/// `TokenPilot.xcodeproj` is generated from `project.yml` and also checked in. Nothing noticed when
/// the two parted: the Ledger shell was added without regenerating, SwiftPM built every file, CI
/// regenerated before building, and anyone who opened the checked-in project got compile errors.
final class XcodeProjectMembershipTests: XCTestCase {
    private func projectRoot() -> URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    private func swiftFilesOnDisk() throws -> [String] {
        let sources = projectRoot().appendingPathComponent("Sources")
        let walker = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        return walker.compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" }
            .map(\.lastPathComponent)
            .sorted()
    }

    /// Names in the project's compile phases, one entry per compiled file. A file that is only
    /// listed in a group is visible in the navigator and never built, so a plain text search for
    /// the name would accept it.
    private func swiftFilesTheProjectCompiles() throws -> [String] {
        let project = try String(
            contentsOf: projectRoot().appendingPathComponent("TokenPilot.xcodeproj/project.pbxproj"),
            encoding: .utf8
        )
        let start = try XCTUnwrap(project.range(of: "/* Begin PBXSourcesBuildPhase section */"))
        let end = try XCTUnwrap(project.range(of: "/* End PBXSourcesBuildPhase section */"))
        let marker = ".swift in Sources */"

        return project[start.upperBound..<end.lowerBound]
            .split(separator: "\n")
            .compactMap { line -> String? in
                guard let suffix = line.range(of: marker),
                      let prefix = line.range(of: "/* ") else { return nil }
                return line[prefix.upperBound..<suffix.lowerBound] + ".swift"
            }
            .sorted()
    }

    func testTheCheckedInProjectCompilesExactlyTheSwiftFilesOnDisk() throws {
        let onDisk = try swiftFilesOnDisk()
        let compiled = try swiftFilesTheProjectCompiles()
        XCTAssertGreaterThan(onDisk.count, 50, "the walk found almost no sources; check the path")

        let missing = Set(onDisk).subtracting(compiled).sorted()
        let stale = Set(compiled).subtracting(onDisk).sorted()
        XCTAssertTrue(missing.isEmpty, "not compiled by TokenPilot.xcodeproj; run `xcodegen generate`: \(missing)")
        XCTAssertTrue(stale.isEmpty, "still in TokenPilot.xcodeproj but gone from Sources; run `xcodegen generate`: \(stale)")
        // Two files may share a name in different folders, which the sets above cannot tell apart.
        XCTAssertEqual(compiled.count, onDisk.count, "a file is compiled twice or a same-named one is missing; run `xcodegen generate`")
    }
}
