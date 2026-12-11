//
//  StoryDetailView.swift
//  beautiful story
//

import SwiftUI

struct StoryDetailView: View {
    let item: StoryItem
    @Bindable var viewModel: StoryViewModel
    @State private var narration = NarrationManager()
    @State private var areInlineControlsVisible: Bool = true

    private var activeStory: (story: StoryItem, title: String, content: String, moral: String?)? {
        guard !viewModel.isGeneratingStory,
              let story = viewModel.selectedStory,
              let content = story.content else {
            return nil
        }
        let translated = viewModel.translatedContent(for: story)
        return (
            story: story,
            title: translated?.title ?? story.title,
            content: translated?.content ?? content,
            moral: translated?.moral ?? story.moral
        )
    }

    var body: some View {
        ZStack {
            // Cheerful pastel gradient background
            LinearGradient(
                colors: [Color.pink.opacity(0.15), Color.orange.opacity(0.12), Color.purple.opacity(0.15)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            if viewModel.isGeneratingStory {
                VStack(spacing: 20) {
                    ProgressView()
                        .scaleEffect(1.6)
                        .tint(.purple)

                    Text("Weaving a magical story...")
                        .font(.headline)
                        .foregroundStyle(.purple)

                    Text("Using Apple Intelligence ✨")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(32)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
                .shadow(color: .purple.opacity(0.15), radius: 10, y: 5)
            } else if let active = activeStory {
                let titleRange = titleHighlightRange(for: active.title)
                let contentRange = contentHighlightRange(for: active.content, title: active.title)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        // Header icon badge
                        HStack {
                            Spacer()
                            Image(systemName: active.story.iconName ?? "sparkles")
                                .font(.system(size: 42))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [.pink, .purple, .blue],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .padding(18)
                                .background(
                                    Circle()
                                        .fill(.white)
                                        .shadow(color: .purple.opacity(0.25), radius: 12, y: 4)
                                )
                            Spacer()
                        }
                        .padding(.top, 10)

                        // Title (highlights spoken word during playback)
                        Text(highlightedAttributedText(active.title, nsRange: titleRange))
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.purple)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)

                        // Language & Audio Narration Controls
                        VStack(spacing: 20) {
                            // Language Picker Bar
                            translationBar(story: active.story)

                            // Audio Narration Control Bar (Slow & Classic Voice)
                            audioNarrationBar(title: active.title, content: active.content)
                        }
                        .onScrollVisibilityChange(threshold: 0.05) { isVisible in
                            if areInlineControlsVisible != isVisible {
                                areInlineControlsVisible = isVisible
                            }
                        }

                        // Story Body Card (highlights spoken word during playback)
                        VStack(alignment: .leading, spacing: 16) {
                            Text(highlightedAttributedText(active.content, nsRange: contentRange))
                                .font(.system(size: 19, weight: .regular, design: .rounded))
                                .lineSpacing(8)
                                .foregroundStyle(.primary.opacity(0.85))
                        }
                        .padding(24)

                        // Lesson / Moral Card
                        if let moral = active.moral, !moral.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    Image(systemName: "heart.fill")
                                        .foregroundStyle(.pink)
                                    Text("Happy Lesson")
                                        .font(.headline)
                                        .foregroundStyle(.pink)
                                }

                                Text(moral)
                                    .font(.system(size: 17, weight: .medium, design: .rounded))
                                    .foregroundStyle(.primary.opacity(0.8))
                            }
                            .padding(20)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 20)
                                    .fill(Color.yellow.opacity(0.2))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20)
                                            .stroke(Color.yellow.opacity(0.4), lineWidth: 2)
                                    )
                            )
                        }

                        // Re-generate button
                        HStack {
                            Spacer()
                            Button {
                                narration.stop()
                                areInlineControlsVisible = true
                                Task {
                                    await viewModel.generateStory(for: item, force: true)
                                }
                            } label: {
                                Label("Tell It Again Differently", systemImage: "arrow.triangle.2.circlepath")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 14)
                                    .background(
                                        LinearGradient(
                                            colors: [.pink, .purple],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        ),
                                        in: Capsule()
                                    )
                                    .shadow(color: .purple.opacity(0.3), radius: 8, y: 4)
                            }
                            .disabled(viewModel.isGeneratingStory)
                            Spacer()
                        }
                        .padding(.top, 10)
                        .padding(.bottom, 24)
                    }
                    .padding(.horizontal, 20)
                }
                .onChange(of: viewModel.selectedLanguage) {
                    narration.stop()
                }
                .task(id: viewModel.selectedLanguage) {
                    await viewModel.translateStoryIfNeeded(active.story)
                }
            }
        }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .topBarTrailing) {
                toolbarControls
            }
            .hidden(areInlineControlsVisible || activeStory == nil)
            #else
            ToolbarItem(placement: .primaryAction) {
                toolbarControls
            }
            .hidden(areInlineControlsVisible || activeStory == nil)
            #endif
        }
        .onDisappear {
            narration.stop()
        }
        .task {
            if viewModel.selectedStory?.id != item.id || viewModel.selectedStory?.content == nil {
                await viewModel.generateStory(for: item)
            }
        }
    }

    @ViewBuilder
    private var toolbarControls: some View {
        if let active = activeStory {
            HStack(spacing: 12) {
                Menu {
                    Picker("Language", selection: $viewModel.selectedLanguage) {
                        ForEach(StoryLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                } label: {
                    if viewModel.isTranslating {
                        ProgressView()
                            .tint(.purple)
                    } else {
                        Image(systemName: "globe")
                            .foregroundStyle(.purple)
                    }
                }
                .accessibilityLabel("Translate Story")

                if narration.isSpeaking {
                    Button {
                        if narration.isPaused {
                            narration.resume()
                        } else {
                            narration.pause()
                        }
                    } label: {
                        Image(systemName: narration.isPaused ? "play.fill" : "pause.fill")
                            .foregroundStyle(.indigo)
                    }
                    .accessibilityLabel(narration.isPaused ? "Resume narration" : "Pause narration")

                    Button {
                        narration.stop()
                    } label: {
                        Image(systemName: "stop.fill")
                            .foregroundStyle(.pink)
                    }
                    .accessibilityLabel("Stop narration")
                } else {
                    Button {
                        let fullTextToRead = "\(active.title). \(active.content)"
                        narration.speak(
                            text: fullTextToRead,
                            languageCode: viewModel.selectedLanguage.speechLanguageCode
                        )
                    } label: {
                        Image(systemName: "play.circle.fill")
                            .foregroundStyle(.indigo)
                    }
                    .disabled(viewModel.isTranslating)
                    .accessibilityLabel("Play story")
                }
            }
            .transaction { transaction in
                transaction.animation = nil
            }
        }
    }

    // MARK: - Translation Bar
    @ViewBuilder
    private func translationBar(story: StoryItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "globe")
                    .font(.system(size: 22))
                    .foregroundStyle(Color.purple)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Translate Story")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.purple)

                    Text("Free multi-language translation")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if viewModel.isTranslating {
                    ProgressView()
                        .tint(.purple)
                }

                Picker("Language", selection: $viewModel.selectedLanguage) {
                    ForEach(StoryLanguage.allCases) { language in
                        Text(language.displayName).tag(language)
                    }
                }
                .pickerStyle(.menu)
                .tint(.purple)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.purple.opacity(0.1), in: Capsule())
            }

            if let translationError = viewModel.translationErrorMessage {
                HStack {
                    Text(translationError)
                        .font(.caption)
                        .foregroundStyle(.red)
                    Spacer()
                    Button("Retry") {
                        Task {
                            await viewModel.translateStoryIfNeeded(story)
                        }
                    }
                    .font(.caption.bold())
                    .foregroundStyle(.purple)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.purple.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(Color.purple.opacity(0.22), lineWidth: 1.5)
                )
        )
    }

    // MARK: - Highlight Helpers
    private func titleHighlightRange(for title: String) -> NSRange? {
        guard let range = narration.spokenRange else { return nil }
        let titleLength = (title as NSString).length
        guard range.location >= 0, range.location < titleLength else { return nil }
        let clampedLength = min(range.length, titleLength - range.location)
        return clampedLength > 0 ? NSRange(location: range.location, length: clampedLength) : nil
    }

    private func contentHighlightRange(for content: String, title: String) -> NSRange? {
        guard let range = narration.spokenRange else { return nil }
        let prefixLength = (title as NSString).length + 2 // Accounts for ". "
        let contentLength = (content as NSString).length
        let localLocation = range.location - prefixLength
        guard localLocation >= 0, localLocation < contentLength else { return nil }
        let clampedLength = min(range.length, contentLength - localLocation)
        return clampedLength > 0 ? NSRange(location: localLocation, length: clampedLength) : nil
    }

    private func highlightedAttributedText(_ text: String, nsRange: NSRange?) -> AttributedString {
        var attributed = AttributedString(text)
        guard let nsRange,
              let stringRange = Range(nsRange, in: text),
              let attrRange = Range(stringRange, in: attributed) else {
            return attributed
        }
        attributed[attrRange].backgroundColor = Color.yellow.opacity(0.75)
        attributed[attrRange].foregroundColor = .black
        return attributed
    }

    // MARK: - Audio Narration Bar
    @ViewBuilder
    private func audioNarrationBar(title: String, content: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: narration.isSpeaking && !narration.isPaused ? "waveform.circle.fill" : "speaker.wave.2.bubble.fill")
                .font(.system(size: 26))
                .foregroundStyle(Color.indigo)
                .symbolEffect(.variableColor.iterative, isActive: narration.isSpeaking && !narration.isPaused)

            VStack(alignment: .leading, spacing: 2) {
                Text(narration.isSpeaking && !narration.isPaused ? "Reading Slow & Classic..." : "Listen to Story")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.indigo)

                Text("Gentle, slow bedtime narration")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if narration.isSpeaking {
                // Pause / Resume
                Button {
                    if narration.isPaused {
                        narration.resume()
                    } else {
                        narration.pause()
                    }
                } label: {
                    Image(systemName: narration.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Color.indigo, in: Circle())
                }

                // Stop button
                Button {
                    narration.stop()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Color.pink, in: Circle())
                }
            } else {
                // Play / Start speaking
                Button {
                    let fullTextToRead = "\(title). \(content)"
                    narration.speak(
                        text: fullTextToRead,
                        languageCode: viewModel.selectedLanguage.speechLanguageCode
                    )
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 18))
                        Text("Play")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.indigo, in: Capsule())
                }
                .disabled(viewModel.isTranslating)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.indigo.opacity(0.12))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(Color.indigo.opacity(0.25), lineWidth: 1.5)
                )
        )
    }
}

#Preview {
    NavigationStack {
        StoryDetailView(
            item: StoryItem(
                title: "The Little Blue Dragon Who Loved Apples",
                content: "Once upon a time in a sunny mountain, a little blue dragon named Toby loved apples more than anything...",
                moral: "Sharing sweet treats brings true friends!",
                iconName: "star.fill"
            ),
            viewModel: StoryViewModel()
        )
    }
}
