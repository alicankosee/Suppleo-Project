//
//  ProductDetailView.swift
//  Suppleo-iOS
//
//  Created by Ali Can Köse on 1.10.2025.
//

import SwiftUI

// New small view to simplify the AsyncImage expression and reduce compiler type-checking complexity
struct ProductImageView: View {
    let imageUrl: String?
    var body: some View {
        Group {
            if let imageUrl = imageUrl, let url = URL(string: imageUrl) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .empty:
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color(.systemGray5))
                            .frame(width: 140, height: 140)
                            .overlay(ProgressView())
                            .shadow(color: .blue.opacity(0.15), radius: 6, x: 0, y: 3)
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(width: 140, height: 140)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .shadow(color: .blue.opacity(0.15), radius: 6, x: 0, y: 3)
                    case .failure(_):
                        // fallback to pill icon
                        RoundedRectangle(cornerRadius: 16)
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.blue.opacity(0.1), Color.blue.opacity(0.05)]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 120, height: 120)
                            .overlay(
                                Image(systemName: "pills.fill")
                                    .font(.system(size: 48))
                                    .foregroundColor(.blue)
                            )
                            .shadow(color: .blue.opacity(0.2), radius: 8, x: 0, y: 4)
                    @unknown default:
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color(.systemGray5))
                            .frame(width: 120, height: 120)
                    }
                }
            } else {
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [Color.blue.opacity(0.1), Color.blue.opacity(0.05)]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 120, height: 120)
                    .overlay(
                        Image(systemName: "pills.fill")
                            .font(.system(size: 48))
                            .foregroundColor(.blue)
                    )
                    .shadow(color: .blue.opacity(0.2), radius: 8, x: 0, y: 4)
            }
        }
    }
}

struct ProductDetailView: View {
    let supplement: Supplement
    @EnvironmentObject var viewModel: SupplementViewModel
    @ObservedObject private var favorites = FavoritesManager.shared

    // If the list provides a lightweight supplement, we fetch the detailed one by barcode
    @State private var loadedSupplement: Supplement? = nil
    @State private var isLoadingFull: Bool = false
    @State private var loadError: String? = nil

    // New: UI state for adding a review
    @State private var showingAddReviewSheet: Bool = false
    @State private var newReviewRating: Int = 0
    @State private var newReviewComment: String = ""

    // computed displayed supplement (prefer loaded full data)
    private var displayedSupplement: Supplement {
        return loadedSupplement ?? supplement
    }

    // safe health value (avoid NaN causing CoreGraphics warnings)
    private var healthValue: Double {
        let v = displayedSupplement.healthScore
        return v.isFinite ? min(max(v, 0), 100) : 0
    }

