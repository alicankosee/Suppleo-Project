package repository

import (
	"context"
	"time"

	"suppleo-backend/internal/models"

	"go.mongodb.org/mongo-driver/bson"
	"go.mongodb.org/mongo-driver/bson/primitive"
)

type ReviewRepository struct {
	DB *MongoDB
}

func NewReviewRepository(db *MongoDB) *ReviewRepository {
	return &ReviewRepository{DB: db}
}

func (r *ReviewRepository) Create(ctx context.Context, review *models.Review) error {
	col := r.DB.GetCollection("reviews")
	if review.ID.IsZero() {
		review.ID = primitive.NewObjectID()
	}
	now := time.Now()
	review.CreatedAt = now
	review.UpdatedAt = now

	_, err := col.InsertOne(ctx, review)
	return err
}

func (r *ReviewRepository) FindByProductID(ctx context.Context, productID primitive.ObjectID) ([]*models.Review, error) {
	col := r.DB.GetCollection("reviews")
	filter := bson.M{"product_id": productID}

	cur, err := col.Find(ctx, filter)
	if err != nil {
		return nil, err
	}
	defer cur.Close(ctx)

	var out []*models.Review
	for cur.Next(ctx) {
		var rv models.Review
		if err := cur.Decode(&rv); err != nil {
			continue
		}
		out = append(out, &rv)
	}
	return out, nil
}
