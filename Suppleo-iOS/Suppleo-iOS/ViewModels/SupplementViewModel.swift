//
//  SupplementViewModel.swift
//  Suppleo-iOS
//
//  Created by Ali Can Köse on 1.10.2025.
//

import Foundation

@MainActor
class SupplementViewModel: ObservableObject {
    @Published var supplements: [Supplement] = []
    @Published var searchText: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String? = nil

    // New: reviews for selected product
    @Published var reviews: [Review] = []
    @Published var isSubmittingReview: Bool = false

    init() {
        // start empty; will search when user types
    }

    // Perform a search using the API service. If name is empty, clear results.
    func searchProducts(name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            self.supplements = []
            self.errorMessage = nil
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            let results = try await APIService.shared.searchProducts(name: trimmed)
            self.supplements = results
        } catch let apiError as APIError {
            switch apiError {
            case .httpError(let code):
                self.errorMessage = "Sunucu hatası (\(code))."
            case .decodingError(_):
                self.errorMessage = "Veri çözümlenirken hata oluştu."
            case .invalidURL:
                self.errorMessage = "Geçersiz URL."
            case .noData:
                self.errorMessage = "Sunucudan veri alınamadı."
            case .unknown(let err):
                self.errorMessage = "Bilinmeyen hata: \(err.localizedDescription)"
            }
            self.supplements = []
        } catch {
            self.errorMessage = error.localizedDescription
            self.supplements = []
        }

        isLoading = false
    }

    // Helper to fetch single product by barcode
    func fetchProduct(byBarcode barcode: String) async throws -> Supplement {
        return try await APIService.shared.fetchProduct(barcode: barcode)
    }

    // New: load reviews for a product id
    func loadReviews(productId: String) async {
        self.errorMessage = nil
        #if DEBUG
        print("[SupplementViewModel] loadReviews called for productId: \(productId)")
        #endif
        do {
            let list = try await APIService.shared.fetchReviews(productId: productId)
            #if DEBUG
            print("[SupplementViewModel] ✅ Loaded \(list.count) reviews")
            for (idx, review) in list.enumerated() {
                print("  [\(idx)] rating=\(review.rating), comment=\(review.comment ?? "(nil)")")
            }
            #endif
            self.reviews = list
        } catch let apiError as APIError {
            #if DEBUG
            print("[SupplementViewModel] ❌ loadReviews error: \(apiError)")
            #endif
            switch apiError {
            case .httpError(let code):
                self.errorMessage = "Yorumlar yüklenemedi (\(code))."
            case .decodingError(_):
                self.errorMessage = "Yorumlar çözümlenirken hata oluştu."
            case .invalidURL:
                self.errorMessage = "Geçersiz URL."
            case .noData:
                self.errorMessage = "Sunucudan yorum alınamadı."
            case .unknown(let err):
                self.errorMessage = "Bilinmeyen hata: \(err.localizedDescription)"
            }
        } catch {
            #if DEBUG
            print("[SupplementViewModel] ❌ loadReviews unexpected error: \(error)")
            #endif
            self.errorMessage = error.localizedDescription
        }
    }

    // New: submit a review then reload reviews
    func addReview(productId: String, userId: String = "test-user", rating: Int, comment: String) async {
        self.isSubmittingReview = true
        self.errorMessage = nil
        do {
            try await APIService.shared.submitReview(productId: productId, userId: userId, rating: rating, comment: comment)
            // reload reviews after successful post
            await loadReviews(productId: productId)
        } catch let apiError as APIError {
            switch apiError {
            case .httpError(let code):
                self.errorMessage = "Yorum gönderilemedi (\(code))."
            case .decodingError(_):
                self.errorMessage = "Sunucu yanıtı çözümlenemedi."
            case .invalidURL:
                self.errorMessage = "Geçersiz URL."
            case .noData:
                self.errorMessage = "Sunucu yanıtı alınamadı."
            case .unknown(let err):
                self.errorMessage = "Bilinmeyen hata: \(err.localizedDescription)"
            }
        } catch {
            self.errorMessage = error.localizedDescription
        }
        self.isSubmittingReview = false
    }

    // Existing client-side filter (kept for local filtering if needed)
    func searchSupplements() -> [Supplement] {
        if searchText.isEmpty {
            return supplements
        } else {
            return supplements.filter { supplement in
                let brand = supplement.brand ?? ""
                return supplement.name.localizedCaseInsensitiveContains(searchText) ||
                    brand.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
}
