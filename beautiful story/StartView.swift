//
//  StartView.swift
//  beautiful story
//

import SwiftUI

struct StartView: View {
    @State private var viewModel = StoryViewModel()

    var body: some View {
        NavigationStack {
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
                    VStack(spacing: 24) {
                        // Hero header
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(.white.opacity(0.9))
                                    .frame(width: 88, height: 88)
                                    .shadow(color: .purple.opacity(0.2), radius: 14, y: 6)

                                Image(systemName: "sparkles")
                                    .font(.system(size: 40))
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: [.orange, .pink, .purple],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                            }
                            .padding(.top, 16)

                            Text("Magic Stories")
                                .font(.system(size: 34, weight: .bold, design: .rounded))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [.purple, .pink],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )

                            Text("Choose the reader's age and language to customize story difficulty and narration.")
                                .font(.system(size: 15, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 16)
                        }

                        // Settings Cards
                        VStack(spacing: 16) {
                            agePickerCard
                            languagePickerCard
                        }
                        .padding(.horizontal, 20)

                        // Continue to StoryList
                        NavigationLink {
                            StoryList(viewModel: viewModel)
                        } label: {
                            HStack(spacing: 10) {
                                Text("Explore Magic Tales")
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                Image(systemName: "arrow.right.circle.fill")
                                    .font(.title3)
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                LinearGradient(
                                    colors: [.orange, .pink, .purple],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: Capsule()
                            )
                            .shadow(color: .pink.opacity(0.35), radius: 10, y: 5)
                        }
                        .buttonStyle(BouncyButtonStyle())
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                    }
                    .padding(.vertical, 20)
                }
            }
            .navigationTitle("Welcome")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        }
    }

    private var agePickerCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.purple.opacity(0.2), .pink.opacity(0.2)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 46, height: 46)

                Image(systemName: "birthday.cake.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(.purple)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("Reader's Age")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Text("\(viewModel.currentDifficulty.label) • \(viewModel.currentDifficulty.description)")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Picker("Age", selection: $viewModel.selectedAge) {
                ForEach(StoryViewModel.ageRange, id: \.self) { age in
                    Text("\(age) yrs").tag(age)
                }
            }
            .pickerStyle(.menu)
            .tint(.purple)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.purple.opacity(0.1), in: Capsule())
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.purple.opacity(0.2), lineWidth: 1.5)
                )
        )
        .shadow(color: .purple.opacity(0.08), radius: 8, y: 4)
    }

    private var languagePickerCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.indigo.opacity(0.2), .cyan.opacity(0.2)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 46, height: 46)

                Image(systemName: "globe")
                    .font(.system(size: 20))
                    .foregroundStyle(.indigo)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("Story Language")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Text("Stories, titles & audio narration")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Picker("Language", selection: $viewModel.selectedLanguage) {
                ForEach(StoryLanguage.allCases) { language in
                    Text(language.displayName).tag(language)
                }
            }
            .pickerStyle(.menu)
            .tint(.indigo)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.indigo.opacity(0.1), in: Capsule())
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.indigo.opacity(0.2), lineWidth: 1.5)
                )
        )
        .shadow(color: .indigo.opacity(0.08), radius: 8, y: 4)
    }
}

#Preview {
    StartView()
}
