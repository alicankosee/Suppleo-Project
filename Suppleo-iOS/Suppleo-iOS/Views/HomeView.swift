//
//  HomeView.swift
//  Suppleo-iOS
//
//  Created by Ali Can Köse on 1.10.2025.
//

import SwiftUI

struct HomeView: View {
    @StateObject private var viewModel = SupplementViewModel()
    @StateObject private var bloodTestViewModel = BloodTestViewModel()
    @State private var showingSearchView = false
    @State private var showingScannerView = false
    @State private var showingBloodTestView = false
    // Simulator manual barcode entry
    @State private var showingManualBarcode = false
    @State private var manualBarcode: String = ""
    @State private var isFetchingManualBarcode: Bool = false
    @State private var selectedSupplement: Supplement? = nil
    @State private var navigateToDetail: Bool = false
    @State private var scannerError: String? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 40) {
                Spacer()

                // App Icon and Title
                VStack(spacing: 16) {
                    Image(systemName: "pills.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.blue)

                    Text("Suppleo")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)

                    Text("Supplement Analiz")
                        .font(.title2)
                        .fontWeight(.medium)
                        .foregroundColor(.blue)
                }

                // Welcome Message
                VStack(spacing: 12) {
                    Text("Sağlıklı Yaşamın")
                        .font(.title3)
                        .fontWeight(.light)

                    Text("Yol Arkadaşı")
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundColor(.blue)

                    Text("Supplement ürünlerinizi analiz edin ve sağlık skorunu öğrenin")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }

                Spacer()

                // Action Buttons
                VStack(spacing: 12) {
                    // Simulator-only manual button on top
                    #if targetEnvironment(simulator)
                    Button(action: {
                        manualBarcode = ""
                        showingManualBarcode = true
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "keyboard")
                            Text("Manuel")
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: 220)
                        .padding(.vertical, 10)
                        .background(Color.gray)
                        .cornerRadius(12)
                        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 4)
                    }
                    #endif

                    // Main actions in a row: Ürün Ara + Barkod Tara
                    HStack(spacing: 12) {
                        Button(action: {
                            showingSearchView = true
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "magnifyingglass")
                                Text("Ürün Ara")
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.blue, Color.blue.opacity(0.8)]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(12)
                            .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
                        }

                        Button(action: {
                            showingScannerView = true
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "barcode.viewfinder")
                                Text("Barkod Tara")
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.green)
                            .cornerRadius(12)
                            .shadow(color: .green.opacity(0.3), radius: 8, x: 0, y: 4)
                        }
                    }

                    // Blood test analysis button
                    Button(action: {
                        showingBloodTestView = true
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "flask.fill")
                            Text("Kan Tahlili")
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            LinearGradient(
                                gradient: Gradient(colors: [Color.red.opacity(0.8), Color.orange.opacity(0.8)]),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(12)
                        .shadow(color: .red.opacity(0.3), radius: 8, x: 0, y: 4)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [Color(.systemBackground), Color.blue.opacity(0.05)]),
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .navigationBarHidden(false) // Show navigation bar so toolbar items (favorites) are visible
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink(destination: FavoritesView()) {
                        Image(systemName: "heart.fill")
                            .foregroundColor(.red)
                    }
                }
            }
            .navigationDestination(isPresented: Binding<Bool>(get: { selectedSupplement != nil }, set: { if !$0 { selectedSupplement = nil } })) {
                if let product = selectedSupplement {
                    ProductDetailView(supplement: product).environmentObject(viewModel)
                } else {
                    EmptyView()
                }
            }
            .sheet(isPresented: $showingSearchView) {
                SearchView()
            }
            .sheet(isPresented: $showingScannerView) {
                BarcodeScannerView { code in
                    // Called when barcode found
                    showingScannerView = false
                    Task {
                        do {
                            let product = try await viewModel.fetchProduct(byBarcode: code)
                            selectedSupplement = product
                            navigateToDetail = true
                        } catch {
                            scannerError = error.localizedDescription
                        }
                    }
                }
            }
            .sheet(isPresented: $showingManualBarcode) {
                NavigationStack {
                    VStack(spacing: 16) {
                        Text("Manuel Barkod Girişi")
                            .font(.headline)

                        TextField("Barkod girin (örn: 8683417000140)", text: $manualBarcode)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .keyboardType(.numberPad)
                            .padding(.horizontal)

                        if isFetchingManualBarcode {
                            ProgressView("Getiriliyor...")
                                .padding()
                        }

                        HStack {
                            Button("İptal") {
                                showingManualBarcode = false
                            }
                            .foregroundColor(.red)

                            Spacer()

                            Button(action: {
                                Task {
                                    isFetchingManualBarcode = true
                                    do {
                                        let code = manualBarcode.trimmingCharacters(in: .whitespacesAndNewlines)
                                        guard !code.isEmpty else {
                                            scannerError = "Geçersiz barkod"
                                            isFetchingManualBarcode = false
                                            return
                                        }
                                        let product = try await viewModel.fetchProduct(byBarcode: code)
                                        selectedSupplement = product
                                        showingManualBarcode = false
                                        // navigationDestination will present the detail because selectedSupplement != nil
                                    } catch {
                                        scannerError = error.localizedDescription
                                    }
                                    isFetchingManualBarcode = false
                                }
                            }) {
                                Text("Getir")
                                    .fontWeight(.semibold)
                            }
                            .disabled(manualBarcode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isFetchingManualBarcode)
                        }
                        .padding(.horizontal)

                        Spacer()
                    }
                    .padding()
                    .navigationTitle("Manuel Barkod")
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
            .sheet(isPresented: $showingBloodTestView) {
                BloodTestView(viewModel: bloodTestViewModel)
            }
            .alert(isPresented: Binding<Bool>(get: { scannerError != nil }, set: { if !$0 { scannerError = nil } })) {
                Alert(title: Text("Hata"), message: Text(scannerError ?? ""), dismissButton: .default(Text("Tamam"), action: { scannerError = nil }))
            }
        }
    }
}

#Preview {
    HomeView()
}
