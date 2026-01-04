package services

import (
	"context"
	"suppleo-backend/internal/models"
)

type UserService struct {
	userRepo UserRepository
	cache    CacheService
}

type UserRepository interface {
	Create(ctx context.Context, user *models.User) error
	GetByID(ctx context.Context, id string) (*models.User, error)
	GetByEmail(ctx context.Context, email string) (*models.User, error)
	Update(ctx context.Context, user *models.User) error
	Delete(ctx context.Context, id string) error
	AddBloodTest(ctx context.Context, userID string, bloodTest *models.BloodTest) error
	GetBloodTests(ctx context.Context, userID string) ([]*models.BloodTest, error)
}

func NewUserService(userRepo UserRepository, cache CacheService) *UserService {
	return &UserService{
		userRepo: userRepo,
		cache:    cache,
	}
}

func (s *UserService) CreateUser(ctx context.Context, user *models.User) error {
	return s.userRepo.Create(ctx, user)
}

func (s *UserService) GetUserByID(ctx context.Context, id string) (*models.User, error) {
	cacheKey := "user:" + id
	if _, err := s.cache.Get(ctx, cacheKey); err == nil {
		// Sonradan Geliştirilecek
	}

	user, err := s.userRepo.GetByID(ctx, id)
	if err != nil {
		return nil, err
	}

	return user, nil
}

func (s *UserService) GetUserByEmail(ctx context.Context, email string) (*models.User, error) {
	return s.userRepo.GetByEmail(ctx, email)
}

func (s *UserService) UpdateUser(ctx context.Context, user *models.User) error {
	cacheKey := "user:" + user.ID.Hex()
	s.cache.Delete(ctx, cacheKey)

	return s.userRepo.Update(ctx, user)
}

func (s *UserService) AddBloodTest(ctx context.Context, userID string, bloodTest *models.BloodTest) error {
	cacheKey := "user:" + userID
	s.cache.Delete(ctx, cacheKey)

	return s.userRepo.AddBloodTest(ctx, userID, bloodTest)
}

func (s *UserService) GetBloodTests(ctx context.Context, userID string) ([]*models.BloodTest, error) {
	return s.userRepo.GetBloodTests(ctx, userID)
}