    // helper to fetch full product by barcode (reusable)
    private func fetchFullProduct(by barcode: String) {
        guard !barcode.isEmpty else { return }
        self.isLoadingFull = true
        self.loadError = nil
        Task {
            do {
                let fetched = try await APIService.shared.fetchProduct(barcode: barcode)
                await MainActor.run {
                    self.loadedSupplement = fetched
                    self.isLoadingFull = false
                    print("[ProductDetailView] fetchFullProduct succeeded -> imageUrl: \(fetched.imageUrl ?? "(none)"), ingredients: \(fetched.ingredients.count), nutritionFactsPresent: \(fetched.nutritionFacts != nil)")
                }

                // After we fetched full product, load reviews using apiId if available, otherwise barcode
                let productId = fetched.apiId ?? fetched.barcode
                if let pid = productId {
                    await viewModel.loadReviews(productId: pid)
                }
            } catch {
                await MainActor.run {
                    self.loadError = "Detaylar yüklenemedi"
                    self.isLoadingFull = false
                    print("[ProductDetailView] fetchFullProduct failed: \(error)")
                }
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Product Header
                VStack(spacing: 16) {
                    // Product Image (AsyncImage using supplement.imageUrl)
                    ProductImageView(imageUrl: displayedSupplement.imageUrl)

                    VStack(spacing: 8) {
                        Text(displayedSupplement.name)
                            .font(.title2)
                            .fontWeight(.bold)
                            .multilineTextAlignment(.center)
                            .foregroundColor(.primary)

                        if let brand = displayedSupplement.brand {
                            Text(brand)
                                .font(.title3)
                                .foregroundColor(.blue)
                                .fontWeight(.medium)
                        }
                    }
                }
                
                // Health Score Card
                VStack(spacing: 16) {
                    HStack {
                        Image(systemName: "heart.fill")
                            .foregroundColor(healthScoreColor)
                            .font(.title2)
                        
                        Text("Sağlık Skoru")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Spacer()
                    }
                    
                    VStack(spacing: 12) {
                        Text("\(Int(displayedSupplement.healthScore))/100")
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .foregroundColor(healthScoreColor)
                        
                        Text(healthScoreDescription)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    
                    // Progress Bar
                    ProgressView(value: healthValue, total: 100)
                        .progressViewStyle(LinearProgressViewStyle(tint: healthScoreColor))
                        .scaleEffect(x: 1, y: 2, anchor: .center)
                        .cornerRadius(4)
                }
                .padding(20)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color(.systemGray6))
                        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
                )
                // show small loader or error when fetching full product
                if isLoadingFull {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Detaylar yükleniyor...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal)
                }
                if let loadError = loadError {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.yellow)
                        Text(loadError)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal)
                }
                
                // Info Card
                VStack(spacing: 16) {
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.blue)
                            .font(.title3)
                        
                        Text("Ürün Bilgileri")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Spacer()
                    }
                    
                    VStack(spacing: 12) {
                        InfoRow(icon: "tag.fill", title: "Ürün Adı", value: displayedSupplement.name)
                        InfoRow(icon: "building.2.fill", title: "Marka", value: displayedSupplement.brand ?? "-")
                        InfoRow(icon: "heart.fill", title: "Sağlık Skoru", value: "\(Int(displayedSupplement.healthScore))/100", valueColor: healthScoreColor)
                    }
                }
                .padding(20)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color(.systemBackground))
                        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
                )

                // Ingredients Card
                if !displayedSupplement.ingredients.isEmpty {
                    VStack(spacing: 12) {
                        HStack {
                            Image(systemName: "list.bullet")
                                .foregroundColor(.blue)
                                .font(.title3)
                            Text("İçindekiler")
                                .font(.headline)
                                .fontWeight(.semibold)
                            Spacer()
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(displayedSupplement.ingredients.indices, id: \.self) { idx in
                                let ing = displayedSupplement.ingredients[idx]
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(ing.name)
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.primary)

                                    HStack(spacing: 10) {
                                        if let perc = ing.percentage, perc > 0 {
                                            Text(String(format: "%g%%", perc))
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        } else if let amount = ing.amount {
                                            let unit = ing.unit ?? ""
                                            Text("\(amount.clean) \(unit)")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }

                                        if let desc = ing.description, !desc.isEmpty {
                                            Text(desc)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(20)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color(.systemBackground))
                            .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
                    )
                }

                // Nutrition Facts Card
                if let nf = displayedSupplement.nutritionFacts {
                    VStack(spacing: 12) {
                        HStack {
                            Image(systemName: "leaf.fill")
                                .foregroundColor(.green)
                                .font(.title3)
                            Text("Besin Değerleri")
                                .font(.headline)
                                .fontWeight(.semibold)
                            Spacer()
                        }

                        VStack(spacing: 8) {
                            if let serving = nf.servingSize, !serving.isEmpty {
                                InfoRow(icon: "scalemass", title: "Porsiyon", value: serving)
                            }
                            if let cal = nf.calories {
                                InfoRow(icon: "flame.fill", title: "Kalori", value: "\(Int(cal)) kcal")
                            }
                            if let m = nf.macronutrients {
                                if let p = m.protein {
                                    InfoRow(icon: "bolt.fill", title: "Protein", value: "\(p.clean) g")
                                }
                                if let c = m.carbohydrate {
                                    InfoRow(icon: "drop.fill", title: "Karbonhidrat", value: "\(c.clean) g")
                                }
                                if let f = m.fat {
                                    InfoRow(icon: "circle.fill", title: "Yağ", value: "\(f.clean) g")
                                }
                                if let fi = m.fiber {
                                    InfoRow(icon: "leaf", title: "Lif", value: "\(fi.clean) g")
                                }
                                if let s = m.sugar {
                                    InfoRow(icon: "cube.box.fill", title: "Şeker", value: "\(s.clean) g")
                                }
                            }
                        }
                    }
                    .padding(20)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color(.systemBackground))
                            .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
                    )
                }

                // Missing details notice + reload button
                if (displayedSupplement.nutritionFacts == nil || displayedSupplement.imageUrl == nil) {
                    HStack {
                        Text("Detaylar eksik")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        if isLoadingFull {
                            ProgressView()
                                .scaleEffect(0.7)
                        } else {
                            Button(action: {
                                if let barcode = displayedSupplement.barcode ?? supplement.barcode {
                                    fetchFullProduct(by: barcode)
                                }
                            }) {
                                Text("Yeniden Yükle")
                                    .font(.caption)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(.horizontal)
                }

                // Reviews Section
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "bubble.left.and.bubble.right.fill")
                            .foregroundColor(.purple)
                            .font(.title3)
                        Text("Değerlendirmeler")
                            .font(.headline)
                            .fontWeight(.semibold)
                        Spacer()
                    }

                    if viewModel.reviews.isEmpty {
                        // Modern empty state: single prominent CTA centered
                        VStack(spacing: 10) {
                            Image(systemName: "bubble.left.and.bubble.right")
                                .font(.system(size: 36))
                                .foregroundColor(.purple)

                            Text("Henüz yorum yok.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)

                            Text("İlk yorumu siz yazın ve diğer kullanıcılara yardımcı olun.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 12)

                            Button(action: { showingAddReviewSheet = true }) {
                                Text("Yorum Yap")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                            .padding(.horizontal, 36)
                        }
                        .padding(.top, 8)
                    } else {
                        VStack(spacing: 8) {
                            ForEach(viewModel.reviews) { review in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 8) {
                                        HStack(spacing: 2) {
                                            ForEach(1...5, id: \.self) { i in
                                                Image(systemName: i <= review.rating ? "star.fill" : "star")
                                                    .foregroundColor(i <= review.rating ? .yellow : .gray)
                                            }
                                        }

                                        Spacer()

                                        if let date = review.createdDate {
                                            Text(date, style: .date)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }

                                    if let text = review.comment, !text.isEmpty {
                                        Text(text)
                                            .font(.body)
                                            .foregroundColor(.primary)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .multilineTextAlignment(.leading)
                                            .lineLimit(nil)
                                            .padding(.top, 4)
                                    } else {
                                        Text("(Yorum yok)")
                                            .font(.body)
                                            .foregroundColor(.secondary)
                                            .padding(.top, 4)
                                    }
                                }
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemBackground)))
                                .shadow(color: .black.opacity(0.03), radius: 2, x: 0, y: 1)
                            }

                            // single CTA for non-empty list
                            HStack {
                                Spacer()
                                Button(action: { showingAddReviewSheet = true }) {
                                    Text("Yorum Yap")
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                    }
                 }
                 .padding(20)
                 .background(
                     RoundedRectangle(cornerRadius: 16)
                         .fill(Color(.systemBackground))
                         .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
                 )

                Spacer(minLength: 20)
             }
             .padding()
         }
         .background(Color(.systemGroupedBackground))
         .navigationTitle("Ürün Detayı")
         .navigationBarTitleDisplayMode(.inline)
         .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: {
                    favorites.toggleFavorite(product: displayedSupplement)
                }) {
                    Image(systemName: favorites.isFavorite(displayedSupplement) ? "heart.fill" : "heart")
                        .foregroundColor(favorites.isFavorite(displayedSupplement) ? .red : .primary)
                }
            }
         }
         .onAppear {
            // Debug prints for initial (possibly lightweight) supplement
            print("[ProductDetailView] 🔍 onAppear - Initial supplement:")
            print("  - name: \(supplement.name)")
            print("  - healthScore: \(supplement.healthScore)")
            print("  - imageUrl: \(supplement.imageUrl ?? "(none)")")
            print("  - ingredients count: \(supplement.ingredients.count)")
            print("  - barcode: \(supplement.barcode ?? "(none)")")
            
            print("[ProductDetailView] 🔍 displayedSupplement (current):")
            print("  - healthScore: \(displayedSupplement.healthScore)")
            print("  - loadedSupplement is nil: \(loadedSupplement == nil)")

            // If the provided supplement lacks details, try fetching full product by barcode
            guard (supplement.ingredients.isEmpty || supplement.nutritionFacts == nil || supplement.imageUrl == nil), let barcode = supplement.barcode, !barcode.isEmpty else {
                print("[ProductDetailView] ℹ️ Skipping fetch - supplement has sufficient data or no barcode")

                // Still load reviews for this product if apiId or barcode is present
                Task {
                    if let pid = loadedSupplement?.apiId ?? supplement.apiId {
                        await viewModel.loadReviews(productId: pid)
                    } else if let barcode = supplement.barcode {
                        // Some backends might accept barcode as id for reviews
                        await viewModel.loadReviews(productId: barcode)
                    }
                }

                return
            }

            // Use centralized fetch method
            print("[ProductDetailView] 🌐 Fetching full product by barcode: \(barcode)")
            self.fetchFullProduct(by: barcode)
         }
         // Sheet for adding review — modernized
         .sheet(isPresented: $showingAddReviewSheet) {
             NavigationView {
                 VStack(spacing: 16) {
                     // header
                     HStack {
                         Text("Yorum Yap")
                             .font(.headline)
                         Spacer()
                         Button(action: { showingAddReviewSheet = false }) {
                             Image(systemName: "xmark")
                                 .foregroundColor(.secondary)
                         }
                     }

                     // Rating selector (default 0 — no stars selected)
                     HStack(spacing: 12) {
                         ForEach(1...5, id: \.self) { i in
                             Button(action: { newReviewRating = i }) {
                                 Image(systemName: i <= newReviewRating ? "star.fill" : "star")
                                     .resizable()
                                     .frame(width: 32, height: 32)
                                     .foregroundColor(i <= newReviewRating ? .yellow : .gray)
                                     .padding(6)
                                     .background(Circle().fill(Color(.systemGray6)))
                             }
                             .buttonStyle(PlainButtonStyle())
                         }
                     }

                     // Comment editor with placeholder
                     ZStack(alignment: .topLeading) {
                         if newReviewComment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                             Text("Yorumunuzu yazın...")
                                 .foregroundColor(.secondary)
                                 .padding(8)
                         }
                         TextEditor(text: $newReviewComment)
                             .frame(minHeight: 120, maxHeight: 200)
                             .padding(4)
                             .background(RoundedRectangle(cornerRadius: 8).fill(Color(.systemGray6)))
                     }

                     Spacer()

                     // primary action
                     VStack(spacing: 8) {
                         Button(action: {
                             // submit
                             Task {
                                 let pid = loadedSupplement?.apiId ?? supplement.apiId ?? supplement.barcode ?? ""
                                 await viewModel.addReview(productId: pid, rating: newReviewRating, comment: newReviewComment)
                                 // reset
                                 newReviewRating = 0
                                 newReviewComment = ""
                                 showingAddReviewSheet = false
                             }
                         }) {
                             if viewModel.isSubmittingReview {
                                 ProgressView()
                                     .frame(maxWidth: .infinity)
                             } else {
                                 Text("Yorumu Gönder")
                                     .frame(maxWidth: .infinity)
                                     .padding()
                                     .background(LinearGradient(colors: [Color.blue, Color.blue.opacity(0.8)], startPoint: .leading, endPoint: .trailing))
                                     .foregroundColor(.white)
                                     .cornerRadius(10)
                             }
                         }
                         .disabled(viewModel.isSubmittingReview || newReviewComment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                         Button(action: { showingAddReviewSheet = false }) {
                             Text("İptal")
                                 .frame(maxWidth: .infinity)
                                 .padding()
                                 .foregroundColor(.blue)
                         }
                     }
                 }
                 .padding()
                 .navigationBarHidden(true)
             }
         }
     }
     
     private var healthScoreColor: Color {
        switch displayedSupplement.healthScore {
        case 80...100:
            return .green
        case 60..<80:
            return .orange
        default:
            return .red
        }
    }

    private var healthScoreDescription: String {
        switch displayedSupplement.healthScore {
        case 80...100:
            return "Mükemmel sağlık skoru"
        case 60..<80:
            return "Orta seviye sağlık skoru"
        default:
            return "Düşük sağlık skoru"
        }
    }
}

struct InfoRow: View {
    let icon: String
    let title: String
    let value: String
    var valueColor: Color = .primary
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 20)
            
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(valueColor)
        }
    }
}

// Preview
#Preview {
    NavigationView {
        ProductDetailView(supplement: Supplement.dummyData[0])
            .environmentObject(SupplementViewModel())
    }
}

// Small Double formatter helper
extension Double {
    var clean: String {
        if self == floor(self) {
            return String(format: "%.0f", self)
        } else {
            return String(format: "%.2f", self)
        }
    }
}
