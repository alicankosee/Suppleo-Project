//  BloodTestView.swift
//  Suppleo-iOS
//
//  Created by GitHub Copilot on 26.11.2025.
//

import SwiftUI
import PhotosUI

struct BloodTestView: View {
    @ObservedObject var viewModel: BloodTestViewModel
    @State private var showingImagePicker = false
    @State private var showingDocumentPicker = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Header
                    HStack {
                        Text("Kan Tahlili Analizi")
                            .font(.headline)
                            .fontWeight(.semibold)
                        Spacer()
                    }
                    .padding(16)
                    .background(Color(.systemBackground))

                    // Content - 3 durumlu conditional
                    if viewModel.isLoading {
                        // Loading state
                        loadingView
                    } else if let result = viewModel.blooTestResult {
                        // Result state - ✅ Bu kısım artık gösterilmeli
                        resultView(result)
                    } else {
                        // Initial state
                        initialView
                    }
                }
            }
            .navigationBarHidden(true)
        }
        // ✅ Sheet'ler body seviyesinde - conditional render değişse bile aktif kalırlar
        .sheet(isPresented: $showingImagePicker) {
            ImagePicker(onImagePicked: { image in
                Task {
                    await viewModel.uploadBloodTest(imageData: image, fileData: nil, isSFromGallery: true)
                }
            })
        }
        .sheet(isPresented: $showingDocumentPicker) {
            DocumentPickerView { fileData in
                Task {
                    await viewModel.uploadBloodTest(imageData: nil, fileData: fileData, isSFromGallery: false)
                }
            }
        }
    }

    // MARK: - Initial View

    private var initialView: some View {
        VStack(spacing: 24) {
            Spacer()

            // Header icon
            Image(systemName: "flask.fill")
                .font(.system(size: 64))
                .foregroundColor(.blue)
                .padding(.bottom, 16)

            // Title
            VStack(spacing: 8) {
                Text("Kan Tahlili Analizi")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("Kan tahlili sonucunuzu yükleyerek yapay zeka desteği ile analiz edin")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
            }

            Spacer()

            // Upload buttons
            VStack(spacing: 16) {
                // Gallery button
                Button(action: { showingImagePicker = true }) {
                    HStack(spacing: 12) {
                        Image(systemName: "photo.fill")
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Galeriden Yükle")
                                .font(.headline)
                            Text("Fotoğraf veya resim")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .background(Color(.systemBackground))
                    .cornerRadius(12)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.blue.opacity(0.3), lineWidth: 1))
                }
                .foregroundColor(.primary)

                // Document picker button
                Button(action: { showingDocumentPicker = true }) {
                    HStack(spacing: 12) {
                        Image(systemName: "doc.fill")
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Dosya Seç")
                                .font(.headline)
                            Text("PDF dosya")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .background(Color(.systemBackground))
                    .cornerRadius(12)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.green.opacity(0.3), lineWidth: 1))
                }
                .foregroundColor(.primary)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Loading View

    private var loadingView: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 20) {
                ProgressView()
                    .scaleEffect(1.5)

                VStack(spacing: 8) {
                    Text("Yapay Zeka Analiz Ediyor...")
                        .font(.headline)
                    
                    Text("Lütfen bekleyin, kan tahlili sonucunuz analiz ediliyor")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .background(Color(.systemBackground))
            .cornerRadius(16)
            .shadow(color: .black.opacity(0.1), radius: 8)
            .padding(20)

            Spacer()
        }
    }

    // MARK: - Result View

    private func resultView(_ result: BloodTestResult) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                // Success icon
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 48))
                        .foregroundColor(.green)

                    Text("Analiz Tamamlandı")
                        .font(.title2)
                        .fontWeight(.bold)
                }
                .padding(.vertical, 20)

                // Sections extracted to helper functions to reduce type-check complexity
                deficienciesSection(result)
                recommendationsSection(result)
                summarySection(result)

                // Action button
                Button(action: {
                    viewModel.resetResult()
                }) {
                    Text("Yeni Analiz")
                        .frame(maxWidth: .infinity)
                        .padding(12)
                        .background(
                            LinearGradient(
                                gradient: Gradient(colors: [Color.blue, Color.blue.opacity(0.8)]),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
                .padding(.top, 12)

                Spacer(minLength: 20)
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Section helpers (extracted to reduce compiler type-check complexity)

    private func deficienciesSection(_ result: BloodTestResult) -> some View {
        Group {
            if !result.deficiencies.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundColor(.red)
                            .font(.title3)
                        Text("Eksik Değerler")
                            .font(.headline)
                            .fontWeight(.semibold)
                        Spacer()
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(result.deficiencies, id: \.self) { deficiency in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "circle.fill")
                                    .font(.caption)
                                    .foregroundColor(.red)
                                    .padding(.top, 4)

                                Text(deficiency)
                                    .font(.body)
                                    .foregroundColor(.primary)
                                    .fixedSize(horizontal: false, vertical: true)

                                Spacer()
                            }
                        }
                    }
                }
                .padding(16)
                .background(Color(.systemBackground))
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.red.opacity(0.2), lineWidth: 1))
            }
        }
    }

    private func recommendationsSection(_ result: BloodTestResult) -> some View {
        Group {
            if !result.recommendations.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.title3)
                        Text("Öneriler")
                            .font(.headline)
                            .fontWeight(.semibold)
                        Spacer()
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(result.recommendations) { item in
                            VStack(alignment: .leading, spacing: 8) {
                                // Advice text with green icon
                                HStack(spacing: 10) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundColor(.green)
                                        .padding(.top, 2)

                                    Text(item.advice)
                                        .font(.body)
                                        .foregroundColor(.primary)
                                        .fixedSize(horizontal: false, vertical: true)

                                    Spacer()
                                }

                                // If there are products, show horizontal scrollable list
                                if let products = item.products, !products.isEmpty {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 12) {
                                            ForEach(products) { product in
                                                NavigationLink(destination: ProductDetailView(supplement: product).environmentObject(SupplementViewModel())) {
                                                    VStack(alignment: .leading, spacing: 8) {
                                                        // Resim (AsyncImage)
                                                        AsyncImage(url: URL(string: product.imageUrl ?? "")) { phase in
                                                            if let image = phase.image {
                                                                image
                                                                    .resizable()
                                                                    .aspectRatio(contentMode: .fit)
                                                                    .frame(height: 100)
                                                                    .clipped()
                                                            } else if phase.error != nil {
                                                                Color.gray.opacity(0.1)
                                                                    .frame(height: 100)
                                                            } else {
                                                                ProgressView()
                                                                    .frame(height: 100)
                                                            }
                                                        }

                                                        // Name & Brand
                                                        Text(product.name)
                                                            .font(.caption)
                                                            .fontWeight(.bold)
                                                            .lineLimit(2)
                                                            .foregroundColor(.primary)

                                                        Text(product.brand ?? "")
                                                            .font(.caption2)
                                                            .foregroundColor(.secondary)
                                                    }
                                                    .padding(8)
                                                    .frame(width: 150, height: 180)
                                                    .background(Color(.systemBackground))
                                                    .cornerRadius(12)
                                                    .shadow(color: Color.black.opacity(0.1), radius: 3, x: 0, y: 2)
                                                }
                                                .buttonStyle(PlainButtonStyle())
                                            }
                                        }
                                        .padding(.vertical, 4)
                                    }
                                }
                            }
                            .padding(.vertical, 6)
                        }
                    }
                }
                .padding(16)
                .background(Color(.systemBackground))
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.green.opacity(0.2), lineWidth: 1))
            }
        }
    }

    private func summarySection(_ result: BloodTestResult) -> some View {
        Group {
            if !result.summary.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "brain.head.profile")
                            .foregroundColor(.purple)
                            .font(.title3)
                        Text("Yapay Zeka Özeti")
                            .font(.headline)
                            .fontWeight(.semibold)
                        Spacer()
                    }

                    Text(result.summary)
                        .font(.body)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .background(Color(.systemBackground))
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.purple.opacity(0.2), lineWidth: 1))
            }
        }
    }
}

