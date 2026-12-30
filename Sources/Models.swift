import Foundation
import Photos

struct PhotoItem: Identifiable, Equatable {
    let id: String
    let asset: PHAsset
    let creationDate: Date?
    let mediaType: PHAssetMediaType
    let duration: TimeInterval
    let isScreenshot: Bool
    var isFavorite: Bool
    let monthKey: String
    let monthTitle: String

    private static let displayDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.dateFormat = "d MMM yyyy • HH:mm"
        return f
    }()

    private static let monthKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        return f
    }()

    private static let monthTitleFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.dateFormat = "MMMM yyyy"
        return f
    }()

    var isVideo: Bool {
        mediaType == .video
    }

    init(asset: PHAsset) {
        self.id = asset.localIdentifier
        self.asset = asset
        self.creationDate = asset.creationDate
        self.mediaType = asset.mediaType
        self.duration = asset.duration
        self.isScreenshot = asset.mediaSubtypes.contains(.photoScreenshot)
        self.isFavorite = asset.isFavorite

        if let date = asset.creationDate {
            self.monthKey = Self.monthKeyFormatter.string(from: date)
            self.monthTitle = Self.monthTitleFormatter.string(from: date).capitalized
        } else {
            self.monthKey = "0000-00"
            self.monthTitle = "Sans date"
        }
    }

    static func == (lhs: PhotoItem, rhs: PhotoItem) -> Bool {
        lhs.id == rhs.id && lhs.isFavorite == rhs.isFavorite
    }

    var formattedDuration: String {
        let totalSeconds = Int(duration.rounded())
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    var formattedDate: String {
        guard let date = creationDate else { return "Date inconnue" }
        return Self.displayDateFormatter.string(from: date).capitalized
    }
}

enum PhotoFilter: Equatable, Hashable {
    case all
    case screenshots
    case videos
    case month(key: String, title: String)

    var title: String {
        switch self {
        case .all:
            return "Toutes les photos"
        case .screenshots:
            return "Captures d'écran"
        case .videos:
            return "Vidéos"
        case .month(_, let title):
            return title
        }
    }

    var shortTitle: String {
        switch self {
        case .all:
            return "Tout"
        case .screenshots:
            return "Captures"
        case .videos:
            return "Vidéos"
        case .month(_, let title):
            return title
        }
    }

    var iconName: String {
        switch self {
        case .all: return "photo.on.rectangle.angled"
        case .screenshots: return "camera.viewfinder"
        case .videos: return "video.fill"
        case .month: return "calendar"
        }
    }
}

struct MonthBucket: Identifiable, Equatable {
    let key: String
    let title: String
    let totalCount: Int
    let reviewedCount: Int

    var id: String { key }
    var remainingCount: Int { max(0, totalCount - reviewedCount) }
    var progress: Double {
        guard totalCount > 0 else { return 1.0 }
        return Double(reviewedCount) / Double(totalCount)
    }
}

enum SwipeActionType {
    case keep
    case trash
}

struct SwipeHistoryEntry {
    let item: PhotoItem
    let action: SwipeActionType
}

enum ByteFormatterHelper {
    private static let formatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.allowedUnits = [.useMB, .useGB, .useKB]
        f.countStyle = .file
        f.includesUnit = true
        return f
    }()

    static func format(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 Mo" }
        return formatter.string(fromByteCount: bytes)
    }
}
