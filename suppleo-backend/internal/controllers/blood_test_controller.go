package controllers

import (
	"context"
	"io"
	"net/http"
	"sort"

	"suppleo-backend/internal/models"

	"github.com/gin-gonic/gin"
)

const MaxFileSize = 10 * 1024 * 1024 // 10MB

type BloodTestController struct {
	Service interface {
		AnalyzeBloodTestImage(ctx context.Context, fileData []byte, mimeType string) (*models.BloodTestAnalysis, error)
	}
	ProductRepo interface {
		Search(ctx context.Context, query string) ([]*models.Product, error)
	}
}

func (btc *BloodTestController) Analyze(c *gin.Context) {
	// Parse multipart form
	if err := c.Request.ParseMultipartForm(MaxFileSize); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "error": "failed to parse form"})
		return
	}

	// Get file from form data
	file, header, err := c.Request.FormFile("file")
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "error": "file is required"})
		return
	}
	defer file.Close()

	// Check file size
	if header.Size > MaxFileSize {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "error": "file too large (max 10MB)"})
		return
	}

	// Read file data
	fileData, err := io.ReadAll(file)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"success": false, "error": "failed to read file"})
		return
	}

	// Determine MIME type
	mimeType := header.Header.Get("Content-Type")
	if mimeType == "" {
		// Try to infer from filename
		if len(header.Filename) > 4 {
			ext := header.Filename[len(header.Filename)-4:]
			switch ext {
			case ".jpg", "jpeg":
				mimeType = "image/jpeg"
			case ".png":
				mimeType = "image/png"
			case ".pdf":
				mimeType = "application/pdf"
			default:
				mimeType = "application/octet-stream"
			}
		}
	}

	// Call AI service
	analysis, err := btc.Service.AnalyzeBloodTestImage(c.Request.Context(), fileData, mimeType)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"success": false, "error": err.Error()})
		return
	}

	// For each recommendation, search products by the provided search term
	for i := range analysis.Recommendations {
		item := &analysis.Recommendations[i]
		if item.SearchTerm == "" {
			continue
		}
		prods, err := btc.ProductRepo.Search(c.Request.Context(), item.SearchTerm)
		if err != nil || len(prods) == 0 {
			continue
		}
		// Sorting logic: Priority 1 -> HealthScore, Priority 2 -> AverageRating
		sort.Slice(prods, func(a, b int) bool {
			if prods[a].HealthScore != prods[b].HealthScore {
				return prods[a].HealthScore > prods[b].HealthScore
			}
			return prods[a].AverageRating > prods[b].AverageRating
		})
		// Take top 3
		top := []models.Product{}
		for j := 0; j < len(prods) && j < 3; j++ {
			if prods[j] != nil {
				top = append(top, *prods[j])
			}
		}
		item.Products = top
	}

	c.JSON(http.StatusOK, gin.H{"success": true, "data": analysis})
}

func NewBloodTestController(
	service interface {
		AnalyzeBloodTestImage(ctx context.Context, fileData []byte, mimeType string) (*models.BloodTestAnalysis, error)
	},
	repo interface {
		Search(ctx context.Context, query string) ([]*models.Product, error)
	},
) *BloodTestController {
	return &BloodTestController{
		Service:     service,
		ProductRepo: repo,
	}
}
