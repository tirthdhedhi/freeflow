import Foundation
import Testing

struct ApplicationInfoTests {
    @Test func readsDisplayNameAndVersionFromBundleMetadata() throws {
        let bundleURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: bundleURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: bundleURL) }

        let plist: [String: Any] = [
            "CFBundleIdentifier": "dev.tirthdhedhi.freeflow.tests.fixture",
            "CFBundleDisplayName": "FixtureFlow",
            "CFBundleShortVersionString": "9.8.7"
        ]
        let plistData = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try plistData.write(to: bundleURL.appendingPathComponent("Info.plist"))

        let bundle = try #require(Bundle(path: bundleURL.path))
        #expect(ApplicationInfo.from(bundle: bundle) == ApplicationInfo(name: "FixtureFlow", version: "9.8.7"))
    }

    @Test func engineStatusHasHonestInitialDescription() {
        #expect(AudioEngineStatus.notInitialized.title == "Audio engine not initialized")
    }
}

