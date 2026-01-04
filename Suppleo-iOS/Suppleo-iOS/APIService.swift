import Foundation

enum APIError: Error {
    case invalidURL
    case httpError(statusCode: Int)
    case decodingError(Error)
    case unknown(Error)
    case noData
}

// Generic envelope matching backend responses like { "data": ..., "success": true }
struct APIResponse<T: Decodable>: Decodable {
    let data: T?
    let success: Bool
}

final class APIService {
    static let shared = APIService()
    private init() {}

    // Primary host (use 127.0.0.1 for Simulator), fallback host localhost
    private let primaryBaseURL = URL(string: "http://127.0.0.1:8080")!
    private let fallbackBaseURL = URL(string: "http://localhost:8080")!

    private var jsonDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        // Backend returns camelCase, not snake_case - no conversion needed
        // But backend sometimes returns snake_case (image_url, nutrition_facts), enable conversion to be robust
        //decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }

    private func performRequest(url: URL) async throws -> (Data, URLResponse) {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        return try await URLSession.shared.data(for: request)
    }

    func searchProducts(name: String) async throws -> [Supplement] {
        func request(with baseURL: URL) async throws -> [Supplement] {
            guard var comps = URLComponents(url: baseURL.appendingPathComponent("/api/v1/products/search"), resolvingAgainstBaseURL: false) else {
                throw APIError.invalidURL
            }
            comps.queryItems = [URLQueryItem(name: "name", value: name)]
            guard let url = comps.url else { throw APIError.invalidURL }

            let (data, response) = try await performRequest(url: url)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw APIError.httpError(statusCode: http.statusCode)
            }
            if let respStr = String(data: data, encoding: .utf8) {
                #if DEBUG
                print("[APIService] searchProducts raw response for URL: \(url):\n\(respStr)")
                #endif
            }

            // Robust decoding: extract 'data' key via JSONSerialization then decode nested array
            do {
                let root = try JSONSerialization.jsonObject(with: data, options: [])
                if let dict = root as? [String: Any], let dataNode = dict["data"] {
                    if dataNode is NSNull {
                        return []
                    }
                    let nestedData = try JSONSerialization.data(withJSONObject: dataNode, options: [])
                    let list = try jsonDecoder.decode([Supplement].self, from: nestedData)
                    return list
                } else {
                    // fallback to attempt decoding envelope generically
                    let apiResp = try jsonDecoder.decode(APIResponse<[Supplement]>.self, from: data)
                    return apiResp.data ?? []
                }
            } catch {
                print("[APIService] searchProducts decoding error: \(error). Trying generic decode as fallback...")
                let apiResp = try jsonDecoder.decode(APIResponse<[Supplement]>.self, from: data)
                return apiResp.data ?? []
            }
        }

