package repository

import (
	"context"
	"errors"
	"time"

	"suppleo-backend/internal/models"

	"go.mongodb.org/mongo-driver/bson"
	"go.mongodb.org/mongo-driver/bson/primitive"
	"go.mongodb.org/mongo-driver/mongo/options"
)

type ProductRepository struct {
	DB *MongoDB
}

func NewProductRepository(db *MongoDB) *ProductRepository {
	return &ProductRepository{DB: db}
}

func (r *ProductRepository) Create(ctx context.Context, product *models.Product) error {
	col := r.DB.GetCollection("products")
	if product.ID.IsZero() {
		product.ID = primitive.NewObjectID()
	}
	now := time.Now()
	product.CreatedAt = now
	product.UpdatedAt = now

	_, err := col.InsertOne(ctx, product)
	return err
}

func (r *ProductRepository) GetByBarcode(ctx context.Context, barcode string) (*models.Product, error) {
	col := r.DB.GetCollection("products")
	filter := bson.M{"barcode": barcode}
	var p models.Product
	err := col.FindOne(ctx, filter).Decode(&p)
	if err != nil {
		return nil, err
	}
	return &p, nil
}

func (r *ProductRepository) Search(ctx context.Context, query string) ([]*models.Product, error) {
	col := r.DB.GetCollection("products")
	// Case-insensitive regex search on name and brand
	regex := primitive.Regex{Pattern: query, Options: "i"}
	filter := bson.M{"$or": []bson.M{{"name": bson.M{"$regex": regex}}, {"brand": bson.M{"$regex": regex}}}}
	opts := options.Find()
	opts.SetLimit(50)

	cur, err := col.Find(ctx, filter, opts)
	if err != nil {
		return nil, err
	}
	defer cur.Close(ctx)

	var out []*models.Product
	for cur.Next(ctx) {
		var p models.Product
		if err := cur.Decode(&p); err != nil {
			continue
		}
		out = append(out, &p)
	}

	// Return empty slice when nothing found (caller can decide how to handle)
	return out, nil
}

func (r *ProductRepository) GetByID(ctx context.Context, id string) (*models.Product, error) {
	col := r.DB.GetCollection("products")
	oid, err := primitive.ObjectIDFromHex(id)
	if err != nil {
		return nil, err
	}
	var p models.Product
	if err := col.FindOne(ctx, bson.M{"_id": oid}).Decode(&p); err != nil {
		return nil, err
	}
	return &p, nil
}

func (r *ProductRepository) Update(ctx context.Context, product *models.Product) error {
	col := r.DB.GetCollection("products")
	if product.ID.IsZero() {
		return errors.New("missing product id")
	}
	product.UpdatedAt = time.Now()
	_, err := col.ReplaceOne(ctx, bson.M{"_id": product.ID}, product)
	return err
}

func (r *ProductRepository) Delete(ctx context.Context, id string) error {
	col := r.DB.GetCollection("products")
	oid, err := primitive.ObjectIDFromHex(id)
	if err != nil {
		return err
	}
	_, err = col.DeleteOne(ctx, bson.M{"_id": oid})
	return err
}
