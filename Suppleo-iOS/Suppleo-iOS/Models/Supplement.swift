//
//  Supplement.swift
//  Suppleo-iOS
//
//  Created by Ali Can Köse on 1.10.2025.
//

import Foundation

// Model structures matching backend JSON
struct Supplement: Identifiable, Decodable {
    // local UUID for Identifiable (Internal UI use)
    let id: UUID = UUID()

    // API fields
    let apiId: String?
    let barcode: String?
    let name: String
    let brand: String?
    let category: String?
    let description: String?
    let ingredients: [Ingredient]
    let nutritionFacts: NutritionFacts?
    let healthScore: Double
    let averageRating: Double?
    let reviewCount: Int?
    let imageUrl: String?
    let createdAt: String?
    let updatedAt: String?

    // Backend (snake_case) -> Swift (camelCase) Haritası
    enum CodingKeys: String, CodingKey {
        case apiId = "id"
        case barcode
        case name
        case brand
        case category
        case description
        case ingredients
        
        case nutritionFacts = "nutrition_facts"
        case healthScore = "health_score"
        case averageRating = "average_rating"
        case reviewCount = "review_count"
        case imageUrl = "image_url"      // <-- Kritik Düzeltme
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    init(apiId: String? = nil,
         barcode: String? = nil,
         name: String,
         brand: String? = nil,
         category: String? = nil,
         description: String? = nil,
         ingredients: [Ingredient] = [],
         nutritionFacts: NutritionFacts? = nil,
         healthScore: Double = 0,
         averageRating: Double? = nil,
         reviewCount: Int? = nil,
         imageUrl: String? = nil,
         createdAt: String? = nil,
         updatedAt: String? = nil) {
        self.apiId = apiId
        self.barcode = barcode
        self.name = name
        self.brand = brand
        self.category = category
        self.description = description
        self.ingredients = ingredients
        self.nutritionFacts = nutritionFacts
        self.healthScore = healthScore
        self.averageRating = averageRating
        self.reviewCount = reviewCount
        self.imageUrl = imageUrl
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    // Custom Decoder (Defensive Coding)
    // Backend bazen sayıları String veya Int olarak gönderebilir, bunu garantiye alıyoruz.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        self.apiId = try container.decodeIfPresent(String.self, forKey: .apiId)
        self.barcode = try container.decodeIfPresent(String.self, forKey: .barcode)
        self.name = try container.decode(String.self, forKey: .name)
        self.brand = try container.decodeIfPresent(String.self, forKey: .brand)
        self.category = try container.decodeIfPresent(String.self, forKey: .category)
        self.description = try container.decodeIfPresent(String.self, forKey: .description)

        self.ingredients = try container.decodeIfPresent([Ingredient].self, forKey: .ingredients) ?? []
        self.nutritionFacts = try container.decodeIfPresent(NutritionFacts.self, forKey: .nutritionFacts)

        // Health Score Parsing (Int/Double/String to Double conversion)
        var parsedHealth: Double = 0
        
        if let d = try? container.decode(Double.self, forKey: .healthScore) {
            parsedHealth = d
        } else if let i = try? container.decode(Int.self, forKey: .healthScore) {
            parsedHealth = Double(i)
        } else if let s = try? container.decode(String.self, forKey: .healthScore), let value = Double(s) {
            parsedHealth = value
        }
        
        self.healthScore = parsedHealth.isFinite ? parsedHealth : 0
        
        self.averageRating = try container.decodeIfPresent(Double.self, forKey: .averageRating)
        self.reviewCount = try container.decodeIfPresent(Int.self, forKey: .reviewCount)
        self.imageUrl = try container.decodeIfPresent(String.self, forKey: .imageUrl)
        self.createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        self.updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
    }
}

struct Ingredient: Decodable, Hashable, Identifiable {
    let id: UUID = UUID()
    let name: String
    let amount: Double?
    let unit: String?
    let percentage: Double?
    let isActive: Bool?
    let description: String?

    enum CodingKeys: String, CodingKey {
        case name
        case amount
        case unit
        case percentage
        case description
        // Backend snake_case map:
        case isActive = "is_active"
    }
}

struct NutritionFacts: Decodable {
    let servingSize: String?
    let calories: Double?
    let macronutrients: Macronutrients?
    let vitamins: [String: Double]?
    let minerals: [String: Double]?
    let other: [String: Double]?

    enum CodingKeys: String, CodingKey {
        case calories
        case macronutrients
        case vitamins
        case minerals
        case other
        // Backend snake_case map:
        case servingSize = "serving_size"
    }
}

struct Macronutrients: Decodable {
    let protein: Double?
    let carbohydrate: Double?
    let fat: Double?
    let fiber: Double?
    let sugar: Double?
}

// MARK: - Dummy Data & Helpers

extension Supplement {
    static let dummyData: [Supplement] = [
        {
            // Manual JSON construction for Preview/Testing
            let json: [String: Any] = [
                "id": "dummy-1",
                "barcode": "000",
                "name": "Whey Protein",
                "brand": "Optimum Nutrition",
                "health_score": 85.0,
                "image_url": "https://via.placeholder.com/300",
                "ingredients": [["name": "Whey protein concentrate"]],
                "nutrition_facts": ["serving_size": "30 g", "calories": 120, "macronutrients": ["protein": 24]]
            ]
            let data = try! JSONSerialization.data(withJSONObject: ["data": json], options: [])
            
            let decoder = JSONDecoder()
            if let sup = try? decoder.decode(RootWrapper.self, from: data) {
                return sup.data
            }
            return Supplement(name: "Whey Protein", imageUrl: "https://via.placeholder.com/300")
        }()
    ]
}

private struct RootWrapper: Decodable {
    let data: Supplement
}
