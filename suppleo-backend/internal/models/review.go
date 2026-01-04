package models

import (
	"time"

	"go.mongodb.org/mongo-driver/bson/primitive"
)

type Review struct {
	ID         primitive.ObjectID `bson:"_id,omitempty" json:"id"`
	UserID     primitive.ObjectID `bson:"user_id" json:"user_id"`
	ProductID  primitive.ObjectID `bson:"product_id" json:"product_id"`
	Rating     int                `bson:"rating" json:"rating"` // 1-5 stars
	Title      string             `bson:"title" json:"title"`
	Content    string             `bson:"content" json:"content"`
	Pros       []string           `bson:"pros" json:"pros"`
	Cons       []string           `bson:"cons" json:"cons"`
	Verified   bool               `bson:"verified" json:"verified"`
	Helpful    int                `bson:"helpful" json:"helpful"`
	NotHelpful int                `bson:"not_helpful" json:"not_helpful"`
	CreatedAt  time.Time          `bson:"created_at" json:"created_at"`
	UpdatedAt  time.Time          `bson:"updated_at" json:"updated_at"`
}

type ReviewResponse struct {
	ID        primitive.ObjectID `bson:"_id,omitempty" json:"id"`
	ReviewID  primitive.ObjectID `bson:"review_id" json:"review_id"`
	UserID    primitive.ObjectID `bson:"user_id" json:"user_id"`
	Content   string             `bson:"content" json:"content"`
	CreatedAt time.Time          `bson:"created_at" json:"created_at"`
}

type ReviewStats struct {
	ProductID          primitive.ObjectID `bson:"product_id" json:"product_id"`
	TotalReviews       int                `bson:"total_reviews" json:"total_reviews"`
	AverageRating      float64            `bson:"average_rating" json:"average_rating"`
	RatingDistribution map[int]int        `bson:"rating_distribution" json:"rating_distribution"`
	LastUpdated        time.Time          `bson:"last_updated" json:"last_updated"`
}
