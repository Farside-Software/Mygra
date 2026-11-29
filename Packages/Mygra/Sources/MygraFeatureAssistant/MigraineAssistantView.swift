//
//  MigraineAssistantView.swift
//  MygraFeatureAssistant
//
//  The Apple Intelligence analyst chat over `InsightModel`. A Mygra Plus feature: when
//  the entitlement is missing the sheet shows the unlock prompt instead of the chat.
//

#if os(iOS)
import SwiftUI
import MygraCore
import MygraDesignSystem
import MygraFeatureShared

public struct MigraineAssistantView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(InsightModel.self) private var insights
    @Environment(PaywallPresenter.self) private var paywall

    @State private var inputText = ""
    @State private var lastConversationCount = 0

    public init() {}

    private var isBusy: Bool { insights.isSending || insights.isGeneratingGuidance }

    private var sendEnabled: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isBusy
    }

    /// Messages to draw: the reply being streamed is empty until its first words arrive,
    /// and the typing indicator stands in for it.
    private var visibleMessages: [ChatMessage] {
        insights.conversation.filter { $0.role != .system && !$0.content.isEmpty }
    }

    /// Starter questions show until the person has said something.
    private var showsStarters: Bool {
        !isBusy && !visibleMessages.contains { $0.role == .user }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient.mygraWash
                    .ignoresSafeArea()

                if insights.canUseIntelligence {
                    chat
                } else {
                    locked
                }
            }
        }
    }

    private var locked: some View {
        VStack(spacing: Brand.Space.lg) {
            Spacer()
            AppleIntelligenceSymbol()
                .font(.system(size: 48))
            Text("Migraine Assistant")
                .font(.title2).bold()
            Text(PlusFeature.assistant.paywallReason)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                Haptics.lightImpact()
                dismiss()
                paywall.present(.assistant)
            } label: {
                Label("Unlock with Mygra Plus", systemImage: "lock.open.fill")
            }
            .primaryActionButton()
            Spacer()
        }
        .frame(maxWidth: Brand.readableWidth)
        .frame(maxWidth: .infinity)
        .padding(Brand.Space.xl)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .cancel) {
                    Haptics.lightImpact()
                    dismiss()
                } label: {
                    Label("Close", systemImage: "xmark")
                }
                .tint(.red)
            }
        }
    }

    private var chat: some View {
        Group {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 12) {
                        VStack(spacing: 8) {
                            Text("Migraine Assistant")
                                .font(.title2).bold()
                            AppleIntelligenceBadge(isGenerating: isBusy)
                        }
                        .id("assistantHeader")

                        Divider().padding(.horizontal)

                        ForEach(Array(visibleMessages.enumerated()), id: \.offset) { index, message in
                            ChatBubble(message: message)
                                .id(messageID(for: index, message: message))
                                .padding(.horizontal, 12)
                        }

                        if showsStarters {
                            starters
                        }

                        if insights.isAwaitingFirstToken || (insights.isGeneratingGuidance && !insights.isSending) {
                            HStack {
                                TypingIndicator()
                                    .padding(10)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(secondaryBackground))
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .transition(.opacity)
                        }

                        Color.clear.frame(height: 8).id(Self.bottomID)
                    }
                    .padding(.top, 8)
                }
                .contentShape(Rectangle())
                .onTapGesture { Haptics.lightImpact() }
                .onChange(of: insights.conversation) { _, _ in
                    scrollToBottom(proxy: proxy, animated: !insights.isSending)
                }
                .onChange(of: isBusy) { wasBusy, nowBusy in
                    scrollToBottom(proxy: proxy)
                    guard wasBusy, !nowBusy else { return }
                    let messages = visibleMessages
                    if messages.count > lastConversationCount, let last = messages.last, last.role == .assistant {
                        if last.content == InsightModel.chatFailureReply {
                            Haptics.error()
                        } else {
                            Haptics.success()
                        }
                    }
                    lastConversationCount = messages.count
                }
                .onAppear {
                    lastConversationCount = visibleMessages.count
                    if !insights.isChatActive {
                        Task { await insights.startChat() }
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        scrollToBottom(proxy: proxy)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                inputBar
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) {
                        Haptics.lightImpact()
                        dismiss()
                    } label: {
                        Label("Close", systemImage: "xmark")
                    }
                    .tint(.red)
                }
            }
        }
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField("Message", text: $inputText)
                .textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .lineLimit(1)
                .disabled(isBusy)
                .submitLabel(.send)
                .onChange(of: inputText) { _, newValue in
                    if newValue.contains(where: \.isNewline) {
                        inputText = newValue.filter { !$0.isNewline }
                    }
                }
                .onSubmit {
                    Haptics.lightImpact()
                    send()
                }

            Button {
                Haptics.lightImpact()
                send()
            } label: {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .mygraSymbolEffect(.wiggle, value: sendEnabled)
                    .foregroundStyle(.white.gradient)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(sendEnabled ? Color.mygraBlueFill : Color.secondary.opacity(0.25)))
            }
            .buttonStyle(.plain)
            .mygraAnimation(.spring(response: 0.25, dampingFraction: 0.9), value: sendEnabled)
            .accessibilityLabel("Send")
            .disabled(!sendEnabled)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Capsule(style: .continuous).fill(.regularMaterial))
        .overlay(Capsule(style: .continuous).strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5))
        .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 2)
    }

    private var starters: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Try asking")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(insights.starterQuestions, id: \.self) { question in
                Button {
                    Haptics.lightImpact()
                    send(question)
                } label: {
                    Text(question)
                        .font(.subheadline)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: 14))
                .tint(.mygraBlueInk)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    private func send(_ text: String? = nil) {
        let text = (text ?? inputText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isBusy else { return }
        inputText = ""
        Task { await insights.send(text) }
    }

    /// Stable per row, so a reply that grows while streaming keeps its identity.
    private func messageID(for index: Int, message: ChatMessage) -> String {
        "\(index)-\(message.role.rawValue)"
    }

    private static let bottomID = "assistantBottom"

    private func scrollToBottom(proxy: ScrollViewProxy, animated: Bool = true) {
        if animated {
            MygraMotion.withAnimation(.easeOut(duration: 0.25)) {
                proxy.scrollTo(Self.bottomID, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(Self.bottomID, anchor: .bottom)
        }
    }
}

#if DEBUG
#Preview("Migraine Assistant") {
    MigraineAssistantView()
        .previewEnvironment()
}
#endif
#endif
