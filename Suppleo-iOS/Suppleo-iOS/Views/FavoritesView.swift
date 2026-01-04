import SwiftUI

struct FavoritesView: View {
    @ObservedObject private var favorites = FavoritesManager.shared

    var body: some View {
        NavigationView {
            contentView()
                .navigationTitle("Favoriler")
        }
    }

    // MARK: - Subviews to reduce compiler type-check complexity
    private func contentView() -> some View {
        Group {
            if favorites.favoriteProducts.isEmpty {
                emptyStateView()
            } else {
                listView()
            }
        }
    }

    private func emptyStateView() -> some View {
        VStack(spacing: 12) {
            Image(systemName: "heart")
                .font(.system(size: 36))
                .foregroundColor(.secondary)
            Text("Henüz favori ürününüz yok")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func listView() -> some View {
        List {
            ForEach(favorites.favoriteProducts) { fav in
                NavigationLink(destination: ProductDetailView(supplement: fav.toSupplement()).environmentObject(SupplementViewModel())) {
                    rowView(for: fav)
                }
            }
            .onDelete { offsets in
                FavoritesManager.shared.removeFavorites(atOffsets: offsets)
            }
        }
        .listStyle(.insetGrouped)
    }

    private func rowView(for fav: FavoritesManager.FavoriteProduct) -> some View {
        HStack(spacing: 12) {
            if let urlString = fav.imageUrl, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .empty:
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(.systemGray5))
                            .frame(width: 60, height: 60)
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(width: 60, height: 60)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    case .failure(_):
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(.systemGray5))
                            .frame(width: 60, height: 60)
                            .overlay(Image(systemName: "pills.fill").foregroundColor(.blue))
                    @unknown default:
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(.systemGray5))
                            .frame(width: 60, height: 60)
                    }
                }
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray5))
                    .frame(width: 60, height: 60)
                    .overlay(Image(systemName: "pills.fill").foregroundColor(.blue))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(fav.name)
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                if let brand = fav.brand {
                    Text(brand)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Spacer()

            Button(action: {
                // toggle favorite to remove
                let sup = fav.toSupplement()
                FavoritesManager.shared.toggleFavorite(product: sup)
            }) {
                Image(systemName: "heart.fill")
                    .foregroundColor(.red)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.vertical, 8)
    }
}

#Preview {
    FavoritesView()
}
