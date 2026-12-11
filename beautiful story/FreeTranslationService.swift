//
//  FreeTranslationService.swift
//  beautiful story
//

import Foundation

enum FreeTranslationError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(statusCode: Int)
    case apiError(message: String)
    case emptyTranslation

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Could not create the translation request URL."
        case .invalidResponse:
            return "Unexpected response format from the translation service."
        case .httpError(let statusCode):
            return "Translation service returned HTTP error \(statusCode)."
        case .apiError(let message):
            return message
        case .emptyTranslation:
            return "No translated text was returned."
        }
    }
}

/// Free, no-API-key translation service powered by the MyMemory public translation API.
struct FreeTranslationService {
    private static let maxQueryCharacters = 420
    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        return URLSession(configuration: config)
    }()

    private struct MyMemoryResponse: Decodable {
        struct ResponseData: Decodable {
            let translatedText: String?
        }

        let responseData: ResponseData?
        let responseStatus: Int?
        let responseDetails: String?

        private enum CodingKeys: String, CodingKey {
            case responseData
            case responseStatus
            case responseDetails
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            responseData = try container.decodeIfPresent(ResponseData.self, forKey: .responseData)
            responseDetails = try container.decodeIfPresent(String.self, forKey: .responseDetails)

            if let intStatus = try? container.decodeIfPresent(Int.self, forKey: .responseStatus) {
                responseStatus = intStatus
            } else if let stringStatus = try? container.decodeIfPresent(String.self, forKey: .responseStatus) {
                responseStatus = Int(stringStatus)
            } else {
                responseStatus = nil
            }
        }
    }

    /// Translates a full story (title, multi-paragraph content, and optional moral) into the target language.
    func translateStory(
        title: String,
        content: String,
        moral: String?,
        to targetLanguage: StoryLanguage
    ) async throws -> TranslatedStory {
        guard targetLanguage != .english else {
            return TranslatedStory(title: title, content: content, moral: moral)
        }

        let paragraphs = content
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        async let translatedTitle = translateText(title, to: targetLanguage)
        async let translatedParagraphs = translateParagraphs(paragraphs, to: targetLanguage)
        async let translatedMoral: String? = {
            guard let moral, !moral.isEmpty else { return nil }
            return try await translateText(moral, to: targetLanguage)
        }()

        let finalTitle = try await translatedTitle
        let finalContent = try await translatedParagraphs.joined(separator: "\n\n")
        let finalMoral = try await translatedMoral

        return TranslatedStory(
            title: finalTitle,
            content: finalContent,
            moral: finalMoral
        )
    }

    private func translateParagraphs(_ paragraphs: [String], to targetLanguage: StoryLanguage) async throws -> [String] {
        try await withThrowingTaskGroup(of: (Int, String).self) { group in
            for (index, paragraph) in paragraphs.enumerated() {
                group.addTask {
                    let translated = try await translateText(paragraph, to: targetLanguage)
                    return (index, translated)
                }
            }

            var results = Array(repeating: "", count: paragraphs.count)
            for try await (index, translated) in group {
                results[index] = translated
            }
            return results
        }
    }

    /// Translates arbitrary-length text by automatically splitting into <= 420-character chunks.
    func translateText(_ text: String, to targetLanguage: StoryLanguage) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, targetLanguage != .english else {
            return text
        }

        let chunks = splitIntoChunks(trimmed, maxLength: Self.maxQueryCharacters)
        if chunks.count == 1 {
            return try await translateChunk(chunks[0], to: targetLanguage)
        }

        let translatedChunks = try await withThrowingTaskGroup(of: (Int, String).self) { group in
            for (index, chunk) in chunks.enumerated() {
                group.addTask {
                    let translated = try await translateChunk(chunk, to: targetLanguage)
                    return (index, translated)
                }
            }

            var results = Array(repeating: "", count: chunks.count)
            for try await (index, translated) in group {
                results[index] = translated
            }
            return results
        }

        return translatedChunks.joined(separator: " ")
    }

    private func translateChunk(_ chunk: String, to targetLanguage: StoryLanguage) async throws -> String {
        var components = URLComponents(string: "https://api.mymemory.translated.net/get")
        components?.queryItems = [
            URLQueryItem(name: "q", value: chunk),
            URLQueryItem(name: "langpair", value: "en|\(targetLanguage.languageCode)")
        ]

        guard let url = components?.url else {
            throw FreeTranslationError.invalidURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 8

        let (data, response) = try await Self.session.data(for: request)
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            throw FreeTranslationError.httpError(statusCode: httpResponse.statusCode)
        }

        let decoded: MyMemoryResponse
        do {
            decoded = try JSONDecoder().decode(MyMemoryResponse.self, from: data)
        } catch {
            throw FreeTranslationError.invalidResponse
        }

        if let status = decoded.responseStatus, status != 200 {
            throw FreeTranslationError.apiError(message: decoded.responseDetails ?? "Translation error (\(status)).")
        }

        guard let translated = decoded.responseData?.translatedText?.trimmingCharacters(in: .whitespacesAndNewlines),
              !translated.isEmpty else {
            throw FreeTranslationError.emptyTranslation
        }

        return decodeHTMLEntities(translated)
    }

    private func decodeHTMLEntities(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
    }

    private func splitIntoChunks(_ text: String, maxLength: Int) -> [String] {
        guard text.count > maxLength else { return [text] }

        // Prefer grouping complete sentences so translations preserve full context
        var sentences: [String] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: .bySentences) { substring, _, _, _ in
            if let trimmed = substring?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty {
                sentences.append(trimmed)
            }
        }

        if sentences.isEmpty {
            sentences = [text]
        }

        var chunks: [String] = []
        var current = ""

        for sentence in sentences {
            if sentence.count > maxLength {
                if !current.isEmpty {
                    chunks.append(current)
                    current = ""
                }
                chunks.append(contentsOf: splitByWords(sentence, maxLength: maxLength))
            } else if current.isEmpty {
                current = sentence
            } else if current.count + 1 + sentence.count <= maxLength {
                current += " " + sentence
            } else {
                chunks.append(current)
                current = sentence
            }
        }

        if !current.isEmpty {
            chunks.append(current)
        }

        return chunks
    }

    private func splitByWords(_ text: String, maxLength: Int) -> [String] {
        let words = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        var chunks: [String] = []
        var current = ""

        for word in words {
            if current.isEmpty {
                current = word
            } else if current.count + 1 + word.count <= maxLength {
                current += " " + word
            } else {
                chunks.append(current)
                current = word
            }
        }

        if !current.isEmpty {
            chunks.append(current)
        }

        return chunks
    }
}