        do {
            return try await request(with: primaryBaseURL)
        } catch {
            // Try fallback host for simulator/networking quirks
            print("[APIService] searchProducts primary request failed: \(error). Trying fallback host...")
            do {
                return try await request(with: fallbackBaseURL)
            } catch {
                print("[APIService] searchProducts fallback also failed: \(error)")
                throw error
            }
        }
    }

    func fetchProduct(barcode: String) async throws -> Supplement {
        func request(with baseURL: URL) async throws -> Supplement {
            guard let url = URL(string: "/api/v1/products/barcode/\(barcode)", relativeTo: baseURL) else { throw APIError.invalidURL }

            let (data, response) = try await performRequest(url: url)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw APIError.httpError(statusCode: http.statusCode)
            }
            if let respStr = String(data: data, encoding: .utf8) {
                #if DEBUG
                print("[APIService] fetchProduct raw response for URL: \(url):\n\(respStr)")
                #endif
            }

            // Robust decoding: parse 'data' via JSONSerialization then decode nested object
            do {
                let root = try JSONSerialization.jsonObject(with: data, options: [])
                if let dict = root as? [String: Any], let dataNode = dict["data"] {
                    if dataNode is NSNull {
                        throw APIError.noData
                    }
                    #if DEBUG
                    if let nestedDict = dataNode as? [String: Any] {
                        print("[APIService] DEBUG nestedDict[\"image_url\"] = \(String(describing: nestedDict["image_url"]))")
                        print("[APIService] DEBUG nestedDict[\"nutrition_facts\"] = \(String(describing: nestedDict["nutrition_facts"]))")
                    } else {
                        print("[APIService] DEBUG dataNode is not a dict: \(type(of: dataNode))")
                    }
                    #endif
                    let nestedData = try JSONSerialization.data(withJSONObject: dataNode, options: [])
                    let s = try jsonDecoder.decode(Supplement.self, from: nestedData)
                    #if DEBUG
                    let img = s.imageUrl ?? "(none)"
                    print("[APIService] Decoded supplement for barcode=\(barcode): imageUrl=\(img) ingredients=\(s.ingredients.count) nutritionFactsPresent=\(s.nutritionFacts != nil)")
                    #endif

                    // Always try to extract image_url and nutrition_facts from raw dict and merge if found
                    if let nestedDict = dataNode as? [String: Any] {
                        var imageFromDict: String? = nil
                        if let imgVal = nestedDict["image_url"] as? String, !imgVal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            imageFromDict = imgVal
                        }

                        var nfFromDict: NutritionFacts? = nil
                        if let nfObj = nestedDict["nutrition_facts"], !(nfObj is NSNull) {
                            if let nfData = try? JSONSerialization.data(withJSONObject: nfObj, options: []) {
                                nfFromDict = try? jsonDecoder.decode(NutritionFacts.self, from: nfData)
                            }
                        }

                        // Build merged supplement overriding decoded fields with raw dict values when present
                        let merged = Supplement(apiId: s.apiId,
                                                barcode: s.barcode,
                                                name: s.name,
                                                brand: s.brand,
                                                category: s.category,
                                                description: s.description,
                                                ingredients: s.ingredients,
                                                nutritionFacts: nfFromDict ?? s.nutritionFacts,
                                                healthScore: s.healthScore,
                                                averageRating: s.averageRating,
                                                reviewCount: s.reviewCount,
                                                imageUrl: imageFromDict ?? s.imageUrl,
                                                createdAt: s.createdAt,
                                                updatedAt: s.updatedAt)
                        #if DEBUG
                        let imgMerged = merged.imageUrl ?? "(none)"
                        print("[APIService] Merged supplement for barcode=\(barcode): imageUrl=\(imgMerged) ingredients=\(merged.ingredients.count) nutritionFactsPresent=\(merged.nutritionFacts != nil)")
                        #endif
                        return merged
                    }

                    return s
                } else {
                    // fallback: try decoding envelope directly
                    let apiResp = try jsonDecoder.decode(APIResponse<Supplement>.self, from: data)
                    if let s = apiResp.data {
                        #if DEBUG
                        let img2 = s.imageUrl ?? "(none)"
                        print("[APIService] ✅ Decoded supplement (envelope) for barcode=\(barcode):")
                        print("  - healthScore: \(s.healthScore)")
                        print("  - imageUrl: \(img2)")
                        print("  - ingredients: \(s.ingredients.count)")
                        print("  - nutritionFacts: \(s.nutritionFacts != nil)")
                        #endif
                        return s
                    } else {
                        throw APIError.noData
                    }
                }
            } catch {
                #if DEBUG
                print("[APIService] fetchProduct decoding error: \(error)")
                #endif
                // rethrow as decodingError
                throw APIError.decodingError(error)
            }
        }

        do {
            return try await request(with: primaryBaseURL)
        } catch {
            print("[APIService] fetchProduct primary request failed: \(error). Trying fallback host...")
            do {
                return try await request(with: fallbackBaseURL)
            } catch {
                print("[APIService] fetchProduct fallback also failed: \(error)")
                throw error
            }
        }
    }

    // New: fetch reviews for a product
    func fetchReviews(productId: String) async throws -> [Review] {
        func request(with baseURL: URL) async throws -> [Review] {
            guard let url = URL(string: "/api/v1/products/\(productId)/reviews", relativeTo: baseURL) else { throw APIError.invalidURL }

            let (data, response) = try await performRequest(url: url)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw APIError.httpError(statusCode: http.statusCode)
            }

            #if DEBUG
            if let respStr = String(data: data, encoding: .utf8) {
                print("[APIService] fetchReviews raw response for URL: \(url):\n\(respStr)")
            }
            #endif

            do {
                let root = try JSONSerialization.jsonObject(with: data, options: [])
                if let dict = root as? [String: Any], let dataNode = dict["data"] {
                    if dataNode is NSNull {
                        #if DEBUG
                        print("[APIService] fetchReviews: data node is null, returning empty list")
                        #endif
                        return []
                    }
                    #if DEBUG
                    print("[APIService] fetchReviews: decoding dataNode as [Review]")
                    #endif
                    let nestedData = try JSONSerialization.data(withJSONObject: dataNode, options: [])
                    let list = try jsonDecoder.decode([Review].self, from: nestedData)
                    #if DEBUG
                    print("[APIService] ✅ fetchReviews decoded \(list.count) reviews:")
                    for (idx, review) in list.enumerated() {
                        print("  [\(idx)] id=\(review.id), rating=\(review.rating), comment=\(review.comment ?? "(nil)")")
                    }
                    #endif
                    return list
                } else {
                    #if DEBUG
                    print("[APIService] fetchReviews: no 'data' key, trying generic APIResponse decode")
                    #endif
                    let apiResp = try jsonDecoder.decode(APIResponse<[Review]>.self, from: data)
                    return apiResp.data ?? []
                }
            } catch {
                #if DEBUG
                print("[APIService] fetchReviews decoding error: \(error) -- trying generic envelope decode")
                #endif
                let apiResp = try jsonDecoder.decode(APIResponse<[Review]>.self, from: data)
                return apiResp.data ?? []
            }
        }

        do {
            return try await request(with: primaryBaseURL)
        } catch {
            print("[APIService] fetchReviews primary failed: \(error). Trying fallback...")
            do {
                return try await request(with: fallbackBaseURL)
            } catch {
                print("[APIService] fetchReviews fallback also failed: \(error)")
                throw error
            }
        }
    }

    // New: submit a review for a product (POST)
    func submitReview(productId: String, userId: String, rating: Int, comment: String) async throws {
        func request(with baseURL: URL) async throws {
            guard let url = URL(string: "/api/v1/products/\(productId)/reviews", relativeTo: baseURL) else { throw APIError.invalidURL }

            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")

            let body: [String: Any] = [
                "userId": userId,
                "rating": rating,
                "content": comment  // backend expects "content", not "comment"
            ]

            req.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])

            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw APIError.httpError(statusCode: http.statusCode)
            }

            #if DEBUG
            if let respStr = String(data: data, encoding: .utf8) {
                print("[APIService] submitReview response for URL: \(url):\n\(respStr)")
            }
            #endif

            // We don't necessarily need to parse returned data here; assume success if status code ok
        }

        do {
            try await request(with: primaryBaseURL)
        } catch {
            print("[APIService] submitReview primary failed: \(error). Trying fallback...")
            do {
                try await request(with: fallbackBaseURL)
            } catch {
                print("[APIService] submitReview fallback also failed: \(error)")
                throw error
            }
        }
    }

    // New: upload blood test file for analysis
    func uploadBloodTest(fileData: Data, mimeType: String) async throws -> BloodTestResult {
        func request(with baseURL: URL) async throws -> BloodTestResult {
            guard let url = URL(string: "/api/v1/blood-tests/analyze", relativeTo: baseURL) else {
                throw APIError.invalidURL
            }

            // Create multipart/form-data boundary
            let boundary = UUID().uuidString
            var body = Data()

            // Add file to multipart body
            let boundaryPrefix = "--\(boundary)\r\n"
            body.append(boundaryPrefix.data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"file\"; filename=\"blood_test\"\r\n".data(using: .utf8)!)
            body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
            body.append(fileData)
            body.append("\r\n".data(using: .utf8)!)
            
            // Add closing boundary
            let boundarySuffix = "--\(boundary)--\r\n"
            body.append(boundarySuffix.data(using: .utf8)!)

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            request.httpBody = body

            #if DEBUG
            print("[APIService] uploadBloodTest request to: \(url)")
            print("[APIService] uploadBloodTest body size: \(body.count) bytes")
            #endif

            let (responseData, response) = try await URLSession.shared.data(for: request)
            
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw APIError.httpError(statusCode: http.statusCode)
            }

            do {
                let root = try JSONSerialization.jsonObject(with: responseData, options: [])
                if let dict = root as? [String: Any], let dataNode = dict["data"] {
                    if dataNode is NSNull { throw APIError.noData }
                    let nestedData = try JSONSerialization.data(withJSONObject: dataNode, options: [])
                    let result = try jsonDecoder.decode(BloodTestResult.self, from: nestedData)
                    return result
                } else {
                    let apiResp = try jsonDecoder.decode(APIResponse<BloodTestResult>.self, from: responseData)
                    guard let result = apiResp.data else { throw APIError.noData }
                    return result
                }
            } catch {
                throw APIError.decodingError(error)
            }
        }

        do {
            return try await request(with: primaryBaseURL)
        } catch {
            print("[APIService] uploadBloodTest primary failed: \(error). Trying fallback...")
            do {
                return try await request(with: fallbackBaseURL)
            } catch {
                print("[APIService] uploadBloodTest fallback also failed: \(error)")
                throw error
            }
        }
    }
}
