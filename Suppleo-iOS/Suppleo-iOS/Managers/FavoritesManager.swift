import Foundation
import Combine

/// Manager to store user's favorite products locally using UserDefaults.
/// We store a lightweight `FavoriteProduct` (Codable) to avoid requiring full
/// `Supplement` to be Encodable.
final class FavoritesManager: ObservableObject {
    static let shared = FavoritesManager()

    @Published private(set) var favoriteProducts: [FavoriteProduct] = []

    private let storageKey = "favorite_products_v1"
    private let userDefaults = UserDefaults.standard

    private init() {
        loadFromDefaults()
    }

    // Lightweight Codable representation stored in UserDefaults
    struct FavoriteProduct: Codable, Identifiable, Hashable {
        // Use apiId if available, otherwise barcode, otherwise fallback to UUID string
        let id: String
        let apiId: String?
        let barcode: String?
        let name: String
        let brand: String?
        let imageUrl: String?

        init(fromSupplement s: Supplement) {
            self.apiId = s.apiId
            self.barcode = s.barcode
            self.name = s.name
            self.brand = s.brand
            self.imageUrl = s.imageUrl
            if let aid = s.apiId, !aid.isEmpty {
                self.id = aid
            } else if let bc = s.barcode, !bc.isEmpty {
                self.id = bc
            } else {
                self.id = UUID().uuidString
            }
        }

        func toSupplement() -> Supplement {
            return Supplement(apiId: apiId,
                              barcode: barcode,
                              name: name,
                              brand: brand,
                              category: nil,
                              description: nil,
                              ingredients: [],
                              nutritionFacts: nil,
                              healthScore: 0,
                              averageRating: nil,
                              reviewCount: nil,
                              imageUrl: imageUrl,
                              createdAt: nil,
                              updatedAt: nil)
        }
    }

    // MARK: - Persistence

    private func loadFromDefaults() {
        guard let data = userDefaults.data(forKey: storageKey) else { return }
        do {
            let decoded = try JSONDecoder().decode([FavoriteProduct].self, from: data)
            self.favoriteProducts = decoded
        } catch {
            print("[FavoritesManager] failed to decode favorites: \(error)")
            self.favoriteProducts = []
        }
    }

    private func saveToDefaults() {
        do {
            let data = try JSONEncoder().encode(self.favoriteProducts)
            userDefaults.set(data, forKey: storageKey)
        } catch {
            print("[FavoritesManager] failed to encode favorites: \(error)")
        }
    }

    // MARK: - Public API

    /// Toggle favorite status for a product. If present, remove it; otherwise add it.
    func toggleFavorite(product: Supplement) {
        let fav = FavoriteProduct(fromSupplement: product)
        if let idx = favoriteProducts.firstIndex(where: { $0.id == fav.id }) {
            favoriteProducts.remove(at: idx)
        } else {
            favoriteProducts.append(fav)
        }
        saveToDefaults()
    }

    /// Returns true if product is favorited (matching by apiId or barcode or id fallback)
    func isFavorite(_ product: Supplement) -> Bool {
        if let aid = product.apiId, !aid.isEmpty {
            return favoriteProducts.contains(where: { $0.apiId == aid })
        }
        if let bc = product.barcode, !bc.isEmpty {
            return favoriteProducts.contains(where: { $0.barcode == bc })
        }
        // fallback: compare by name + brand
        return favoriteProducts.contains(where: { $0.name == product.name && $0.brand == product.brand })
    }

    /// Returns favorites as `Supplement` instances (lightweight placeholders). Use `ProductDetailView`'s
    /// existing logic to fetch full details if needed.
    func getFavorites() -> [Supplement] {
        return favoriteProducts.map { $0.toSupplement() }
    }

    /// Remove favorites at given offsets and persist change
    func removeFavorites(atOffsets offsets: IndexSet) {
        favoriteProducts.remove(atOffsets: offsets)
        saveToDefaults()
    }
}
