package controllers

import (
	"context"
	"fmt"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
)

type CacheController struct {
	Cache interface {
		Set(ctx context.Context, key string, value interface{}, expiration time.Duration) error
		Get(ctx context.Context, key string) (string, error)
		Delete(ctx context.Context, key string) error
		Exists(ctx context.Context, key string) (bool, error)
	}
}

type CacheTestRequest struct {
	Key   string `json:"key" binding:"required"`
	Value string `json:"value" binding:"required"`
	TTL   int    `json:"ttl"` // Time to live in seconds
}

type CacheTestResponse struct {
	Success bool   `json:"success"`
	Message string `json:"message"`
	Data    struct {
		Key   string `json:"key"`
		Value string `json:"value"`
		TTL   int    `json:"ttl"`
	} `json:"data"`
}

func (h *CacheController) CacheTest(c *gin.Context) {
	var req CacheTestRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"error":   err.Error(),
		})
		return
	}

	ctx := context.Background()
	ttl := time.Duration(req.TTL) * time.Second
	if ttl == 0 {
		ttl = 5 * time.Minute // Default TTL
	}

	// Set value in cache
	if err := h.Cache.Set(ctx, req.Key, req.Value, ttl); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"error":   fmt.Sprintf("Failed to set cache: %v", err),
		})
		return
	}

	// Verify the value was set
	value, err := h.Cache.Get(ctx, req.Key)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"error":   fmt.Sprintf("Failed to get cache: %v", err),
		})
		return
	}

	response := CacheTestResponse{
		Success: true,
		Message: "Cache test successful",
		Data: struct {
			Key   string `json:"key"`
			Value string `json:"value"`
			TTL   int    `json:"ttl"`
		}{
			Key:   req.Key,
			Value: value,
			TTL:   req.TTL,
		},
	}

	c.JSON(http.StatusOK, response)
}

func (h *CacheController) GetCache(c *gin.Context) {
	key := c.Param("key")
	if key == "" {
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"error":   "Key parameter is required",
		})
		return
	}

	ctx := context.Background()
	value, err := h.Cache.Get(ctx, key)
	if err != nil {
		c.JSON(http.StatusNotFound, gin.H{
			"success": false,
			"error":   fmt.Sprintf("Key not found: %v", err),
		})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"data": gin.H{
			"key":   key,
			"value": value,
		},
	})
}
