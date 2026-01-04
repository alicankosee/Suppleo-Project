// filepath: /Users/alicankose/Desktop/Projects/Suppleo/Suppleo-iOS/Suppleo-iOS/ViewModels/BloodTestViewModel.swift
//
//  BloodTestViewModel.swift
//  Suppleo-iOS
//
//  Created by GitHub Copilot on 26.11.2025.
//

import Foundation
import SwiftUI

@MainActor
class BloodTestViewModel: NSObject, ObservableObject {
    @Published var blooTestResult: BloodTestResult? = nil
    @Published var isLoading: Bool = false
    @Published var errorMessage: String? = nil
    @Published var selectedImageData: UIImage? = nil

    override init() {
        super.init()
    }

    // Upload blood test file (image or PDF)
    func uploadBloodTest(imageData: UIImage?, fileData: Data?, isSFromGallery: Bool) async {
        #if DEBUG
        print("[BloodTestViewModel] 🚀 uploadBloodTest called - isLoading=true")
        #endif
        
        self.isLoading = true
        self.errorMessage = nil
        
        // Determine which data to use and MIME type
        var dataToUpload: Data?
        var mimeType: String = "image/jpeg"

        if let image = imageData {
            // Convert UIImage to JPEG data
            if let jpegData = image.jpegData(compressionQuality: 0.8) {
                dataToUpload = jpegData
                mimeType = "image/jpeg"
                #if DEBUG
                print("[BloodTestViewModel] 📸 Image converted to JPEG: \(jpegData.count) bytes")
                #endif
            }
        } else if let pdf = fileData {
            // PDF file
            dataToUpload = pdf
            mimeType = "application/pdf"
            #if DEBUG
            print("[BloodTestViewModel] 📄 PDF file size: \(pdf.count) bytes")
            #endif
        }

        guard let data = dataToUpload else {
            self.errorMessage = "Dosya verisi yüklenemedi"
            self.isLoading = false
            #if DEBUG
            print("[BloodTestViewModel] ❌ No data to upload")
            #endif
            return
        }

        do {
            #if DEBUG
            print("[BloodTestViewModel] 📡 Sending request to backend...")
            #endif
            
            let result = try await APIService.shared.uploadBloodTest(fileData: data, mimeType: mimeType)
            
            #if DEBUG
            print("[BloodTestViewModel] ✅ uploadBloodTest succeeded!")
            print("[BloodTestViewModel] 📊 Result deficiencies: \(result.deficiencies.count)")
            print("[BloodTestViewModel] 💡 Result recommendations: \(result.recommendations.count)")
            print("[BloodTestViewModel] 📝 Result summary length: \(result.summary.count)")
            #endif
            
            self.blooTestResult = result
            
            #if DEBUG
            print("[BloodTestViewModel] 🎯 blooTestResult is now SET (not nil)")
            print("[BloodTestViewModel] ⏹️ isLoading=false")
            #endif
        } catch let apiError as APIError {
            #if DEBUG
            print("[BloodTestViewModel] ❌ API Error: \(apiError)")
            #endif
            
            switch apiError {
            case .httpError(let code):
                self.errorMessage = "Sunucu hatası (\(code)). Lütfen daha sonra tekrar deneyin."
            case .decodingError(let err):
                self.errorMessage = "Analiz sonucu işlenemedi. Lütfen tekrar deneyin."
                #if DEBUG
                print("[BloodTestViewModel] Decode Error: \(err)")
                #endif
            case .invalidURL:
                self.errorMessage = "Geçersiz istek URL'si."
            case .noData:
                self.errorMessage = "Sunucu yanıt döndürmedi."
            case .unknown(let err):
                self.errorMessage = "Bilinmeyen hata: \(err.localizedDescription)"
            }
            self.blooTestResult = nil
        } catch {
            #if DEBUG
            print("[BloodTestViewModel] ❌ Unexpected Error: \(error)")
            #endif
            self.errorMessage = "Bağlantı hatası: \(error.localizedDescription)"
            self.blooTestResult = nil
        }

        self.isLoading = false
    }

    func resetResult() {
        self.blooTestResult = nil
        self.selectedImageData = nil
        self.errorMessage = nil
    }
}
