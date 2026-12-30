import SwiftUI

struct TrashSheetView: View {
    @EnvironmentObject var photoManager: PhotoManager
    @Environment(\.dismiss) private var dismiss
    @State private var isDeleting = false

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.05, green: 0.05, blue: 0.08).ignoresSafeArea()

                if photoManager.trashItems.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "trash.slash")
                            .font(.system(size: 46))
                            .foregroundColor(.white.opacity(0.35))
                        Text("Ta corbeille est vide")
                            .font(.title3.weight(.bold))
                            .foregroundColor(.white)
                        Text("Les photos que tu swipes pour supprimer apparaîtront ici avant la suppression finale.")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.6))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)
                    }
                } else {
                    VStack(spacing: 0) {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                HStack {
                                    Image(systemName: "info.circle.fill")
                                        .foregroundColor(.orange)
                                    Text("Appuie sur une photo pour la retirer de la corbeille. Une seule confirmation Apple te sera demandée.")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.75))
                                }
                                .padding(12)
                                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
                                .padding(.horizontal)

                                LazyVGrid(columns: columns, spacing: 8) {
                                    ForEach(photoManager.trashItems) { item in
                                        Button {
                                            withAnimation(.spring()) {
                                                photoManager.restoreFromTrash(item)
                                            }
                                        } label: {
                                            ZStack(alignment: .topTrailing) {
                                                SmallAssetThumbnail(asset: item.asset)
                                                    .frame(height: 118)
                                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                                Image(systemName: "arrow.uturn.backward.circle.fill")
                                                    .font(.system(size: 20))
                                                    .foregroundColor(.white)
                                                    .background(Circle().fill(.black.opacity(0.6)))
                                                    .padding(6)

                                                VStack {
                                                    Spacer()
                                                    HStack {
                                                        Text(ByteFormatterHelper.format(photoManager.fileSize(for: item)))
                                                            .font(.system(size: 10, weight: .bold))
                                                            .foregroundColor(.white)
                                                            .padding(.horizontal, 6)
                                                            .padding(.vertical, 3)
                                                            .background(.black.opacity(0.65), in: Capsule())
                                                        Spacer()
                                                    }
                                                    .padding(6)
                                                }
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal)
                                .padding(.bottom, 20)
                            }
                            .padding(.top, 8)
                        }

                        VStack(spacing: 10) {
                            Button {
                                isDeleting = true
                                Task {
                                    let deleted = await photoManager.emptyTrash()
                                    isDeleting = false
                                    if deleted {
                                        dismiss()
                                    }
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    if isDeleting {
                                        ProgressView().tint(.white)
                                    } else {
                                        Image(systemName: "trash.fill")
                                    }
                                    Text("Supprimer \(photoManager.trashItems.count) élément(s) • \(ByteFormatterHelper.format(photoManager.trashTotalBytes))")
                                        .font(.headline.weight(.bold))
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(
                                    Color(red: 1.0, green: 0.27, blue: 0.23),
                                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                                )
                                .shadow(color: Color(red: 1.0, green: 0.27, blue: 0.23).opacity(0.45), radius: 14, y: 6)
                            }
                            .disabled(isDeleting)

                            Button("Tout restaurer dans la pile") {
                                withAnimation {
                                    photoManager.restoreAllFromTrash()
                                }
                            }
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.white.opacity(0.65))
                            .padding(.top, 2)
                        }
                        .padding()
                        .background(Color(red: 0.08, green: 0.08, blue: 0.12))
                    }
                }
            }
            .navigationTitle("Corbeille (\(photoManager.trashItems.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Fermer") { dismiss() }
                        .foregroundColor(.white)
                }
            }
        }
    }
}

struct FilterSheetView: View {
    @EnvironmentObject var photoManager: PhotoManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Filtres rapides") {
                    filterRow(
                        filter: .all,
                        subtitle: "\(max(0, photoManager.allItems.count - photoManager.totalReviewedCount)) restante(s)"
                    )
                    filterRow(
                        filter: .screenshots,
                        subtitle: "\(photoManager.screenshotsCount) restante(s)"
                    )
                    filterRow(
                        filter: .videos,
                        subtitle: "\(photoManager.videosCount) restante(s)"
                    )
                }

                Section("Trier par mois") {
                    ForEach(photoManager.monthBuckets) { bucket in
                        Button {
                            photoManager.activeFilter = .month(key: bucket.key, title: bucket.title)
                            photoManager.preheatUpcomingAssets()
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(bucket.title)
                                        .font(.headline)
                                        .foregroundColor(.white)
                                    Spacer()
                                    if bucket.remainingCount == 0 {
                                        Label("Terminé", systemImage: "checkmark.circle.fill")
                                            .font(.caption.weight(.bold))
                                            .foregroundColor(Color(red: 0.19, green: 0.82, blue: 0.35))
                                    } else {
                                        Text("\(bucket.remainingCount) restantes")
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(.white.opacity(0.65))
                                    }
                                }
                                ProgressView(value: bucket.progress)
                                    .tint(bucket.remainingCount == 0 ? .green : .blue)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color(red: 0.05, green: 0.05, blue: 0.08))
            .navigationTitle("Choisir un album")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func filterRow(filter: PhotoFilter, subtitle: String) -> some View {
        Button {
            photoManager.activeFilter = filter
            photoManager.preheatUpcomingAssets()
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: filter.iconName)
                    .font(.system(size: 18))
                    .foregroundColor(.blue)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(filter.title)
                        .font(.headline)
                        .foregroundColor(.white)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.6))
                }
                Spacer()
                if photoManager.activeFilter == filter {
                    Image(systemName: "checkmark")
                        .foregroundColor(.green)
                        .fontWeight(.bold)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

struct SettingsSheetView: View {
    @EnvironmentObject var photoManager: PhotoManager
    @Environment(\.dismiss) private var dismiss
    @State private var showResetAlert = false

    var body: some View {
        NavigationStack {
            List {
                Section("Gestes de swipe") {
                    Toggle(isOn: $photoManager.invertSwipe) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Inverser le sens du swipe")
                                .font(.headline)
                            Text(photoManager.invertSwipe
                                 ? "Gauche = Garder (Vert) • Droite = Supprimer (Rouge)"
                                 : "Droite = Garder (Vert) • Gauche = Supprimer (Rouge)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(.green)
                }

                Section("Statistiques") {
                    HStack {
                        Text("Photos dans la bibliothèque")
                        Spacer()
                        Text("\(photoManager.allItems.count)")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Déjà gardées")
                        Spacer()
                        Text("\(photoManager.keptIDs.count)")
                            .foregroundColor(.green)
                    }
                    HStack {
                        Text("Espace total libéré")
                        Spacer()
                        Text(ByteFormatterHelper.format(photoManager.totalFreedBytes))
                            .fontWeight(.bold)
                            .foregroundColor(.orange)
                    }
                }

                Section("Progression") {
                    Button(role: .destructive) {
                        showResetAlert = true
                    } label: {
                        Label("Réinitialiser les photos déjà triées", systemImage: "arrow.counterclockwise")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color(red: 0.05, green: 0.05, blue: 0.08))
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("OK") { dismiss() }
                }
            }
            .alert("Réinitialiser le tri ?", isPresented: $showResetAlert) {
                Button("Annuler", role: .cancel) {}
                Button("Réinitialiser", role: .destructive) {
                    photoManager.resetReviewedProgress()
                }
            } message: {
                Text("Toutes les photos déjà marquées comme « Gardées » réapparaîtront dans la pile. Aucune photo ne sera supprimée.")
            }
        }
    }
}
