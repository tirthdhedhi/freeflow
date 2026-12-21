import Combine
import Foundation

@MainActor
final class ReleaseUpdateChecker: ObservableObject {
    enum State { case idle, checking, current, available, failed, unpublished }
    @Published private(set) var state = State.idle
    @Published private(set) var message: String?
    @Published private(set) var releaseURL: URL?
    @Published private(set) var isChecking = false

    private struct Release: Decodable {
        let tag_name: String
        let html_url: URL
    }

    func check() {
        guard !isChecking else { return }
        isChecking = true
        state = .checking
        releaseURL = nil
        Task {
            defer { isChecking = false }
            do {
                var request = URLRequest(url: URL(string: "https://api.github.com/repos/tirthdhedhi/freeflow/releases/latest")!)
                request.timeoutInterval = 15
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                request.setValue("FreeFlow", forHTTPHeaderField: "User-Agent")
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
                if response.statusCode == 404 { state = .unpublished; message = "No published release is available yet."; return }
                guard response.statusCode == 200 else { throw URLError(.badServerResponse) }
                let release = try JSONDecoder().decode(Release.self, from: data)
                guard release.html_url.scheme == "https", release.html_url.host == "github.com",
                      release.html_url.path.hasPrefix("/tirthdhedhi/freeflow/releases/") else { throw URLError(.badServerResponse) }
                let version = release.tag_name.hasPrefix("v") ? String(release.tag_name.dropFirst()) : release.tag_name
                if version.compare(ApplicationInfo.from().version, options: .numeric) == .orderedDescending {
                    state = .available
                    message = "Version \(version) is available."
                    releaseURL = release.html_url
                } else { state = .current; message = "No newer published release is available." }
            } catch { state = .failed; message = "Could not check for updates. Please try again later." }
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
            message = "System audio access was denied. Enable FreeFlow in Privacy & Security."
        } else if states.values.contains(where: { if case let .running(statistics) = $0 { return statistics.callbackCount > 0 }; return false }) {
            state = .verified
            message = "System audio access verified: receiving audio."
        } else {
            state = .unverified
            message = "System audio access is not currently verified; start playback to check."
        }
    }
}
