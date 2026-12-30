import Foundation
import Photos
import SwiftUI
import UIKit

@MainActor
final class PhotoManager: ObservableObject {
    @Published var authorizationStatus: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published var isLoading: Bool = false
    @Published var allItems: [PhotoItem] = []
    @Published var activeFilter: PhotoFilter = .all
    @Published var keptIDs: Set<String> = []
    @Published var trashIDs: [String] = []
    @Published var history: [SwipeHistoryEntry] = []
    @Published var invertSwipe: Bool = false {
        didSet { UserDefaults.standard.set(invertSwipe, forKey: Keys.invertSwipe) }
    }
    @Published var totalFreedBytes: Int64 = 0 {
        didSet { UserDefaults.standard.set(totalFreedBytes, forKey: Keys.totalFreedBytes) }
    }
    @Published var lastDeletionMessage: String?

    private var sizeCache: [String: Int64] = [:]
    let imageManager = PHCachingImageManager()

    private enum Keys {
        static let keptIDs = "swipeclean_kept_ids_v1"
        static let trashIDs = "swipeclean_trash_ids_v1"
        static let invertSwipe = "swipeclean_invert_swipe_v1"
        static let totalFreedBytes = "swipeclean_total_freed_bytes_v1"
    }

    init() {
        loadPersistedState()
        authorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if authorizationStatus == .authorized || authorizationStatus == .limited {
            loadLibrary()
        }
    }

    private func loadPersistedState() {
        if let savedKept = UserDefaults.standard.array(forKey: Keys.keptIDs) as? [String] {
            keptIDs = Set(savedKept)
        }
        if let savedTrash = UserDefaults.standard.array(forKey: Keys.trashIDs) as? [String] {
            trashIDs = savedTrash
        }
        invertSwipe = UserDefaults.standard.bool(forKey: Keys.invertSwipe)
        if let savedBytes = UserDefaults.standard.object(forKey: Keys.totalFreedBytes) as? Int64 {
            totalFreedBytes = savedBytes
        } else {
            totalFreedBytes = Int64(UserDefaults.standard.integer(forKey: Keys.totalFreedBytes))
        }
    }

    private func persistLists() {
        UserDefaults.standard.set(Array(keptIDs), forKey: Keys.keptIDs)
        UserDefaults.standard.set(trashIDs, forKey: Keys.trashIDs)
    }

