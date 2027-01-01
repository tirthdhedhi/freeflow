import Foundation
import Testing

@Suite("ReleaseUpdateChecker")
struct ReleaseUpdateCheckerTests {
    private func makeRelease(
        tag: String,
        assetName: String? = nil,
        draft: Bool = false,
        prerelease: Bool = true,
        publishedAt: String = "2027-01-01T00:00:00Z",
        url: String? = nil
    ) -> ReleaseMetadata {
        let releaseURL = URL(string: url ?? "https://github.com/tirthdhedhi/submix/releases/tag/\(tag)")!
        let assets = assetName.map { [ReleaseMetadata.Asset(name: $0)] } ?? []
        return ReleaseMetadata(
            tag_name: tag,
            html_url: releaseURL,
            draft: draft,
            prerelease: prerelease,
            published_at: publishedAt,
            assets: assets
        )
    }

    @Test("Detects newer beta pre-release using build number when short version matches")
    func detectsNewerBetaByBuildNumber() {
        let releases = [
            makeRelease(tag: "v0.6.0-beta.2", assetName: "Submix-0.6.0-16.dmg"),
            makeRelease(tag: "v0.6.0-beta.3", assetName: "Submix-0.6.0-17.dmg"),
        ]
        let installed = InstalledVersion(version: "0.6.0", build: 16)
        let result = ReleaseUpdateChecker.evaluate(releases: releases, installed: installed)

        #expect(result.state == .available)
        #expect(result.message == "Version 0.6.0-beta.3 (build 17) is available.")
        #expect(result.releaseURL?.absoluteString == "https://github.com/tirthdhedhi/submix/releases/tag/v0.6.0-beta.3")
    }

    @Test("Reports up to date when installed build matches latest beta release")
    func reportsUpToDateForSameBuild() {
        let releases = [
            makeRelease(tag: "v0.6.0-beta.3", assetName: "Submix-0.6.0-17.dmg"),
            makeRelease(tag: "v0.6.0-beta.2", assetName: "Submix-0.6.0-16.dmg"),
        ]
        let installed = InstalledVersion(version: "0.6.0", build: 17)
        let result = ReleaseUpdateChecker.evaluate(releases: releases, installed: installed)

        #expect(result.state == .current)
        #expect(result.message == "You’re up to date (0.6.0, build 17).")
        #expect(result.releaseURL == nil)
    }

    @Test("Reports up to date when installed build is newer than published release")
    func doesNotSuggestDowngrade() {
        let releases = [
            makeRelease(tag: "v0.6.0-beta.2", assetName: "Submix-0.6.0-16.dmg"),
        ]
        let installed = InstalledVersion(version: "0.6.0", build: 17)
        let result = ReleaseUpdateChecker.evaluate(releases: releases, installed: installed)

        #expect(result.state == .current)
        #expect(result.releaseURL == nil)
    }

    @Test("Detects stable release with higher build over installed beta with same short version")
    func detectsStableReleaseWithHigherBuild() {
        let releases = [
            makeRelease(tag: "v0.6.0-beta.3", assetName: "Submix-0.6.0-17.dmg", prerelease: true),
            makeRelease(tag: "v0.6.0", assetName: "Submix-0.6.0-18.dmg", prerelease: false),
        ]
        let installed = InstalledVersion(version: "0.6.0", build: 17)
        let result = ReleaseUpdateChecker.evaluate(releases: releases, installed: installed)

        #expect(result.state == .available)
        #expect(result.message == "Version 0.6.0 (build 18) is available.")
    }

    @Test("Detects higher core version even without matching asset build number")
    func detectsHigherCoreVersion() {
        let releases = [
            makeRelease(tag: "v0.6.1-beta.1", prerelease: true),
            makeRelease(tag: "v0.6.0-beta.3", assetName: "Submix-0.6.0-17.dmg", prerelease: true),
        ]
        let installed = InstalledVersion(version: "0.6.0", build: 17)
        let result = ReleaseUpdateChecker.evaluate(releases: releases, installed: installed)

        #expect(result.state == .available)
        #expect(result.message == "Version 0.6.1-beta.1 is available.")
    }

    @Test("Ignores draft releases and untrusted URLs")
    func ignoresDraftsAndUntrustedURLs() {
        let releases = [
            makeRelease(tag: "v0.9.0", assetName: "Submix-0.9.0-99.dmg", draft: true, prerelease: false),
            makeRelease(
                tag: "v0.8.0",
                assetName: "Submix-0.8.0-88.dmg",
                prerelease: false,
                url: "https://example.com/tirthdhedhi/submix/releases/tag/v0.8.0"
            ),
            makeRelease(tag: "v0.6.0-beta.2", assetName: "Submix-0.6.0-16.dmg"),
        ]
        let installed = InstalledVersion(version: "0.6.0", build: 16)
        let result = ReleaseUpdateChecker.evaluate(releases: releases, installed: installed)

        #expect(result.state == .current)
        #expect(result.releaseURL == nil)
    }

    @Test("Returns unpublished when no valid non-draft releases exist")
    func returnsUnpublishedWhenEmpty() {
        let releases = [
            makeRelease(tag: "v0.6.0-beta.3", draft: true),
        ]
        let result = ReleaseUpdateChecker.evaluate(releases: releases, installed: InstalledVersion(version: "0.6.0", build: 17))

        #expect(result.state == .unpublished)
        #expect(result.releaseURL == nil)
    }

    @Test("Orders SemVer pre-release identifiers numerically")
    func ordersSemVerPrereleaseNumerically() throws {
        let beta2 = try #require(SemanticVersion(parsing: "v0.6.0-beta.2"))
        let beta10 = try #require(SemanticVersion(parsing: "v0.6.0-beta.10"))
        let stable = try #require(SemanticVersion(parsing: "v0.6.0"))

        #expect(beta2 < beta10)
        #expect(beta10 < stable)
    }
}
