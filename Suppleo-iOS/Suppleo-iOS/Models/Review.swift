import Foundation

public struct Review: Identifiable, Decodable, Hashable {
    public let id: String
    public let userId: String?
    public let rating: Int
    public let comment: String?
    public let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case userId
        case rating
        case comment
        case createdAt
        // include common alternative keys
        case content  // backend uses "content" for comment
        case text
        case body
        case message
        case user_id
    }

    public var createdDate: Date? {
        guard let createdAt = createdAt else { return nil }
        return ISO8601DateFormatter().date(from: createdAt)
    }

    public init(id: String, userId: String? = nil, rating: Int, comment: String? = nil, createdAt: String? = nil) {
        self.id = id
        self.userId = userId
        self.rating = rating
        self.comment = comment
        self.createdAt = createdAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // id: try multiple keys
        if let id = try? container.decode(String.self, forKey: .id) {
            self.id = id
        } else if let idInt = try? container.decode(Int.self, forKey: .id) {
            self.id = String(idInt)
        } else {
            // fallback new UUID
            self.id = UUID().uuidString
        }

        // userId: accept userId or user_id
        if let u = try? container.decodeIfPresent(String.self, forKey: .userId) {
            self.userId = u
        } else if let u2 = try? container.decodeIfPresent(String.self, forKey: .user_id) {
            self.userId = u2
        } else {
            self.userId = nil
        }

        // rating: try Int, Double, String
        var parsedRating: Int = 0
        if let r = try? container.decode(Int.self, forKey: .rating) {
            parsedRating = r
        } else if let d = try? container.decode(Double.self, forKey: .rating) {
            parsedRating = Int(d)
        } else if let s = try? container.decode(String.self, forKey: .rating), let v = Int(s) {
            parsedRating = v
        }
        self.rating = parsedRating

        // comment: try several possible keys (backend uses "content")
        var parsedComment: String? = nil
        if let c = try? container.decodeIfPresent(String.self, forKey: .comment), !c.isEmpty {
            parsedComment = c
        }
        if parsedComment == nil {
            if let c2 = try? container.decodeIfPresent(String.self, forKey: .content), !c2.isEmpty {
                parsedComment = c2
                #if DEBUG
                print("[Review] ✅ Found content field")
                #endif
            }
        }
        if parsedComment == nil {
            if let c3 = try? container.decodeIfPresent(String.self, forKey: .text), !c3.isEmpty {
                parsedComment = c3
            }
        }
        if parsedComment == nil {
            if let c4 = try? container.decodeIfPresent(String.self, forKey: .body), !c4.isEmpty {
                parsedComment = c4
            }
        }
        if parsedComment == nil {
            if let c5 = try? container.decodeIfPresent(String.self, forKey: .message), !c5.isEmpty {
                parsedComment = c5
            }
        }
        self.comment = parsedComment?.trimmingCharacters(in: .whitespacesAndNewlines)

        // createdAt
        self.createdAt = try? container.decodeIfPresent(String.self, forKey: .createdAt)
    }
}
