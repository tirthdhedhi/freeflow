import Combine
import Foundation

struct ReleaseMetadata: Decodable, Equatable, Sendable {
    struct Asset: Decodable, Equatable, Sendable {
        let name: String
    }

    let tag_name: String
    let html_url: URL
    let draft: Bool
    let prerelease: Bool
    let published_at: String?
    let assets: [Asset]

    init(
        tag_name: String,
        html_url: URL,
        draft: Bool = false,
        prerelease: Bool = false,
        published_at: String? = nil,
        assets: [Asset] = []
    ) {
        self.tag_name = tag_name
        self.html_url = html_url
        self.draft = draft
        self.prerelease = prerelease
        self.published_at = published_at
        self.assets = assets
    }

    private enum CodingKeys: String, CodingKey {
        case tag_name, html_url, draft, prerelease, published_at, assets
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tag_name = try container.decode(String.self, forKey: .tag_name)
        html_url = try container.decode(URL.self, forKey: .html_url)
        draft = try container.decodeIfPresent(Bool.self, forKey: .draft) ?? false
        prerelease = try container.decodeIfPresent(Bool.self, forKey: .prerelease) ?? false
        published_at = try container.decodeIfPresent(String.self, forKey: .published_at)
        assets = try container.decodeIfPresent([Asset].self, forKey: .assets) ?? []
    }

    var displayVersion: String {
        if tag_name.hasPrefix("v") || tag_name.hasPrefix("V") {
            return String(tag_name.dropFirst())
        }
        return tag_name
    }

    var parsedVersion: SemanticVersion? {
        SemanticVersion(parsing: displayVersion)
    }

    /// Extracts the numeric build number from a packaged release asset such as `Submix-0.6.0-17.dmg`.
    var buildNumber: Int? {
        for asset in assets {
            if let build = Self.extractBuildNumber(fromAssetName: asset.name) {
                return build
            }
        }
        return nil
    }

    var isTrustedReleaseURL: Bool {
        html_url.scheme == "https"
            && html_url.host == "github.com"
            && html_url.path.hasPrefix("/tirthdhedhi/submix/releases/")
    }

    private static func extractBuildNumber(fromAssetName name: String) -> Int? {
        let lower = name.lowercased()
        guard lower.hasPrefix("submix-") else { return nil }
        let stem: Substring
        if lower.hasSuffix(".dmg") {
            stem = name.dropLast(4)
        } else if lower.hasSuffix(".zip") {
            stem = name.dropLast(4)
        } else {
            return nil
        }
        guard let lastHyphen = stem.lastIndex(of: "-") else { return nil }
        let suffix = stem[stem.index(after: lastHyphen)...]
        guard !suffix.isEmpty, suffix.allSatisfy(\.isASCII), suffix.allSatisfy(\.isNumber) else {
            return nil
        }
        return Int(suffix)
    }
}

struct SemanticVersion: Comparable, Equatable, Sendable {
    let core: [Int]
    let prerelease: [String]

    init?(parsing raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let stripped = (trimmed.hasPrefix("v") || trimmed.hasPrefix("V"))
            ? String(trimmed.dropFirst())
            : trimmed
        guard !stripped.isEmpty else { return nil }

        // Drop optional SemVer build metadata (`+...`) for precedence comparison.
        let withoutBuild = stripped.split(separator: "+", maxSplits: 1, omittingEmptySubsequences: false)[0]
        let segments = withoutBuild.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let coreParts = segments[0].split(separator: ".", omittingEmptySubsequences: false)
        guard !coreParts.isEmpty else { return nil }

        var parsedCore: [Int] = []
        for part in coreParts {
            guard !part.isEmpty, part.allSatisfy(\.isASCII), part.allSatisfy(\.isNumber),
                  let number = Int(part) else { return nil }
            parsedCore.append(number)
        }
        core = parsedCore

        if segments.count == 2 {
            let ids = segments[1].split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            guard !ids.isEmpty, ids.allSatisfy({ !$0.isEmpty }) else { return nil }
            prerelease = ids
        } else {
            prerelease = []
        }
    }

    var isPrerelease: Bool { !prerelease.isEmpty }

    func compareCore(to other: SemanticVersion) -> ComparisonResult {
        let maxCount = max(core.count, other.core.count)
        for index in 0..<maxCount {
            let lhs = index < core.count ? core[index] : 0
            let rhs = index < other.core.count ? other.core[index] : 0
            if lhs != rhs {
                return lhs < rhs ? .orderedAscending : .orderedDescending
            }
        }
        return .orderedSame
    }

    static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        let coreOrder = lhs.compareCore(to: rhs)
        if coreOrder != .orderedSame {
            return coreOrder == .orderedAscending
        }
        // Per SemVer 2.0.0: a normal release has higher precedence than a pre-release.
        switch (lhs.prerelease.isEmpty, rhs.prerelease.isEmpty) {
        case (true, true):
            return false
        case (true, false):
            return false
        case (false, true):
            return true
        case (false, false):
            let shared = min(lhs.prerelease.count, rhs.prerelease.count)
            for index in 0..<shared {
                let l = lhs.prerelease[index]
                let r = rhs.prerelease[index]
                if l == r { continue }
                let lNum = Int(l).flatMap { l.allSatisfy(\.isASCII) ? $0 : nil }
                let rNum = Int(r).flatMap { r.allSatisfy(\.isASCII) ? $0 : nil }
                switch (lNum, rNum) {
                case let (a?, b?):
                    return a < b
                case (.some, .none):
                    return true
                case (.none, .some):
                    return false
                case (.none, .none):
                    return l < r
                }
            }
            return lhs.prerelease.count < rhs.prerelease.count
        }
    }
}

