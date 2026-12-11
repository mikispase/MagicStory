//
//  StoryModel.swift
//  beautiful story
//

import Foundation
import FoundationModels

/// Reading complexity and storytelling style derived from the child's age
enum StoryDifficulty: String, CaseIterable, Hashable {
    case gentle       // Ages 3–4
    case easy         // Ages 5–7
    case intermediate // Ages 8–9
    case advanced     // Ages 10–12

    init(age: Int) {
        switch age {
        case ...4:
            self = .gentle
        case 5...7:
            self = .easy
        case 8...9:
            self = .intermediate
        default:
            self = .advanced
        }
    }

    var label: String {
        switch self {
        case .gentle:
            return "Very Easy"
        case .easy:
            return "Easy"
        case .intermediate:
            return "Medium"
        case .advanced:
            return "Challenging"
        }
    }

    var description: String {
        switch self {
        case .gentle:
            return "Short, gentle tales with simple words"
        case .easy:
            return "Playful adventures with easy sentences"
        case .intermediate:
            return "Richer plots, dialogue, and curiosity"
        case .advanced:
            return "Detailed stories with vivid vocabulary"
        }
    }

    var titleGuidelines: String {
        switch self {
        case .gentle:
            return "Use very simple, familiar words (animals, colors, bedtime, toys). Keep titles short (3–5 words) and comforting."
        case .easy:
            return "Use cheerful, playful, easy-to-read words about magic, animals, and friendship. Keep titles catchy (4–7 words)."
        case .intermediate:
            return "Use imaginative, adventurous titles with intriguing mysteries, quests, or clever heroes suitable for growing readers."
        case .advanced:
            return "Use evocative, intriguing titles with richer vocabulary, deeper themes, and exciting mysteries or journeys."
        }
    }

    var storyGuidelines: String {
        switch self {
        case .gentle:
            return """
            Use very simple toddler-friendly words and short 5–8 word sentences.
            Include gentle repetition and comforting sensory details.
            Keep the story to 2 very short, soothing paragraphs.
            """
        case .easy:
            return """
            Use easy early-reader English, short engaging sentences, colorful sensory words, and cheerful energy.
            Keep the story to 3 short, fun paragraphs.
            """
        case .intermediate:
            return """
            Use intermediate vocabulary, lively dialogue, and a clear challenge and resolution.
            Keep the story concise: 3 descriptive paragraphs (about 130 to 180 words total).
            """
        case .advanced:
            return """
            Use expressive vocabulary, clever problem-solving, and vivid imagery suitable for ages 10 to 12.
            Keep the story focused and concise: 3 engaging paragraphs (about 160 to 220 words total) with a thoughtful moral.
            """
        }
    }
}

@Generable
struct StoryTitlesResponse {
    @Guide(description: "List of 10 fun, magical, kid-friendly story titles tailored to the child's age and reading difficulty.")
    var titles: [String]
}

@Generable
struct StoryDetailResponse {
    @Guide(description: "A fun, engaging story title.")
    var title: String

    @Guide(description: "A heartwarming story written at the exact vocabulary, length, and complexity suitable for the specified child's age.")
    var content: String

    @Guide(description: "A thoughtful, age-appropriate moral or takeaway lesson from the story.")
    var moral: String

    @Guide(description: "A cute SF Symbol name representing the story theme, like star.fill, heart.fill, or sparkles.")
    var iconName: String
}

struct StoryItem: Identifiable, Hashable {
    let id: UUID
    let title: String
    let targetAge: Int
    var content: String?
    var moral: String?
    var iconName: String?

    init(
        id: UUID = UUID(),
        title: String,
        targetAge: Int = 6,
        content: String? = nil,
        moral: String? = nil,
        iconName: String? = nil
    ) {
        self.id = id
        self.title = title
        self.targetAge = targetAge
        self.content = content
        self.moral = moral
        self.iconName = iconName
    }
}

/// Supported translation languages for stories and audio narration
enum StoryLanguage: String, CaseIterable, Identifiable, Hashable {
    case english = "en"
    case macedonian = "mk"
    case spanish = "es"
    case french = "fr"
    case german = "de"
    case italian = "it"
    case portuguese = "pt"
    case serbian = "sr"
    case croatian = "hr"
    case turkish = "tr"
    case japanese = "ja"
    case chinese = "zh-CN"

    var id: String { rawValue }

    var languageCode: String { rawValue }

    var displayName: String {
        switch self {
        case .english: return "English"
        case .macedonian: return "Македонски"
        case .spanish: return "Español"
        case .french: return "Français"
        case .german: return "Deutsch"
        case .italian: return "Italiano"
        case .portuguese: return "Português"
        case .serbian: return "Српски"
        case .croatian: return "Hrvatski"
        case .turkish: return "Türkçe"
        case .japanese: return "日本語"
        case .chinese: return "中文"
        }
    }

    var speechLanguageCode: String {
        switch self {
        case .english: return "en-US"
        case .macedonian: return "mk-MK"
        case .spanish: return "es-ES"
        case .french: return "fr-FR"
        case .german: return "de-DE"
        case .italian: return "it-IT"
        case .portuguese: return "pt-PT"
        case .serbian: return "sr-RS"
        case .croatian: return "hr-HR"
        case .turkish: return "tr-TR"
        case .japanese: return "ja-JP"
        case .chinese: return "zh-CN"
        }
    }
}

struct TranslatedStory: Hashable {
    let title: String
    let content: String
    let moral: String?
}