    func requestPermission() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] status in
            Task { @MainActor in
                guard let self else { return }
                self.authorizationStatus = status
                if status == .authorized || status == .limited {
                    self.loadLibrary()
                }
            }
        }
    }

    func loadLibrary() {
        isLoading = true
        Task.detached(priority: .userInitiated) {
            let options = PHFetchOptions()
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            let result = PHAsset.fetchAssets(with: options)

            var items: [PhotoItem] = []
            items.reserveCapacity(result.count)
            result.enumerateObjects { asset, _, _ in
                if asset.mediaType == .image || asset.mediaType == .video {
                    items.append(PhotoItem(asset: asset))
                }
            }

            await MainActor.run { [weak self] in
                guard let self else { return }
                self.allItems = items
                let existingSet = Set(items.map { $0.id })
                self.trashIDs = self.trashIDs.filter { existingSet.contains($0) }
                self.keptIDs = self.keptIDs.intersection(existingSet)
                self.persistLists()
                self.isLoading = false
                self.preheatUpcomingAssets()
            }
        }
    }

    var filteredDeck: [PhotoItem] {
        let trashSet = Set(trashIDs)
        return allItems.filter { item in
            guard !keptIDs.contains(item.id), !trashSet.contains(item.id) else {
                return false
            }
            switch activeFilter {
            case .all:
                return true
            case .screenshots:
                return item.isScreenshot
            case .videos:
                return item.isVideo
            case .month(let key, _):
                return item.monthKey == key
            }
        }
    }

    var trashItems: [PhotoItem] {
        let map = Dictionary(uniqueKeysWithValues: allItems.map { ($0.id, $0) })
        return trashIDs.compactMap { map[$0] }
    }

    var trashTotalBytes: Int64 {
        trashItems.reduce(0) { $0 + fileSize(for: $1) }
    }

    var screenshotsCount: Int {
        let trashSet = Set(trashIDs)
        return allItems.filter { $0.isScreenshot && !keptIDs.contains($0.id) && !trashSet.contains($0.id) }.count
    }

    var videosCount: Int {
        let trashSet = Set(trashIDs)
        return allItems.filter { $0.isVideo && !keptIDs.contains($0.id) && !trashSet.contains($0.id) }.count
    }

    var totalReviewedCount: Int {
        keptIDs.count + trashIDs.count
    }

    var monthBuckets: [MonthBucket] {
        var grouped: [String: (title: String, total: Int, reviewed: Int)] = [:]
        let trashSet = Set(trashIDs)
        for item in allItems {
            let isReviewed = keptIDs.contains(item.id) || trashSet.contains(item.id)
            if var entry = grouped[item.monthKey] {
                entry.total += 1
                if isReviewed { entry.reviewed += 1 }
                grouped[item.monthKey] = entry
            } else {
                grouped[item.monthKey] = (item.monthTitle, 1, isReviewed ? 1 : 0)
            }
        }
        return grouped
            .map { MonthBucket(key: $0.key, title: $0.value.title, totalCount: $0.value.total, reviewedCount: $0.value.reviewed) }
            .sorted { $0.key > $1.key }
    }

    func fileSize(for item: PhotoItem) -> Int64 {
        if let cached = sizeCache[item.id] {
            return cached
        }
        let resources = PHAssetResource.assetResources(for: item.asset)
        var total: Int64 = 0
        for resource in resources {
            if let size = resource.value(forKey: "fileSize") as? Int64 {
                total += size
            } else if let unsigned = resource.value(forKey: "fileSize") as? CLong {
                total += Int64(unsigned)
            }
        }
        if total > 0 {
            sizeCache[item.id] = total
        }
        return total
    }

    func performSwipe(_ action: SwipeActionType, on item: PhotoItem) {
        switch action {
        case .keep:
            keptIDs.insert(item.id)
        case .trash:
            if !trashIDs.contains(item.id) {
                trashIDs.insert(item.id, at: 0)
            }
            _ = fileSize(for: item)
        }
        history.append(SwipeHistoryEntry(item: item, action: action))
        if history.count > 40 {
            history.removeFirst()
        }
        persistLists()
        preheatUpcomingAssets()
    }

    func undoLastAction() {
        guard let last = history.popLast() else { return }
        switch last.action {
        case .keep:
            keptIDs.remove(last.item.id)
        case .trash:
            trashIDs.removeAll { $0 == last.item.id }
        }
        persistLists()
    }

    func restoreFromTrash(_ item: PhotoItem) {
        trashIDs.removeAll { $0 == item.id }
        history.removeAll { $0.item.id == item.id && $0.action == .trash }
        persistLists()
    }

    func restoreAllFromTrash() {
        trashIDs.removeAll()
        history.removeAll { $0.action == .trash }
        persistLists()
    }

    func toggleFavorite(for item: PhotoItem) {
        let newFav = !item.isFavorite
        Task {
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    let request = PHAssetChangeRequest(for: item.asset)
                    request.isFavorite = newFav
                }
                if let idx = allItems.firstIndex(where: { $0.id == item.id }) {
                    allItems[idx].isFavorite = newFav
                }
            } catch {
                print("Erreur favori: \(error.localizedDescription)")
            }
        }
    }

    func emptyTrash() async -> Bool {
        let itemsToDelete = trashItems
        guard !itemsToDelete.isEmpty else { return false }

        let bytesToFree = itemsToDelete.reduce(Int64(0)) { $0 + fileSize(for: $1) }
        let assets = itemsToDelete.map { $0.asset }
        let deletedIDs = Set(itemsToDelete.map { $0.id })

        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            }
            allItems.removeAll { deletedIDs.contains($0.id) }
            trashIDs.removeAll { deletedIDs.contains($0) }
            history.removeAll { deletedIDs.contains($0.item.id) }
            totalFreedBytes += bytesToFree
            persistLists()
            lastDeletionMessage = "\(itemsToDelete.count) élément(s) supprimé(s) (\(ByteFormatterHelper.format(bytesToFree)))"
            return true
        } catch {
            return false
        }
    }

    func resetReviewedProgress() {
        keptIDs.removeAll()
        history.removeAll()
        persistLists()
        preheatUpcomingAssets()
    }

    func preheatUpcomingAssets() {
        let upcoming = Array(filteredDeck.prefix(5)).map { $0.asset }
        guard !upcoming.isEmpty else { return }
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.isNetworkAccessAllowed = true
        let targetSize = CGSize(width: 900, height: 1200)
        imageManager.startCachingImages(for: upcoming, targetSize: targetSize, contentMode: .aspectFill, options: options)
    }

    func actionForDirection(isRight: Bool) -> SwipeActionType {
        if invertSwipe {
            return isRight ? .trash : .keep
        } else {
            return isRight ? .keep : .trash
        }
    }
}
