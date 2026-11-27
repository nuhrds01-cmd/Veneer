import Foundation

enum IconSearchError: LocalizedError {
    case missingAPIKey
    case invalidResponse
    case http(Int, String)
    case decoding(Error)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Add your macosicons.com API key in Settings to search for icons."
        case .invalidResponse:
            return "Unexpected response from macosicons.com."
        case .http(let code, let body):
            return "macOSicons API error (\(code)): \(body)"
        case .decoding(let error):
            return "Could not parse icon results: \(error.localizedDescription)"
        }
    }
}

actor IconSearchService {
    static let shared = IconSearchService()

    private let session: URLSession
    private let endpoint = URL(string: "https://api.macosicons.com/api/v1/search")!

    init(session: URLSession = .shared) {
        self.session = session
    }

    func search(query: String, limit: Int = 24, offset: Int = 0, apiKey: String) async throws -> [RemoteIcon] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw IconSearchError.missingAPIKey
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.timeoutInterval = 30

        let body: [String: Any] = [
            "query": trimmed,
            "limit": limit,
            "offset": offset,
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw IconSearchError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw IconSearchError.http(http.statusCode, text.prefix(200).description)
        }

        do {
            let decoded = try JSONDecoder().decode(IconSearchResponse.self, from: data)
            return decoded.hits.map { $0.asRemoteIcon() }
        } catch {
            throw IconSearchError.decoding(error)
        }
    }
}
