import SwiftUI
import UIKit
import Photos

struct ContentView: View {
    @EnvironmentObject var photoManager: PhotoManager

    @State private var liveDragRatio: CGFloat = 0
    @State private var feedbackEvent: SwipeFeedbackEvent?
    @State private var showTrashSheet = false
    @State private var showFilterSheet = false
    @State private var showSettingsSheet = false
    @State private var trashPulse = false

    private let keepGreen = Color(red: 0.19, green: 0.82, blue: 0.35)
    private let deleteRed = Color(red: 1.0, green: 0.27, blue: 0.23)

    private var leftButtonIsTrash: Bool { !photoManager.invertSwipe }
    private var leftRatio: CGFloat { max(0, -liveDragRatio) }
    private var rightRatio: CGFloat { max(0, liveDragRatio) }

    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.04, blue: 0.07).ignoresSafeArea()

            ambientDragGlow

            switch photoManager.authorizationStatus {
            case .authorized, .limited:
                mainTriInterface
            case .notDetermined:
                permissionView(isDenied: false)
            default:
                permissionView(isDenied: true)
            }

            if let event = feedbackEvent {
                SwipeBurstOverlay(event: event)
                    .id(event.id)
                    .zIndex(100)
            }
        }
        .sheet(isPresented: $showTrashSheet) {
            TrashSheetView()
                .environmentObject(photoManager)
        }
        .sheet(isPresented: $showFilterSheet) {
            FilterSheetView()
                .environmentObject(photoManager)
        }
        .sheet(isPresented: $showSettingsSheet) {
            SettingsSheetView()
                .environmentObject(photoManager)
        }
        .overlay(alignment: .top) {
            if let message = photoManager.lastDeletionMessage {
                Text(message)
                    .font(.caption.weight(.bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(keepGreen, in: Capsule())
                    .shadow(radius: 10)
                    .padding(.top, 56)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                            withAnimation {
                                photoManager.lastDeletionMessage = nil
                            }
                        }
                    }
            }
        }
    }

    @ViewBuilder
    private var ambientDragGlow: some View {
        let isRight = liveDragRatio > 0
        let intensity = abs(liveDragRatio)
        if intensity > 0.05 {
            let activeAction = photoManager.actionForDirection(isRight: isRight)
            let glowColor = activeAction == .keep ? keepGreen : deleteRed
            RadialGradient(
                gradient: Gradient(colors: [glowColor.opacity(0.28 * intensity), .clear]),
                center: isRight ? .trailing : .leading,
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

    private var mainTriInterface: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Button {
                    showFilterSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: photoManager.activeFilter.iconName)
                            .font(.subheadline.weight(.semibold))
                        Text(photoManager.activeFilter.shortTitle)
                            .font(.subheadline.weight(.bold))
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.bold))
                            .opacity(0.75)
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color.white.opacity(0.1), in: Capsule())
                }

                Spacer()

                let remaining = photoManager.filteredDeck.count
                Text("\(remaining) photo\(remaining > 1 ? "s" : "")")
                    .font(.caption.weight(.bold))
                    .foregroundColor(.white.opacity(0.7))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.06), in: Capsule())

                Button {
                    showSettingsSheet = true
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))
                        .frame(width: 38, height: 38)
                        .background(Color.white.opacity(0.1), in: Circle())
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)

            ZStack {
                if photoManager.isLoading {
                    VStack(spacing: 14) {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(1.3)
                        Text("Chargement de ta photothèque...")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.7))
                    }
                } else if photoManager.filteredDeck.isEmpty {
                    emptyDeckState
                } else {
                    let visibleCards = Array(photoManager.filteredDeck.prefix(3))
                    ForEach(Array(visibleCards.enumerated().reversed()), id: \.element.id) { index, item in
                        PhotoCardView(
                            item: item,
                            isTopCard: index == 0,
                            stackIndex: index,
                            liveDragRatio: $liveDragRatio
                        ) { action, isRight in
                            commitSwipe(action: action, item: item, isRight: isRight)
                        }
                        .zIndex(Double(visibleCards.count - index))
                    }
                }
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if photoManager.filteredDeck.count > 1 {
                HStack(spacing: 6) {
                    ForEach(Array(photoManager.filteredDeck.prefix(6).enumerated()), id: \.element.id) { idx, item in
                        SmallAssetThumbnail(asset: item.asset)
                            .frame(width: idx == 0 ? 44 : 34, height: idx == 0 ? 44 : 34)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(idx == 0 ? Color.white : Color.clear, lineWidth: 2)
                            )
                            .opacity(idx == 0 ? 1.0 : 0.55)
                    }
                }
                .padding(.top, 2)
            }

            HStack(spacing: 28) {
                actionCircleButton(
                    isTrash: leftButtonIsTrash,
                    liveProgress: leftRatio,
                    disabled: photoManager.filteredDeck.isEmpty
                ) {
                    triggerProgrammaticSwipe(isRight: false)
                }

                Button {
                    let generator = UIImpactFeedbackGenerator(style: .light)
                    generator.impactOccurred()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                        photoManager.undoLastAction()
                    }
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(photoManager.history.isEmpty ? .white.opacity(0.25) : .white)
                        .frame(width: 52, height: 52)
                        .background(Color.white.opacity(0.09), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 1))
                }
                .disabled(photoManager.history.isEmpty)

                actionCircleButton(
                    isTrash: !leftButtonIsTrash,
                    liveProgress: rightRatio,
                    disabled: photoManager.filteredDeck.isEmpty
                ) {
                    triggerProgrammaticSwipe(isRight: true)
                }
            }
            .padding(.top, 4)

            Button {
                showTrashSheet = true
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(photoManager.trashIDs.isEmpty ? Color.white.opacity(0.1) : deleteRed.opacity(0.22))
                            .frame(width: 38, height: 38)
                        Image(systemName: "trash.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(photoManager.trashIDs.isEmpty ? .white.opacity(0.45) : deleteRed)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(photoManager.trashIDs.isEmpty
                             ? "Corbeille de session vide"
                             : "\(photoManager.trashIDs.count) photo(s) à supprimer")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(.white)

                        if !photoManager.trashIDs.isEmpty {
                            Text("\(ByteFormatterHelper.format(photoManager.trashTotalBytes)) prêts à être libérés")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(deleteRed)
                        } else {
                            Text("Swipe vers \(photoManager.invertSwipe ? "la droite" : "la gauche") pour ajouter")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }

                    Spacer()

                    if !photoManager.trashIDs.isEmpty {
                        Text("Vider")
                            .font(.caption.weight(.bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(deleteRed, in: Capsule())
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(photoManager.trashIDs.isEmpty ? Color.white.opacity(0.08) : deleteRed.opacity(0.45), lineWidth: 1)
                )
                .scaleEffect(trashPulse ? 1.04 : 1.0)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder
    private func actionCircleButton(
        isTrash: Bool,
        liveProgress: CGFloat,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let color = isTrash ? deleteRed : keepGreen
        let icon = isTrash ? "xmark" : "checkmark"

        Button(action: action) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.16 + 0.78 * liveProgress))
                    .frame(width: 66, height: 66)
                    .overlay(
                        Circle()
                            .stroke(color.opacity(0.55 + 0.45 * liveProgress), lineWidth: 2)
                    )
                    .shadow(color: color.opacity(0.2 + 0.6 * liveProgress), radius: 14)

                Image(systemName: icon)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(liveProgress > 0.4 ? .white : color)
            }
            .scaleEffect(1.0 + 0.14 * liveProgress)
        }
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1.0)
    }

    private var emptyDeckState: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles")
                .font(.system(size: 52))
                .foregroundColor(keepGreen)
            Text("Tout est trié !")
                .font(.title2.weight(.bold))
                .foregroundColor(.white)
            Text("Il ne reste plus aucune photo à trier dans « \(photoManager.activeFilter.title) ».")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.65))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            HStack(spacing: 12) {
                Button("Changer d'album") {
                    showFilterSheet = true
                }
                .font(.subheadline.weight(.bold))
                .foregroundColor(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(Color.white.opacity(0.14), in: Capsule())

                if !photoManager.trashIDs.isEmpty {
                    Button("Vider la corbeille") {
                        showTrashSheet = true
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(deleteRed, in: Capsule())
                }
            }
            .padding(.top, 6)
        }
    }

    private func permissionView(isDenied: Bool) -> some View {
        VStack(spacing: 22) {
            ZStack {
                Circle()
                    .fill(keepGreen.opacity(0.15))
                    .frame(width: 100, height: 100)
                Image(systemName: "photo.stack.fill")
                    .font(.system(size: 44))
                    .foregroundColor(keepGreen)
            }

            Text("Trie tes photos en un geste")
                .font(.title2.weight(.bold))
                .foregroundColor(.white)

            Text(isDenied
                 ? "L'accès à ta photothèque a été refusé. Active-le dans les Réglages de ton iPhone pour utiliser SwipeClean."
                 : "SwipeClean a besoin d'un accès complet à tes photos pour les afficher et supprimer en lot celles que tu places dans la corbeille.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button {
                if isDenied, let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                } else {
                    photoManager.requestPermission()
                }
            } label: {
                Text(isDenied ? "Ouvrir les Réglages" : "Autoriser l'accès aux Photos")
                    .font(.headline.weight(.bold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 16)
                    .background(keepGreen, in: Capsule())
            }
        }
    }

    private func triggerProgrammaticSwipe(isRight: Bool) {
        guard let topItem = photoManager.filteredDeck.first else { return }
        let action = photoManager.actionForDirection(isRight: isRight)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(action == .keep ? .success : .warning)
        commitSwipe(action: action, item: topItem, isRight: isRight)
    }

    private func commitSwipe(action: SwipeActionType, item: PhotoItem, isRight: Bool) {
        let sizeBytes = photoManager.fileSize(for: item)
        let sizeText = sizeBytes > 0 ? ByteFormatterHelper.format(sizeBytes) : ""

        feedbackEvent = SwipeFeedbackEvent(action: action, isRightSide: isRight, sizeText: sizeText)

        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            photoManager.performSwipe(action, on: item)
            liveDragRatio = 0
        }

        if action == .trash {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) {
                trashPulse = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                    trashPulse = false
                }
            }
        }
    }
}
