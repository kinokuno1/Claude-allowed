import Foundation

/// Video mode (Settings): "Download video" on songs. The home server makes the MP4 (resolution and subtitles from
/// Settings; it has ffmpeg to join picture and sound), then the iPhone saves it in Files › Tunio › Videos.
@MainActor
final class VideoMode: ObservableObject {
    static let shared = VideoMode()
    static let heights = [360, 480, 720, 1080, 1440, 2160]
    static let subtitleChoices: [(String, String)] = [("", "Off"), ("auto", "Video's language"), ("en", "English"), ("fr", "French"),
                                                      ("de", "German"), ("es", "Spanish"), ("it", "Italian"), ("pt", "Portuguese")]

    @Published var on: Bool { didSet { UserDefaults.standard.set(on, forKey: "video.on") } }
    @Published var height: Int { didSet { UserDefaults.standard.set(height, forKey: "video.height") } }
    @Published var subs: String { didSet { UserDefaults.standard.set(subs, forKey: "video.subs") } }

    private init() {
        on = UserDefaults.standard.bool(forKey: "video.on")
        height = UserDefaults.standard.object(forKey: "video.height") as? Int ?? 720
        subs = UserDefaults.standard.string(forKey: "video.subs") ?? ""
    }

    func download(_ t: Track) {
        let home = HomeServer.shared
        guard !home.address.isEmpty else { Player.shared.message = "Video downloads go through your home server: set it up in Settings."; return }
        let base = home.address.hasSuffix("/") ? String(home.address.dropLast()) : home.address
        let auth = home.authHeader
        let body: [String: Any] = ["track": (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(t))) ?? [:], "height": height, "subs": subs]
        Player.shared.message = "Making the video of “\(t.title)” (\(height)p)…"
        Task {
            do {
                let start = try await Net.postJSON(URL(string: base + "/api/video")!, body, headers: auth, timeout: 30)
                guard let id = start["id"].string else { throw TunioError("Update your home server (install command) for videos") }
                while true { // the server downloads and joins it; this can take a minute
                    try await Task.sleep(nanoseconds: 2_500_000_000)
                    let st = try await Net.json(URL(string: base + "/api/video/\(id)")!, headers: auth)
                    if st["state"].string == "error" { throw TunioError(st["error"].string ?? "the server couldn't make it") }
                    if st["state"].string == "done" {
                        var req = URLRequest(url: URL(string: base + "/api/video/\(id)/file")!, timeoutInterval: 600)
                        for (k, v) in auth { req.setValue(v, forHTTPHeaderField: k) }
                        let (tmp, _) = try await Net.session.download(for: req)
                        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Videos")
                        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                        let name = (st["name"].string ?? "\(t.title).mp4").replacingOccurrences(of: "/", with: " ")
                        let dest = dir.appendingPathComponent(name)
                        try? FileManager.default.removeItem(at: dest)
                        try FileManager.default.moveItem(at: tmp, to: dest)
                        Player.shared.message = "Video saved: Files › Tunio › Videos"
                        return
                    }
                }
            } catch {
                Player.shared.message = "Couldn't make the video: \(error.localizedDescription)"
            }
        }
    }
}
