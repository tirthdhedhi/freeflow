import Foundation

enum AudioEngineStatus: Equatable, Sendable {
    case notInitialized

    var title: String {
        switch self {
        case .notInitialized: "Audio engine not initialized"
        }
    }
}

