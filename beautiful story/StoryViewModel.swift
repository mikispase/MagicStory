//
//  StoryViewModel.swift
//  beautiful story
//

import SwiftUI
import FoundationModels

@Observable
@MainActor
final class StoryViewModel {
    static let ageRange = 3...12

    var selectedAge: Int = 6
    var selectedLanguage: StoryLanguage = .english
    var storyItems: [StoryItem] = []
    var isGeneratingTitles: Bool = false
    var isGeneratingStory: Bool = false
    var isTranslating: Bool = false
    var errorMessage: String?
    var translationErrorMessage: String?
    var selectedStory: StoryItem?
    private(set) var lastGeneratedAge: Int?

    var currentDifficulty: StoryDifficulty {
        StoryDifficulty(age: selectedAge)
    }

    private var fallbackStoryIndex: [UUID: Int] = [:]
    private var translationCache: [UUID: [StoryLanguage: TranslatedStory]] = [:]
    private var titleTranslationCache: [UUID: [StoryLanguage: String]] = [:]
    private let translateService = FreeTranslationService()
    private var activeTitlesToken: UUID?
    private var activeStoryToken: UUID?
    private var activeTranslationToken: UUID?
    private var activeTranslationKey: String?

    private enum GenerationTimeoutError: Error {
        case timedOut
    }

    private nonisolated final class CancellationRelay: @unchecked Sendable {
        private let lock = NSLock()
        private var tasks: [Task<Void, Never>] = []
        private var isCancelled = false

        func register(_ task: Task<Void, Never>) {
            lock.lock()
            let alreadyCancelled = isCancelled
            if !alreadyCancelled {
                tasks.append(task)
            }
            lock.unlock()

            if alreadyCancelled {
                task.cancel()
            }
        }

        func cancelAll() {
            lock.lock()
            isCancelled = true
            let toCancel = tasks
            tasks.removeAll()
            lock.unlock()

            toCancel.forEach { $0.cancel() }
        }
    }