struct InstalledVersion: Equatable, Sendable {
    let version: String
    let build: Int?

    init(version: String, build: Int?) {
        self.version = version
        self.build = build
    }

    static func from(bundle: Bundle = .main) -> InstalledVersion {
        let info = bundle.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "0.0.0"
        let buildString = info["CFBundleVersion"] as? String
        return InstalledVersion(version: version, build: buildString.flatMap(Int.init))
    }

    var currentDescription: String {
        if let build {
            return "You’re up to date (\(version), build \(build))."
        }
        return "You’re up to date (\(version))."
    }
}

@MainActor
final class ReleaseUpdateChecker: ObservableObject {
    static let releasesEndpoint = URL(string: "https://api.github.com/repos/tirthdhedhi/submix/releases?per_page=20")!

    enum State: Equatable { case idle, checking, current, available, failed, unpublished }
    struct Evaluation: Equatable, Sendable {
        let state: State
        let message: String
        let releaseURL: URL?
    }

    @Published private(set) var state = State.idle
    @Published private(set) var message: String?
    @Published private(set) var releaseURL: URL?
    @Published private(set) var isChecking = false

    /// Evaluates published GitHub releases (including pre-releases) against the installed app version and build.
    nonisolated static func evaluate(
        releases: [ReleaseMetadata],
        installed: InstalledVersion
    ) -> Evaluation {
        let candidates = releases.filter { !$0.draft && $0.isTrustedReleaseURL && $0.parsedVersion != nil }
        guard let latest = candidates.max(by: isReleaseOlder) else {
            return Evaluation(state: .unpublished, message: "No published release is available yet.", releaseURL: nil)
        }
        if isNewer(release: latest, than: installed) {
            let label: String
            if let build = latest.buildNumber {
                label = "Version \(latest.displayVersion) (build \(build)) is available."
            } else {
                label = "Version \(latest.displayVersion) is available."
            }
            return Evaluation(state: .available, message: label, releaseURL: latest.html_url)
        }
        return Evaluation(state: .current, message: installed.currentDescription, releaseURL: nil)
    }

    nonisolated static func isNewer(release: ReleaseMetadata, than installed: InstalledVersion) -> Bool {
        guard let releaseVersion = release.parsedVersion else { return false }
        guard let installedVersion = SemanticVersion(parsing: installed.version) else {
            return release.displayVersion.compare(installed.version, options: .numeric) == .orderedDescending
        }

        let coreOrder = releaseVersion.compareCore(to: installedVersion)
        if coreOrder != .orderedSame {
            return coreOrder == .orderedDescending
        }

        // Core versions match (e.g. `0.6.0-beta.3` vs installed `CFBundleShortVersionString` `0.6.0`).
        // Prefer comparing numeric build numbers when both are known so beta-to-beta and beta-to-stable
        // updates work cleanly without falsely flagging the currently installed build.
        if let releaseBuild = release.buildNumber, let installedBuild = installed.build,
           !installedVersion.isPrerelease {
            return releaseBuild > installedBuild
        }

        if releaseVersion != installedVersion {
            return releaseVersion > installedVersion
        }
        if let releaseBuild = release.buildNumber, let installedBuild = installed.build {
            return releaseBuild > installedBuild
        }
        return false
    }

    private nonisolated static func isReleaseOlder(_ lhs: ReleaseMetadata, _ rhs: ReleaseMetadata) -> Bool {
        if let lVersion = lhs.parsedVersion, let rVersion = rhs.parsedVersion, lVersion != rVersion {
            return lVersion < rVersion
        }
        if let lBuild = lhs.buildNumber, let rBuild = rhs.buildNumber, lBuild != rBuild {
            return lBuild < rBuild
        }
        return (lhs.published_at ?? "") < (rhs.published_at ?? "")
    }

    func check() {
        guard !isChecking else { return }
        isChecking = true
        state = .checking
        releaseURL = nil
        let installed = InstalledVersion.from()
        Task {
            defer { isChecking = false }
            do {
                var request = URLRequest(url: Self.releasesEndpoint)
                request.timeoutInterval = 15
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                request.setValue("Submix", forHTTPHeaderField: "User-Agent")
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
                if response.statusCode == 404 {
                    state = .unpublished
                    message = "No published release is available yet."
                    return
                }
                guard response.statusCode == 200 else { throw URLError(.badServerResponse) }
                let releases = try JSONDecoder().decode([ReleaseMetadata].self, from: data)
                let result = Self.evaluate(releases: releases, installed: installed)
                state = result.state
                message = result.message
                releaseURL = result.releaseURL
            } catch {
                state = .failed
                message = "Could not check for updates. Please try again later."
            }
        }
    }
}

@MainActor
final class CaptureStatus: ObservableObject {
    static let shared = CaptureStatus()
    enum AccessState { case unverified, denied, verified }
    @Published private(set) var state = AccessState.unverified
    @Published private(set) var message = "System audio access has not been verified this session."

    func update(_ states: [Int32: AudioCaptureState]) {
        if states.values.contains(where: { if case .failed(.permissionDenied) = $0 { return true }; return false }) {
            state = .denied
            message = "System audio access was denied. Enable Submix in Privacy & Security."
        } else if states.values.contains(where: { if case let .running(statistics) = $0 { return statistics.callbackCount > 0 }; return false }) {
            state = .verified
            message = "System audio access verified: receiving audio."
        } else {
            state = .unverified
            message = "System audio access is not currently verified; start playback to check."
        }
    }
}
