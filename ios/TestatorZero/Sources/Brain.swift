import Foundation
import UIKit

// The avatar's brain is a routed choice: the household's own GPU (the
// Jetson reliquary running ollama — free, private, works with Venice
// offline) or Venice (spends the endowment's Diem). Every feature asks
// Brain.resolve() instead of touching a provider directly, so the whole
// app switches with one toggle in Settings. Venice paths are kept intact
// for the day the endowment comes back online.

enum BrainError: LocalizedError {
    case unavailable, emptyLocalReply, badLocalResponse(Int, String)
    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "No brain available. Turn on the local brain in Settings, add a Venice key, or subscribe."
        case .emptyLocalReply:
            return "The local brain returned silence (reasoning trace ate the budget)."
        case let .badLocalResponse(code, body):
            return "Local brain \(code): \(body.prefix(140))"
        }
    }
}

enum Brain {
    case local(url: String)
    case venice(key: String)

    // Model facts from the Jetson bench (see jetson notes): the q3 8B is
    // the only granite that holds 16K context; qwen3.5:4b is the only
    // local model with vision and MUST run with reasoning_effort "none"
    // on /v1/ or it returns empty content.
    static let localChatModel = "granite4.1:8b-q3_K_M"
    static let localVisionModel = "qwen3.5:4b"

    @MainActor
    static func resolve(settings: AppSettings, subscribed: Bool) -> Brain? {
        let localURL = settings.localBrainURL.trimmingCharacters(in: .whitespaces)
        if settings.useLocalBrain, !localURL.isEmpty {
            return .local(url: localURL)
        }
        if let key = VeniceClient.activeKey(customKey: settings.customKey,
                                            subscribed: subscribed) {
            return .venice(key: key)
        }
        return nil
    }

    var isLocal: Bool { if case .local = self { return true }; return false }

    func chat(messages: [[String: Any]], maxTokens: Int = 400,
              json: Bool = false) async throws -> String {
        switch self {
        case let .venice(key):
            return try await VeniceClient.chat(messages: messages, key: key,
                                               maxTokens: maxTokens)
        case let .local(url):
            var body: [String: Any] = [
                "model": Brain.localChatModel,
                "messages": messages,
                "max_tokens": maxTokens,
                "reasoning_effort": "none",
            ]
            if json {
                body["response_format"] = ["type": "json_object"]
                body["temperature"] = 0.3
            }
            return try await Brain.ollama(url: url, body: body)
        }
    }

    func describe(image: UIImage, systemPrompt: String) async throws -> String {
        switch self {
        case let .venice(key):
            return try await VeniceClient.describe(image: image,
                                                   systemPrompt: systemPrompt, key: key)
        case let .local(url):
            let jpeg = image.jpegData(compressionQuality: 0.7) ?? Data()
            let dataURL = "data:image/jpeg;base64," + jpeg.base64EncodedString()
            let ask = "You just looked through your subject's camera. Describe in first person, in your own voice, what you see and what it suggests about the life you are learning. 2-4 sentences, warm and specific. This is a private diary entry. Then the [mood: X] line."
            return try await Brain.ollama(url: url, body: [
                "model": Brain.localVisionModel,
                "messages": [
                    ["role": "system", "content": systemPrompt],
                    ["role": "user", "content": [
                        ["type": "text", "text": ask],
                        ["type": "image_url", "image_url": ["url": dataURL]],
                    ]],
                ],
                "max_tokens": 400,
                "reasoning_effort": "none",
            ])
        }
    }

    private static func ollama(url: String, body: [String: Any]) async throws -> String {
        let base = url.hasSuffix("/") ? String(url.dropLast()) : url
        guard let endpoint = URL(string: base + "/v1/chat/completions") else {
            throw BrainError.unavailable
        }
        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 240   // an 8B on a Jetson takes its time
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            throw BrainError.badLocalResponse(code, String(data: data, encoding: .utf8) ?? "")
        }
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let choices = obj?["choices"] as? [[String: Any]]
        let msg = choices?.first?["message"] as? [String: Any]
        let text = ((msg?["content"] as? String) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw BrainError.emptyLocalReply }
        return text
    }
}