    private func withTimeout<T: Sendable>(
        seconds: Double,
        operation: @escaping @MainActor () async throws -> T
    ) async throws -> T {
        let relay = CancellationRelay()

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                var hasResumed = false
                var operationTask: Task<Void, Never>?
                var timeoutTask: Task<Void, Never>?

                @MainActor
                func resumeOnce(_ result: Result<T, Error>) {
                    guard !hasResumed else { return }
                    hasResumed = true
                    operationTask?.cancel()
                    timeoutTask?.cancel()
                    continuation.resume(with: result)
                }

                let op = Task { @MainActor in
                    do {
                        let value = try await operation()
                        resumeOnce(.success(value))
                    } catch {
                        resumeOnce(.failure(error))
                    }
                }
                operationTask = op
                relay.register(op)

                let timer = Task { @MainActor in
                    do {
                        try await Task.sleep(for: .seconds(seconds))
                        resumeOnce(.failure(GenerationTimeoutError.timedOut))
                    } catch {
                        resumeOnce(.failure(CancellationError()))
                    }
                }
                timeoutTask = timer
                relay.register(timer)
            }
        } onCancel: {
            relay.cancelAll()
        }
    }

    private func fallbackTitles(for difficulty: StoryDifficulty) -> [String] {
        switch difficulty {
        case .gentle:
            return [
                "The Sleepy Little Bear",
                "Yellow Duck Goes Splash",
                "Goodnight, Little Moon",
                "Bunny's Soft Red Ball",
                "The Happy Little Cloud",
                "Kitty's Warm Milk",
                "The Tiny Blue Star",
                "Frog Loves to Hop",
                "Baby Owl Says Who",
                "The Big Red Apple",
                "Puppy's Cozy Blanket",
                "The Smiling Sun"
            ]
        case .easy:
            return [
                "The Little Blue Dragon Who Loved Apples",
                "Sammy the Squirrel's Shiny Acorn",
                "The Cloud That Wanted to Dance",
                "Bella's Magic Paintbrush",
                "The Brave Little Teddy Bear",
                "Pip the Penguin's Warm Red Scarf",
                "The Bunny Who Wanted to Touch the Moon",
                "Oliver the Owl's Daydream Adventure",
                "The Flying Turtle and the Friendly Star",
                "The Secret Garden of Giggle Berries",
                "Barnaby Bear's Lost Honey Pot",
                "The Kitten Who Learned to Whistle"
            ]
        case .intermediate:
            return [
                "The Clockwork Compass of Whispering Woods",
                "Maya and the Map of Floating Islands",
                "The Secret Library Beneath the Oak Tree",
                "Captain Leo's Paper Boat Expedition",
                "The Mystery of the Vanishing Lanterns",
                "The Fox Who Collected Echoes",
                "A Puzzle for the Moonbeam Baker",
                "The Inventor's Mechanical Sparrow",
                "Journey Across the Glass Desert",
                "The Boy Who Befriended a Thundercloud",
                "The Hidden Key in the Attic Observatory",
                "Guardians of the Emerald Reef"
            ]
        case .advanced:
            return [
                "The Cartographer of Forgotten Constellations",
                "Echoes of the Sunken Clocktower",
                "The Alchemist's Last Silver Feather",
                "Chronicles of the Cloud-Weaver's Apprentice",
                "The Riddle of the Obsidian Lighthouse",
                "Beyond the Horizon of Singing Sands",
                "The Glassmaker and the Winter Aurora",
                "Whispers from the Labyrinth of Mirrors",
                "The Starlight Cipher of Elderhaven",
                "Voyage of the Wind-Powered Brigantine",
                "The Keeper of Unfinished Stories",
                "The Shadow Behind the Painted Sky"
            ]
        }
    }

    /// Auto-generates titles using Apple Intelligence FoundationModels, with an age-appropriate fallback
    func generateTitles(force: Bool = false) async {
        let age = selectedAge
        let difficulty = StoryDifficulty(age: age)

        if !force, lastGeneratedAge == age, !storyItems.isEmpty {
            return
        }

        let token = UUID()
        activeTitlesToken = token
        isGeneratingTitles = true
        errorMessage = nil

        defer {
            if activeTitlesToken == token {
                isGeneratingTitles = false
            }
        }

        let systemModel = SystemLanguageModel.default
        if systemModel.isAvailable {
            do {
                let titles = try await withTimeout(seconds: 10) {
                    let session = LanguageModelSession(
                        instructions: """
                        You are a cheerful and friendly storyteller for children.
                        Target child age: \(age) years old (Difficulty level: \(difficulty.label)).
                        \(difficulty.titleGuidelines)
                        Create 10 catchy, magical story titles tailored to a \(age)-year-old child.
                        """
                    )
                    let prompt = "Suggest 10 magical, engaging story titles suitable for a \(age)-year-old child (\(difficulty.label) reading level)."
                    let response = try await session.respond(to: prompt, generating: StoryTitlesResponse.self)
                    return response.content.titles
                }

                guard !Task.isCancelled, activeTitlesToken == token, age == self.selectedAge else { return }

                withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                    self.titleTranslationCache.removeAll()
                    self.storyItems = titles.map { StoryItem(title: $0, targetAge: age) }
                    self.lastGeneratedAge = age
                }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled, activeTitlesToken == token, age == self.selectedAge else { return }
                print("FoundationModels titles generation failed: \(error.localizedDescription)")
                loadFallbackTitles(for: age, difficulty: difficulty)
            }
        } else {
            loadFallbackTitles(for: age, difficulty: difficulty)
        }

        // Show title cards immediately instead of blocking the spinner on network translation
        if activeTitlesToken == token {
            isGeneratingTitles = false
        }

        if selectedLanguage != .english {
            await translateTitlesIfNeeded()
        }
    }

    private func loadFallbackTitles(for age: Int, difficulty: StoryDifficulty) {
        withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
            self.titleTranslationCache.removeAll()
            // Pick 10 shuffled titles appropriate for the selected age difficulty
            self.storyItems = Array(fallbackTitles(for: difficulty).shuffled().prefix(10))
                .map { StoryItem(title: $0, targetAge: age) }
            self.lastGeneratedAge = age
        }
    }

    /// Returns the localized title if already translated for the current language, otherwise the original English title
    func displayTitle(for item: StoryItem) -> String {
        guard selectedLanguage != .english else { return item.title }
        return titleTranslationCache[item.id]?[selectedLanguage] ?? item.title
    }

    /// Translates all current story titles into `selectedLanguage` in small batches using the free translation service
    func translateTitlesIfNeeded() async {
        let language = selectedLanguage
        guard language != .english else { return }

        let itemsToTranslate = storyItems.filter { titleTranslationCache[$0.id]?[language] == nil }
        guard !itemsToTranslate.isEmpty else { return }

        // Group into batches <= 380 characters separated by newlines to minimize API calls
        var batches: [[StoryItem]] = []
        var currentBatch: [StoryItem] = []
        var currentLength = 0

        for item in itemsToTranslate {
            let addedLength = item.title.count + (currentBatch.isEmpty ? 0 : 1)
            if !currentBatch.isEmpty && currentLength + addedLength > 380 {
                batches.append(currentBatch)
                currentBatch = [item]
                currentLength = item.title.count
            } else {
                currentBatch.append(item)
                currentLength += addedLength
            }
        }
        if !currentBatch.isEmpty {
            batches.append(currentBatch)
        }

        for batch in batches {
            guard !Task.isCancelled, language == self.selectedLanguage else { return }

            let joined = batch.map(\.title).joined(separator: "\n")
            if let translatedJoined = try? await translateService.translateText(joined, to: language) {
                let parts = translatedJoined
                    .components(separatedBy: .newlines)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }

                if parts.count == batch.count {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        for (item, translatedTitle) in zip(batch, parts) {
                            var cache = titleTranslationCache[item.id] ?? [:]
                            cache[language] = translatedTitle
                            titleTranslationCache[item.id] = cache
                        }
                    }
                    continue
                }
            }

            // Fallback to concurrent individual translation if newline count didn't match
            await withTaskGroup(of: (UUID, String?).self) { group in
                for item in batch {
                    group.addTask { [translateService] in
                        let translated = try? await translateService.translateText(item.title, to: language)
                        return (item.id, translated)
                    }
                }

                for await (id, translated) in group {
                    guard !Task.isCancelled, language == self.selectedLanguage else { return }
                    if let translated {
                        var cache = titleTranslationCache[id] ?? [:]
                        cache[language] = translated
                        titleTranslationCache[id] = cache
                    }
                }
            }
        }
    }

    /// Generates or re-generates the story for a given story item using its target age
    func generateStory(for item: StoryItem, force: Bool = false) async {
        // If already generated and not forced, keep existing
        if !force, let existing = storyItems.first(where: { $0.id == item.id }), existing.content != nil {
            selectedStory = existing
            return
        }

        let age = item.targetAge
        let difficulty = StoryDifficulty(age: age)
        let token = UUID()
        activeStoryToken = token

        withAnimation(.easeInOut(duration: 0.25)) {
            isGeneratingStory = true
            errorMessage = nil
            translationErrorMessage = nil
            // Clear current content so loading animation displays clearly
            if force {
                translationCache[item.id] = nil
                selectedStory = StoryItem(id: item.id, title: item.title, targetAge: age, content: nil, moral: nil, iconName: nil)
            } else {
                selectedStory = item
            }
        }

        defer {
            if activeStoryToken == token {
                withAnimation(.easeInOut(duration: 0.25)) {
                    isGeneratingStory = false
                }
            }
        }

        let systemModel = SystemLanguageModel.default
        if systemModel.isAvailable {
            do {
                let detailedStory = try await withTimeout(seconds: 10) {
                    let session = LanguageModelSession(
                        instructions: """
                        You are a warm, kind, and imaginative children's story writer.
                        Write specifically for a \(age)-year-old child (Difficulty level: \(difficulty.label)).
                        \(difficulty.storyGuidelines)
                        Include a cute SF Symbol name (e.g. 'star.fill', 'sparkles', 'heart.fill', 'sun.max.fill', 'leaf.fill') and an age-appropriate moral.
                        """
                    )

                    let prompt = force
                        ? "Write a completely NEW and different story titled: '\(item.title)' tailored for a \(age)-year-old child (\(difficulty.label) complexity)."
                        : "Write a wonderful story titled: '\(item.title)' tailored for a \(age)-year-old child (\(difficulty.label) complexity)."

                    let response = try await session.respond(to: prompt, generating: StoryDetailResponse.self)

                    return StoryItem(
                        id: item.id,
                        title: response.content.title.isEmpty ? item.title : response.content.title,
                        targetAge: age,
                        content: response.content.content,
                        moral: response.content.moral,
                        iconName: response.content.iconName
                    )
                }

                guard !Task.isCancelled, activeStoryToken == token else { return }
                updateStoryItem(detailedStory)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled, activeStoryToken == token else { return }
                print("FoundationModels story generation failed: \(error.localizedDescription)")
                await loadFallbackStory(for: item)
            }
        } else {
            await loadFallbackStory(for: item)
        }

        guard !Task.isCancelled, activeStoryToken == token else { return }

        withAnimation(.easeInOut(duration: 0.25)) {
            isGeneratingStory = false
        }
    }

    /// Returns the cached translation for the story in the currently selected language, if available
    func translatedContent(for story: StoryItem) -> TranslatedStory? {
        guard selectedLanguage != .english else { return nil }
        return translationCache[story.id]?[selectedLanguage]
    }

    /// Translates the story using the free translation service if not already cached for the selected language
    func translateStoryIfNeeded(_ story: StoryItem) async {
        let language = selectedLanguage
        guard language != .english, let content = story.content else {
            translationErrorMessage = nil
            isTranslating = false
            return
        }

        if translationCache[story.id]?[language] != nil {
            translationErrorMessage = nil
            isTranslating = false
            return
        }

        let translationKey = "\(story.id.uuidString)-\(language.rawValue)"
        if isTranslating, activeTranslationKey == translationKey {
            return
        }

        let token = UUID()
        activeTranslationToken = token
        activeTranslationKey = translationKey
        isTranslating = true
        translationErrorMessage = nil

        defer {
            if activeTranslationToken == token {
                isTranslating = false
                activeTranslationKey = nil
            }
        }

        do {
            let translated = try await translateService.translateStory(
                title: story.title,
                content: content,
                moral: story.moral,
                to: language
            )

            guard !Task.isCancelled, activeTranslationToken == token else { return }

            withAnimation(.easeInOut(duration: 0.25)) {
                var storyTranslations = translationCache[story.id] ?? [:]
                storyTranslations[language] = translated
                translationCache[story.id] = storyTranslations
            }
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled, activeTranslationToken == token else { return }
            translationErrorMessage = "Translation failed: \(error.localizedDescription)"
        }
    }

    /// Generates an age-appropriate fallback story with cheerful animation
    private func loadFallbackStory(for item: StoryItem) async {
        // Small delay so the user sees the friendly generation spinner
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled else { return }

        let difficulty = StoryDifficulty(age: item.targetAge)
        let storyVariants = fallbackStories(for: difficulty)

        let currentIndex = fallbackStoryIndex[item.id] ?? 0
        let nextIndex = (currentIndex + 1) % storyVariants.count
        fallbackStoryIndex[item.id] = nextIndex

        let variant = storyVariants[currentIndex]

        let fallbackStory = StoryItem(
            id: item.id,
            title: item.title,
            targetAge: item.targetAge,
            content: variant.content,
            moral: variant.moral,
            iconName: variant.icon
        )

        updateStoryItem(fallbackStory)
    }

    private func fallbackStories(for difficulty: StoryDifficulty) -> [(content: String, moral: String, icon: String)] {
        switch difficulty {
        case .gentle:
            return [
                (
                    content: """
                    Little Bear looked up at the soft yellow moon. Tap, tap, tap went his cozy feet on the warm green grass.

                    A friendly little star blinked hello. Goodnight, Moon! Goodnight, Star! Little Bear curled up tight and smiled in his sleep.
                    """,
                    moral: "Sweet dreams come when we feel safe and loved.",
                    icon: "moon.stars.fill"
                ),
                (
                    content: """
                    Splash, splash! Little Duck found a bright blue puddle. One hop, two hops, and round in a happy circle she went!

                    Then the warm sun gave her a soft golden hug. Quack, quack! It was time for a cozy nap.
                    """,
                    moral: "Little splashes make big smiles!",
                    icon: "drop.fill"
                ),
                (
                    content: """
                    Bunny had a soft red ball. Roll, roll, roll went the ball across the quiet meadow.

                    Puppy ran up with a happy wag! They rolled the ball back and forth, giggle by giggle, all afternoon.
                    """,
                    moral: "Playing together is twice as fun!",
                    icon: "heart.fill"
                )
            ]
        case .easy:
            return [
                (
                    content: """
                    Once upon a time, in a bright and sunny green valley, our happy little friend discovered a secret path made of shimmering stones. Every stone glowed with a soft rainbow light when someone stepped on it with a smile!

                    Along the way, two friendly bluebirds fluttered down to chirp cheerful melodies. Together, they hopped past giant singing flowers and shared sweet golden berries under a warm afternoon sun.

                    When dusk arrived and the sky turned soft violet, our little hero returned home with a heart full of giggles, knowing that every new day is a playground waiting to be explored.
                    """,
                    moral: "Curiosity and kindness turn every little walk into a big adventure!",
                    icon: "sparkles"
                ),
                (
                    content: """
                    High up in the fluffy white clouds, the morning sun tickled a gentle little breeze awake. It was time for a very special game: helping all the forest animals find their lost toys before lunchtime!

                    With quick little hops and a very cheerful whistle, every lost acorn, shiny button, and colorful leaf was returned to its happy owner. All the forest creatures gathered in a circle and clapped with delight.

                    As the golden stars began to blink, everyone shared warm cuddles and yummy honey cakes, thankful for such a wonderful and helpful best friend.
                    """,
                    moral: "Helping others brings the brightest sunshine to everyone's day!",
                    icon: "heart.fill"
                ),
                (
                    content: """
                    Way up on top of Whispering Mountain, a playful baby dragon found an abandoned flute made of golden bamboo. When the little dragon blew gently through it, colorful bubbles floated out into the cool mountain air!

                    Each bubble played a soft musical chime when it gently popped against the green pines. The shy rabbits and deer crept out from behind mossy rocks and began to dance around the dragon in a big, happy ring.

                    Nobody was scared of the little dragon anymore because making sweet music brought everyone together in friendship.
                    """,
                    moral: "True friendship begins when we share our special talents with an open heart!",
                    icon: "music.note"
                )
            ]
        case .intermediate:
            return [
                (
                    content: """
                    At the edge of Whispering Woods stood an ancient oak tree whose hollow trunk hid a brass door no bigger than a notebook. When Maya held her grandmother's tarnished compass up to the keyhole, the needle spun wildly and clicked the door open!

                    Inside, spiral stairs led down into a lantern-lit library where books hovered like sleepy fireflies. "We have been waiting for a curious reader," whispered a tiny fox wearing spectacles. "One of our story maps has lost its ending, and the mountain wind scattered the clues."

                    Maya followed the compass across three stone bridges, trading a clever riddle with a sleepy river turtle and rescuing a fallen star-page from a tangled bramble bush. Every clue brought color rushing back to the faded ink.

                    When she placed the final page back into the atlas, the entire library cheered like rustling autumn leaves. Maya climbed back into the twilight knowing that patience and curiosity could unlock almost any mystery.
                    """,
                    moral: "Curiosity and patience help us solve puzzles that seem impossible at first.",
                    icon: "book.closed.fill"
                ),
                (
                    content: """
                    Every autumn, the harbor town of Mistvale hung glowing paper lanterns along the pier—until one foggy Tuesday when every single lantern vanished before sunset! Young Leo grabbed his notebook and spotted a trail of shimmering silver dust leading toward the old lighthouse.

                    Up the winding iron steps, Leo didn't find a thief at all, but a nervous baby cloud-weaver whose storm-breeze had accidentally swept the lanterns into the sky. "I only wanted to borrow a little light because the fog felt too lonely," the creature confessed softly.

                    Thinking fast, Leo gathered empty glass jars, polished mirrors, and colorful ribbons from the lighthouse workshop. Together, they crafted a swirling beacon of rainbow reflections that lit up both the harbor below and the misty clouds above.

                    By nightfall, the townspeople cheered at the brightest sky they had ever seen, and Leo learned that understanding someone's problem is far better than jumping to blame.
                    """,
                    moral: "Listening with kindness turns misunderstandings into wonderful teamwork.",
                    icon: "lightbulb.fill"
                )
            ]
        case .advanced:
            return [
                (
                    content: """
                    High above the copper rooftops of Elderhaven, Mara apprenticed beneath an aging glassmaker whose lenses could capture the faintest shimmer of winter auroras. Yet for weeks, every prism Mara shaped cracked the moment northern light touched its surface.

                    "You are forcing the glass to hold a shape it resists," her mentor observed as snow tapped gently against the workshop panes. Determined to understand, Mara hiked up the frozen ridge before dawn, watching how ice crystals formed naturally along wind-carved granite—never rigid, always yielding to the currents around them.

                    Returning with sketches of frost-ferns and windswept ridges, Mara adjusted the furnace heat and let the molten silica cool slowly in rhythmic intervals. When twilight arrived and ribbons of emerald and violet swept across the horizon, she held her breath and raised the newly forged prism toward the sky.

                    Instead of shattering, the crystal hummed softly and projected a miniature constellation across the workshop ceiling, illuminating forgotten star-paths on the old oak beams. Mara realized then that mastery rarely comes from brute force; it arrives when patience, observation, and craft finally move in harmony.
                    """,
                    moral: "True mastery comes from patience, careful observation, and working in harmony with challenges.",
                    icon: "sparkles"
                ),
                (
                    content: """
                    Beneath the quiet tides of the Silver Bay stood a sunken clocktower whose bronze chimes had been silent for a century. When young cartographer Julian discovered a water-stained blueprint tucked inside an antique spyglass, he noticed an unusual gear etched with the symbol of a rising crescent moon.

                    Navigating his wind-powered skiff above the translucent reef, Julian lowered a waterproof lantern and traced the tower's weathered arches. Schools of luminous lanternfish darted through the coral windows, revealing that giant sea-kelp had gently wedged itself between the ancient pendulum and its cradle.

                    Working carefully with a carved wooden lever so as not to disturb the thriving reef ecosystem, Julian freed the tangled fronds bit by bit. Suddenly, a low, resonant vibration rippled through the water—not loud enough to startle the sea life, yet deep enough to shimmer across the surface like a heartbeat.

                    As Julian charted the rediscovered landmark in his leather-bound journal, he reflected that history isn't meant to be conquered or rewritten—sometimes our greatest role is simply preserving its quiet wonders for those who sail after us.
                    """,
                    moral: "Respecting the past and caring for the world around us keeps hidden wonders alive.",
                    icon: "safari.fill"
                )
            ]
        }
    }

    private func updateStoryItem(_ updated: StoryItem) {
        withAnimation(.easeInOut(duration: 0.35)) {
            self.selectedStory = updated
            if let index = self.storyItems.firstIndex(where: { $0.id == updated.id }) {
                self.storyItems[index] = updated
            }
        }
    }
}
