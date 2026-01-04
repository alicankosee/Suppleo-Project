//
//  BloodTest.swift
//  Suppleo-iOS
//
//  Created by GitHub Copilot on 26.11.2025.
//

import Foundation

/// Blood test analysis result from backend
/// Backend returns: { "data": { "deficiencies": [...], "recommendations": [...], "summary": "..." }, "success": true }
struct BloodTestResult: Identifiable, Codable, Hashable {
    public let id: String = UUID().uuidString
    public let deficiencies: [String]
    // Updated: recommendations now contains RecommendationItem objects (advice + optional products)
    let recommendations: [RecommendationItem]
    let summary: String

    enum CodingKeys: String, CodingKey {
        case deficiencies
        case recommendations
        case summary
    }

    public init(deficiencies: [String], recommendations: [RecommendationItem], summary: String) {
        self.deficiencies = deficiencies
        self.recommendations = recommendations
        self.summary = summary
    }
}

/// New: Recommendation item returned by backend for each recommendation
struct RecommendationItem: Identifiable, Codable, Hashable {
    let id: UUID
    let advice: String
    let searchTerm: String
    /// Optional list of products related to this recommendation. We reuse `Supplement` model for products.
    let products: [Supplement]?

    enum CodingKeys: String, CodingKey {
        case id
        case advice
        case searchTerm = "search_term"
        case products
    }

    init(id: UUID = UUID(), advice: String, searchTerm: String, products: [Supplement]? = nil) {
        self.id = id
        self.advice = advice
        self.searchTerm = searchTerm
        self.products = products
    }

    // Manual Equatable/Hashable: compare only by id to avoid requiring Supplement to be Hashable
    static func == (lhs: RecommendationItem, rhs: RecommendationItem) -> Bool {
        return lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    // Manual Codable encode to avoid requiring `Supplement` be Encodable. We only encode products as nil
    // because the app only needs to decode recommendations from backend.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.advice = try container.decode(String.self, forKey: .advice)
        self.searchTerm = try container.decode(String.self, forKey: .searchTerm)
        // Try decode products if present; it's fine if decoding fails for products
        self.products = try container.decodeIfPresent([Supplement].self, forKey: .products)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(advice, forKey: .advice)
        try container.encode(searchTerm, forKey: .searchTerm)
        // Do not attempt to encode full Supplement array since Supplement is Decodable-only in this codebase.
        try container.encodeNil(forKey: .products)
    }
}
