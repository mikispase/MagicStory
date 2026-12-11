//
//  StoryList.swift
//  beautiful story
//
//

import SwiftUI

struct StoryList: View {
    @Bindable var viewModel: StoryViewModel

    // Vibrant playful pastel palette for cards
    private let cardGradients: [[Color]] = [
        [Color.pink.opacity(0.85), Color.purple.opacity(0.85)],
        [Color.orange.opacity(0.85), Color.pink.opacity(0.85)],
        [Color.cyan.opacity(0.85), Color.blue.opacity(0.85)],
        [Color.green.opacity(0.85), Color.teal.opacity(0.85)],
        [Color.purple.opacity(0.85), Color.indigo.opacity(0.85)]
    ]

    var body: some View {
        ZStack {
            // Cheerful playful background
            LinearGradient(
                colors: [
                    Color.yellow.opacity(0.18),
                    Color.pink.opacity(0.12),
                    Color.purple.opacity(0.15)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    // Header banner
                    VStack(spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .foregroundStyle(.orange)
                            Text("Pick a Magic Tale")
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [.purple, .pink],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                            Image(systemName: "star.fill")
                                .foregroundStyle(.yellow)
                        }

                        Text("Tap any title below to hear a wonderful story generated just for you!")
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)

                        // Active reader age, difficulty, and language summary badge
                        HStack(spacing: 8) {
                            Label("Age \(viewModel.selectedAge)", systemImage: "birthday.cake.fill")
                            Text("•")
                            Text(viewModel.currentDifficulty.label)
                            Text("•")
                            Label(viewModel.selectedLanguage.displayName, systemImage: "globe")
                        }
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.purple)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.purple.opacity(0.1), in: Capsule())
                    }
                    .padding(.top, 10)

                    // Loading State or Story Title Cards
                    if viewModel.isGeneratingTitles && (viewModel.storyItems.isEmpty || viewModel.lastGeneratedAge != viewModel.selectedAge) {
                        VStack(spacing: 16) {
                            ProgressView()
                                .scaleEffect(1.4)
                                .tint(.purple)
                            Text("Dreaming up \(viewModel.currentDifficulty.label.lowercased()) tales for age \(viewModel.selectedAge)...")
                                .font(.headline)
                                .foregroundStyle(.purple)
                                .multilineTextAlignment(.center)
                        }
                        .padding(40)
                    } else {
                        LazyVStack(spacing: 16) {
                            ForEach(Array(viewModel.storyItems.enumerated()), id: \.element.id) { index, item in
                                NavigationLink {
                                    StoryDetailView(item: item, viewModel: viewModel)
                                } label: {
                                    storyCard(item: item, index: index)
                                }
                                .buttonStyle(BouncyButtonStyle())
                            }
                        }
                        .padding(.horizontal, 20)
                    }

                    // Regenerate button
                    Button {
                        Task {
                            await viewModel.generateTitles(force: true)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.clockwise.circle.fill")
                                .font(.title3)
                            Text("Get New Magic Titles")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 14)
                        .background(
                            LinearGradient(
                                colors: [.orange, .pink],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: Capsule()
                        )
                        .shadow(color: .pink.opacity(0.35), radius: 8, y: 4)
                    }
                    .disabled(viewModel.isGeneratingTitles)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
            }
        }
        .navigationTitle("✨ Magic Stories")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task(id: "\(viewModel.selectedAge)-\(viewModel.selectedLanguage.rawValue)") {
            if viewModel.lastGeneratedAge != viewModel.selectedAge || viewModel.storyItems.isEmpty {
                await viewModel.generateTitles()
            } else {
                await viewModel.translateTitlesIfNeeded()
            }
        }
    }

    @ViewBuilder
    private func storyCard(item: StoryItem, index: Int) -> some View {
        let gradientColors = cardGradients[index % cardGradients.count]

        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.3))
                    .frame(width: 48, height: 48)

                Text("\(index + 1)")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.displayTitle(for: item))
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("Tap to read 📖")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
            }

            Spacer()

            Image(systemName: "chevron.right.circle.fill")
                .font(.system(size: 24))
                .foregroundStyle(.white.opacity(0.9))
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: gradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22)
        )
        .shadow(color: gradientColors[0].opacity(0.3), radius: 10, y: 5)
    }
}

// Bouncy kid-friendly button press effect
struct BouncyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

#Preview {
    NavigationStack {
        StoryList(viewModel: StoryViewModel())
    }
}