// MARK: - Image Picker

struct ImagePicker: UIViewControllerRepresentable {
    @Environment(\.dismiss) var dismiss
    var onImagePicked: (UIImage) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker

        init(_ parent: ImagePicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                // ✅ Direkt callback çağır - state binding güncellemesi yapma
                parent.onImagePicked(image)
            }
            picker.dismiss(animated: true)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}

// MARK: - Document Picker

struct DocumentPickerView: UIViewControllerRepresentable {
    var onFilePicked: (Data) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.pdf])
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: DocumentPickerView

        init(_ parent: DocumentPickerView) {
            self.parent = parent
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            
            // Access the file data
            if url.startAccessingSecurityScopedResource() {
                defer { url.stopAccessingSecurityScopedResource() }
                
                if let data = try? Data(contentsOf: url) {
                    parent.onFilePicked(data)
                }
            }
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            controller.dismiss(animated: true)
        }
    }
}

struct ProductCard: View {
    let supplement: Supplement

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Image
            if let urlString = supplement.imageUrl, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .empty:
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray5))
                            .frame(height: 100)
                            .overlay(ProgressView())
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(height: 100)
                            .clipped()
                            .cornerRadius(12)
                    case .failure(_):
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray5))
                            .frame(height: 100)
                            .overlay(Image(systemName: "pills.fill").font(.system(size: 28)).foregroundColor(.blue))
                    @unknown default:
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray5))
                            .frame(height: 100)
                    }
                }
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.systemGray5))
                    .frame(height: 100)
                    .overlay(Image(systemName: "pills.fill").font(.system(size: 28)).foregroundColor(.blue))
            }

            // Texts
            Text(supplement.name)
                .font(.subheadline)
                .fontWeight(.semibold)
                .lineLimit(2)
                .foregroundColor(.primary)

            if let brand = supplement.brand {
                Text(brand)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(10)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.04), radius: 4, x: 0, y: 2)
    }
}

#Preview {
    BloodTestView(viewModel: BloodTestViewModel())
}
