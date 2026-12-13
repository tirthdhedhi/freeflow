import Foundation

struct ApplicationInfo: Equatable, Sendable {
    let name: String
    let version: String

    static func from(bundle: Bundle = .main) -> ApplicationInfo {
        let info = bundle.infoDictionary ?? [:]
        let name = (info["CFBundleDisplayName"] as? String)
            ?? (info["CFBundleName"] as? String)
            ?? "FreeFlow"
        let version = info["CFBundleShortVersionString"] as? String ?? "Unknown"
        return ApplicationInfo(name: name, version: version)
    }
}

