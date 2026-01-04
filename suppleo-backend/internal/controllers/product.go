package controllers

import (
	"context"
	"net/http"

	"suppleo-backend/internal/models"

	"github.com/gin-gonic/gin"
)

type ProductController struct {
	Service interface {
		GetProductByBarcode(ctx context.Context, barcode string) (*models.Product, error)
		SearchProductsByName(ctx context.Context, name string) ([]*models.Product, error)
	}
}

// GET /api/v1/products/barcode/:barcode
func (p *ProductController) GetByBarcode(c *gin.Context) {
	barcode := c.Param("barcode")
	if barcode == "" {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "error": "barcode required"})
		return
	}

	prod, err := p.Service.GetProductByBarcode(c.Request.Context(), barcode)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"success": false, "error": err.Error()})
		return
	}
	if prod == nil {
		c.JSON(http.StatusNotFound, gin.H{"success": false, "error": "product not found"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"success": true, "data": prod})
}

// GET /api/v1/products/search?name=...
func (p *ProductController) SearchByName(c *gin.Context) {
	name := c.Query("name")
	if name == "" {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "error": "name query parameter required"})
		return
	}

	products, err := p.Service.SearchProductsByName(c.Request.Context(), name)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"success": false, "error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, gin.H{"success": true, "data": products})
}
