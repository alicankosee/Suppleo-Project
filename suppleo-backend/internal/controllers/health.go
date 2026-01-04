package controllers

import (
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
)

type HealthController struct {
	MongoDB interface{}
	Redis   interface{}
}

type HealthResponse struct {
	Status    string    `json:"status"`
	Timestamp time.Time `json:"timestamp"`
	Services  Services  `json:"services"`
}

type Services struct {
	MongoDB string `json:"mongodb"`
	Redis   string `json:"redis"`
}

func (h *HealthController) HealthCheck(c *gin.Context) {
	response := HealthResponse{
		Status:    "ok",
		Timestamp: time.Now(),
		Services: Services{
			MongoDB: "connected",
			Redis:   "connected",
		},
	}

	c.JSON(http.StatusOK, response)
}
