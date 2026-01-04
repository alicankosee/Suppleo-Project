package controllers

import (
	"context"
	"net/http"

	"github.com/gin-gonic/gin"
	"go.mongodb.org/mongo-driver/bson/primitive"
	"suppleo-backend/internal/models"
)

type ReviewController struct {
	Service interface {
		AddReview(ctx context.Context, review *models.Review) error
		GetReviewsByProduct(ctx context.Context, productID string) ([]*models.Review, error)
	}
}

// POST /api/v1/products/:id/reviews
func (rc *ReviewController) CreateReview(c *gin.Context) {
	productID := c.Param("id")
	if productID == "" {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "error": "product id required"})
		return
	}

	var body struct {
		UserID  string   `json:"user_id"`
		Rating  int      `json:"rating"`
		Title   string   `json:"title"`
		Content string   `json:"content"`
		Pros    []string `json:"pros"`
		Cons    []string `json:"cons"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "error": err.Error()})
		return
	}

	pid, err := primitive.ObjectIDFromHex(productID)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "error": "invalid product id"})
		return
	}

	uid := primitive.NilObjectID
	if body.UserID != "" {
		if u, err := primitive.ObjectIDFromHex(body.UserID); err == nil {
			uid = u
		}
	}

	review := &models.Review{
		UserID:     uid,
		ProductID:  pid,
		Rating:     body.Rating,
		Title:      body.Title,
		Content:    body.Content,
		Pros:       body.Pros,
		Cons:       body.Cons,
		Verified:   false,
		Helpful:    0,
		NotHelpful: 0,
	}

	if err := rc.Service.AddReview(c.Request.Context(), review); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"success": false, "error": err.Error()})
		return
	}

	c.JSON(http.StatusCreated, gin.H{"success": true, "data": review})
}

// GET /api/v1/products/:id/reviews
func (rc *ReviewController) GetProductReviews(c *gin.Context) {
	productID := c.Param("id")
	if productID == "" {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "error": "product id required"})
		return
	}

	reviews, err := rc.Service.GetReviewsByProduct(c.Request.Context(), productID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"success": false, "error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, gin.H{"success": true, "data": reviews})
}
