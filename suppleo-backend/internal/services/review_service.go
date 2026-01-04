package services

import (
	"context"
	"fmt"

	"suppleo-backend/internal/models"
	"suppleo-backend/internal/repository"

	"go.mongodb.org/mongo-driver/bson/primitive"
)

type ReviewService struct {
	repo        *repository.ReviewRepository
	productRepo *repository.ProductRepository
}

func NewReviewService(repo *repository.ReviewRepository, productRepo *repository.ProductRepository) *ReviewService {
	return &ReviewService{repo: repo, productRepo: productRepo}
}
func (s *ReviewService) AddReview(ctx context.Context, review *models.Review) error {
	if review == nil {
		return fmt.Errorf("review is nil")
	}

	if err := s.repo.Create(ctx, review); err != nil {
		return err
	}

	// Recalculate stats
	reviews, err := s.repo.FindByProductID(ctx, review.ProductID)
	if err != nil {
		return err
	}

	total := 0
	for _, r := range reviews {
		total += r.Rating
	}
	count := len(reviews)
	var avg float64
	if count > 0 {
		avg = float64(total) / float64(count)
	}

	// Update product
	prod, err := s.productRepo.GetByID(ctx, review.ProductID.Hex())
	if err != nil {
		return err
	}
	prod.AverageRating = avg
	prod.ReviewCount = count

	if err := s.productRepo.Update(ctx, prod); err != nil {
		return err
	}

	return nil
}

func (s *ReviewService) GetReviewsByProduct(ctx context.Context, productID string) ([]*models.Review, error) {
	oid, err := primitive.ObjectIDFromHex(productID)
	if err != nil {
		return nil, err
	}
	return s.repo.FindByProductID(ctx, oid)
}
