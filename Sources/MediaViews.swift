import SwiftUI
import UIKit
import Photos
import AVKit
import AVFoundation

struct AssetMediaView: View {
    let item: PhotoItem
    let isTopCard: Bool
    @Binding var isMuted: Bool
    @Binding var isZoomed: Bool

    @State private var image: UIImage?
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?
    @State private var isDownloadingCloud: Bool = false
    @State private var zoomScale: CGFloat = 1.0
    @State private var lastZoomScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color(red: 0.09, green: 0.09, blue: 0.12)

            if item.isVideo && isTopCard, let player = player {
                LoopingVideoLayerView(player: player)
                    .onAppear {
                        player.isMuted = isMuted
                        player.play()
                    }
                    .onDisappear {
                        player.pause()
                    }
                    .onChange(of: isMuted) { newMuted in
                        player.isMuted = newMuted
                    }
            } else if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(zoomScale)
            } else {
                ProgressView()
                    .tint(.white.opacity(0.6))
                    .scaleEffect(1.2)
            }

            if isDownloadingCloud {
                VStack(spacing: 8) {
                    ProgressView()
                        .tint(.white)
                    Text("iCloud...")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial, in: Capsule())
            }
        }
        .clipped()
        .gesture(
            MagnificationGesture()
                .onChanged { value in
                    guard !item.isVideo, isTopCard else { return }
                    let next = min(max(lastZoomScale * value, 1.0), 4.0)
                    zoomScale = next
                    isZoomed = next > 1.05
                }
                .onEnded { _ in
                    if zoomScale < 1.15 {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            zoomScale = 1.0
                            lastZoomScale = 1.0
                            isZoomed = false
                        }
                    } else {
                        lastZoomScale = zoomScale
                    }
                }
        )
        .onTapGesture(count: 2) {
            guard !item.isVideo, isTopCard else { return }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                if zoomScale > 1.1 {
                    zoomScale = 1.0
                    lastZoomScale = 1.0
                    isZoomed = false
                } else {
                    zoomScale = 2.2
                    lastZoomScale = 2.2
                    isZoomed = true
                }
            }
        }
        .onAppear {
            loadThumbnailOrFullImage()
            if item.isVideo && isTopCard {
                loadVideo()
            }
        }
        .onChange(of: isTopCard) { becameTop in
            if becameTop && item.isVideo && player == nil {
                loadVideo()
            } else if !becameTop {
                player?.pause()
            }
        }
        .onDisappear {
            player?.pause()
            player = nil
            looper = nil
        }
    }

    private func loadThumbnailOrFullImage() {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.isNetworkAccessAllowed = true
        options.progressHandler = { progress, _, _, _ in
            DispatchQueue.main.async {
                self.isDownloadingCloud = progress < 1.0
            }
        }

        let targetSize = CGSize(width: 1100, height: 1500)
        PHImageManager.default().requestImage(
            for: item.asset,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        ) { img, info in
            DispatchQueue.main.async {
                if let img = img {
                    self.image = img
                }
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                if !isDegraded {
                    self.isDownloadingCloud = false
                }
            }
        }
    }

    private func loadVideo() {
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .automatic
        PHImageManager.default().requestAVAsset(forVideo: item.asset, options: options) { avAsset, _, _ in
            guard let avAsset else { return }
            DispatchQueue.main.async {
                let playerItem = AVPlayerItem(asset: avAsset)
                let queuePlayer = AVQueuePlayer(playerItem: playerItem)
                queuePlayer.isMuted = self.isMuted
                let playerLooper = AVPlayerLooper(player: queuePlayer, templateItem: playerItem)
                self.player = queuePlayer
                self.looper = playerLooper
                if self.isTopCard {
                    queuePlayer.play()
                }
            }
        }
    }
}

struct LoopingVideoLayerView: UIViewRepresentable {
    let player: AVQueuePlayer

    func makeUIView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PlayerContainerView, context: Context) {
        uiView.playerLayer.player = player
    }

    final class PlayerContainerView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}

struct SmallAssetThumbnail: View {
    let asset: PHAsset
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.white.opacity(0.08)
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
        .clipped()
        .onAppear {
            let options = PHImageRequestOptions()
            options.deliveryMode = .opportunistic
            options.isNetworkAccessAllowed = true
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: CGSize(width: 240, height: 240),
                contentMode: .aspectFill,
                options: options
            ) { img, _ in
                if let img {
                    DispatchQueue.main.async {
                        self.image = img
                    }
                }
            }
        }
    }
}
