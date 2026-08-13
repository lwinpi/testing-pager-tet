import Foundation

enum TokenServiceError: Error {
    case invalidURL
    case invalidResponse
}

/// Talks to our own backend (see server/), which holds the Twilio account
/// credentials and hands back short-lived Access Tokens. The app never sees
/// the Twilio Account SID / Auth Token / API Secret directly.
final class TokenService {
    static let shared = TokenService()

    /// Point this at your deployed backend (or an ngrok URL during development).
    /// See server/README.md.
    var baseURL = URL(string: "http://localhost:3000")!

    private(set) var cachedAccessToken: String?

    /// Stable per-install identity used as the Twilio Access Token's grant identity.
    /// Incoming calls are routed to this identity by the backend's TwiML.
    var identity: String {
        if let existing = UserDefaults.standard.string(forKey: "voip.identity") {
            return existing
        }
        let generated = "user-\(UUID().uuidString.prefix(8))"
        UserDefaults.standard.set(generated, forKey: "voip.identity")
        return generated
    }

    private init() {}

    func fetchAccessToken(completion: @escaping (Result<String, Error>) -> Void) {
        var components = URLComponents(url: baseURL.appendingPathComponent("token"), resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "identity", value: identity)]

        guard let url = components?.url else {
            completion(.failure(TokenServiceError.invalidURL))
            return
        }

        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            if let error {
                completion(.failure(error))
                return
            }
            guard
                let data,
                let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                let token = json["token"] as? String
            else {
                completion(.failure(TokenServiceError.invalidResponse))
                return
            }
            self?.cachedAccessToken = token
            DispatchQueue.main.async {
                completion(.success(token))
            }
        }.resume()
    }
}
