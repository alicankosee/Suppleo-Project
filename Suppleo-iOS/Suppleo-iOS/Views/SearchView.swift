//
//  SearchView.swift
//  Suppleo-iOS
//
//  Created by Ali Can Köse on 1.10.2025.
//

import SwiftUI

struct SearchView: View {
    @StateObject private var viewModel = SupplementViewModel()
    @Environment(\.dismiss) private var dismiss
    // Debounce task used to trigger search after the user stops typing
    @State private var searchTask: Task<Void, Never>? = nil

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Search Header
                VStack(spacing: 16) {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.blue)

                        // TextField no longer triggers search on commit; we'll debounce on typing
                        TextField("Ürün adı veya marka ara...", text: $viewModel.searchText)
                            .textFieldStyle(PlainTextFieldStyle())

                        Button(action: {
                            Task { await viewModel.searchProducts(name: viewModel.searchText) }
                        }) {
                            Text("Ara")
                                .foregroundColor(.blue)
                                .font(.subheadline)
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    .padding(.horizontal)

                    if !viewModel.searchText.isEmpty {
                        Text("\(viewModel.supplements.count) sonuç bulundu")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical)
                .background(Color(.systemBackground))
                // Trigger search automatically when the user stops typing for ~400ms
                .onChange(of: viewModel.searchText) {
                    // read latest value inside closure (zero-parameter form for iOS 17+)
                    let newValue = viewModel.searchText
                    // Cancel previous debounce
                    searchTask?.cancel()
                    // If search text is empty, clear results immediately
                    if newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        searchTask = nil
                        Task { await viewModel.searchProducts(name: "") }
                        return
                    }
                    // Start a new debounce task
                    searchTask = Task {
                        // 400ms debounce
                        try? await Task.sleep(nanoseconds: 400_000_000)
                        if !Task.isCancelled {
                            await viewModel.searchProducts(name: newValue)
                        }
                    }
                }
                .onDisappear {
                    searchTask?.cancel()
                }

                // Loading / Error / Results
                if viewModel.isLoading {
                    VStack { Spacer(); ProgressView("Aranıyor..."); Spacer() }
                } else if let error = viewModel.errorMessage {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 48))
                            .foregroundColor(.yellow)

                        Text("Hata")
                            .font(.headline)
                            .foregroundColor(.primary)

                        Text(error)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.supplements.isEmpty && !viewModel.searchText.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 48))
                            .foregroundColor(.secondary)

                        Text("Ürün bulunamadı")
                            .font(.headline)
                            .foregroundColor(.secondary)

                        Text("Farklı anahtar kelimeler deneyin")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(viewModel.supplements) { supplement in
                        NavigationLink(destination: ProductDetailView(supplement: supplement).environmentObject(viewModel)) {
                            HStack(spacing: 12) {
                                // Product Icon (AsyncImage)
                                AsyncImage(url: URL(string: supplement.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "")) { phase in
                                    switch phase {
                                    case .empty:
                                        ProgressView()
                                            .frame(width: 50, height: 50)
                                    case .success(let image):
                                        image
                                            .resizable()
                                            .aspectRatio(contentMode: .fit)
                                            .frame(width: 50, height: 50)
                                            .cornerRadius(8)
                                    case .failure:
                                        Image(systemName: "pills.fill")
                                            .resizable()
                                            .padding(12)
                                            .frame(width: 50, height: 50)
                                            .background(Color.blue.opacity(0.1))
                                            .cornerRadius(8)
                                            .foregroundColor(.blue)
                                    @unknown default:
                                        EmptyView()
                                    }
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(supplement.name)
                                        .font(.headline)
                                        .foregroundColor(.primary)

                                    Text(supplement.brand ?? "-")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)

                                    HStack {
                                        Text("Sağlık Skoru:")
                                            .font(.caption)
                                            .foregroundColor(.secondary)

                                        Text("\(Int(supplement.healthScore))/100")
                                            .font(.caption)
                                            .fontWeight(.medium)
                                            .foregroundColor(healthScoreColor(supplement.healthScore))
                                    }
                                }

                                Spacer()
                            }
                            .padding(.vertical, 4)
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    }
                    .listStyle(PlainListStyle())
                }
            }
            .navigationTitle("Ürün Ara")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") {
                        dismiss()
                    }
                    .foregroundColor(.blue)
                }
            }
        }
    }

    private func healthScoreColor(_ score: Double) -> Color {
        switch score {
        case 80...100:
            return .green
        case 60..<80:
            return .orange
        default:
            return .red
        }
    }
}

#Preview {
    SearchView()
}
