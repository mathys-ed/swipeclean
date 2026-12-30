import SwiftUI
import UIKit

struct PhotoCardView: View {
    @EnvironmentObject var photoManager: PhotoManager
    let item: PhotoItem
    let isTopCard: Bool
    let stackIndex: Int
    @Binding var liveDragRatio: CGFloat
    let onCommitSwipe: (SwipeActionType, Bool) -> Void

    @State private var offset: CGSize = .zero
    @State private var hasTriggeredThresholdHaptic = false
    @State private var hasCommitted = false
    @State private var isMuted: Bool = true
    @State private var isZoomed: Bool = false

    private let swipeThreshold: CGFloat = 115

    private var currentAction: SwipeActionType? {
        guard abs(offset.width) > 10 else { return nil }
        return photoManager.actionForDirection(isRight: offset.width > 0)
    }

    private var dragProgress: CGFloat {
        min(abs(offset.width) / swipeThreshold, 1.0)
    }

    private var accentColor: Color {
        guard let action = currentAction else { return .clear }
        return action == .keep
            ? Color(red: 0.19, green: 0.82, blue: 0.35)
            : Color(red: 1.0, green: 0.27, blue: 0.23)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                AssetMediaView(
                    item: item,
                    isTopCard: isTopCard,
                    isMuted: $isMuted,
                    isZoomed: $isZoomed
                )
                .frame(width: geo.size.width, height: geo.size.height)

                if isTopCard, currentAction != nil {
                    LinearGradient(
                        colors: [
                            accentColor.opacity(0.42 * dragProgress),
                            accentColor.opacity(0.14 * dragProgress)
                        ],
                        startPoint: offset.width > 0 ? .trailing : .leading,
                        endPoint: offset.width > 0 ? .leading : .trailing
                    )
                    .allowsHitTesting(false)
                }

                VStack {
                    HStack {
                        if item.isVideo {
                            Label(item.formattedDuration, systemImage: "video.fill")
                                .font(.caption.weight(.bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(.black.opacity(0.55), in: Capsule())
                        } else if item.isScreenshot {
                            Label("Capture", systemImage: "camera.viewfinder")
                                .font(.caption.weight(.bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(.black.opacity(0.55), in: Capsule())
                        }

                        Spacer()

                        if item.isVideo && isTopCard {
                            Button {
                                isMuted.toggle()
                            } label: {
                                Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(width: 36, height: 36)
                                    .background(.black.opacity(0.55), in: Circle())
                            }
                        }

                        if isTopCard {
                            Button {
                                let generator = UIImpactFeedbackGenerator(style: .light)
                                generator.impactOccurred()
                                photoManager.toggleFavorite(for: item)
                            } label: {
                                Image(systemName: item.isFavorite ? "heart.fill" : "heart")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(item.isFavorite ? .pink : .white)
                                    .frame(width: 36, height: 36)
                                    .background(.black.opacity(0.55), in: Circle())
                            }
                        }
                    }
                    .padding(16)

                    Spacer()

                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.formattedDate)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.white)
                            let sizeBytes = photoManager.fileSize(for: item)
                            if sizeBytes > 0 {
                                Text(ByteFormatterHelper.format(sizeBytes))
                                    .font(.caption.weight(.bold))
                                    .foregroundColor(.white.opacity(0.75))
                            }
                        }
                        Spacer()
                        if !item.isVideo && isTopCard {
                            Text(isZoomed ? "2x Zoom" : "Double-tap : zoom")
                                .font(.caption2.weight(.medium))
                                .foregroundColor(.white.opacity(0.65))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(.black.opacity(0.4), in: Capsule())
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 18)
                    .padding(.top, 44)
                    .background(
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.78)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }

                if isTopCard, let action = currentAction, dragProgress > 0.12 {
                    VStack {
                        HStack {
                            if offset.width < 0 { Spacer() }

                            HStack(spacing: 8) {
                                Image(systemName: action == .keep ? "checkmark.circle.fill" : "trash.fill")
                                    .font(.system(size: 20, weight: .black))
                                Text(action == .keep ? "GARDER" : "SUPPRIMER")
                                    .font(.system(size: 20, weight: .black, design: .rounded))
                                    .tracking(1.2)
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(accentColor.opacity(0.92), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(.white.opacity(0.65), lineWidth: 2)
                            )
                            .shadow(color: accentColor.opacity(0.7), radius: 14)
                            .rotationEffect(.degrees(offset.width > 0 ? -12 : 12))
                            .scaleEffect(0.78 + 0.28 * dragProgress)
                            .opacity(Double(min(dragProgress * 1.4, 1.0)))

                            if offset.width > 0 { Spacer() }
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, 72)

                        Spacer()
                    }
                    .allowsHitTesting(false)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(
                        isTopCard && currentAction != nil
                            ? accentColor.opacity(0.9 * dragProgress)
                            : Color.white.opacity(0.12),
                        lineWidth: isTopCard && currentAction != nil ? 3 : 1
                    )
            )
            .shadow(
                color: isTopCard && currentAction != nil
                    ? accentColor.opacity(0.55 * dragProgress)
                    : Color.black.opacity(0.45),
                radius: isTopCard && currentAction != nil ? 28 : 16,
                y: 10
            )
            .scaleEffect(isTopCard ? 1.0 : max(0.90, 1.0 - CGFloat(stackIndex) * 0.045))
            .offset(
                x: isTopCard ? offset.width : 0,
                y: isTopCard ? offset.height * 0.35 : CGFloat(stackIndex) * 14
            )
            .rotationEffect(.degrees(isTopCard ? Double(offset.width / 18) : 0))
            .opacity(isTopCard ? 1.0 : max(0.4, 1.0 - Double(stackIndex) * 0.25))
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        guard isTopCard && !isZoomed && !hasCommitted else { return }
                        offset = value.translation
                        liveDragRatio = max(-1.0, min(1.0, value.translation.width / swipeThreshold))

                        let crossed = abs(value.translation.width) >= swipeThreshold
                        if crossed && !hasTriggeredThresholdHaptic {
                            let generator = UIImpactFeedbackGenerator(style: .medium)
                            generator.impactOccurred()
                            hasTriggeredThresholdHaptic = true
                        } else if !crossed && hasTriggeredThresholdHaptic {
                            hasTriggeredThresholdHaptic = false
                        }
                    }
                    .onEnded { value in
                        guard isTopCard && !isZoomed && !hasCommitted else { return }
                        let predictedWidth = value.predictedEndTranslation.width
                        let effectiveWidth = abs(value.translation.width) >= swipeThreshold
                            ? value.translation.width
                            : (abs(predictedWidth) > swipeThreshold * 1.4 ? predictedWidth : 0)

                        if abs(effectiveWidth) >= swipeThreshold {
                            let isRight = effectiveWidth > 0
                            let action = photoManager.actionForDirection(isRight: isRight)
                            flyOut(isRight: isRight, action: action)
                        } else {
                            withAnimation(.spring(response: 0.38, dampingFraction: 0.75)) {
                                offset = .zero
                                liveDragRatio = 0
                                hasTriggeredThresholdHaptic = false
                            }
                        }
                    }
            )
        }
    }

    private func flyOut(isRight: Bool, action: SwipeActionType) {
        guard !hasCommitted else { return }
        hasCommitted = true

        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(action == .keep ? .success : .warning)

        withAnimation(.easeIn(duration: 0.22)) {
            offset = CGSize(width: isRight ? 620 : -620, height: offset.height + 40)
            liveDragRatio = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            onCommitSwipe(action, isRight)
        }
    }
}
