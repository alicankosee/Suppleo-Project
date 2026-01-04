package router

import (
	"suppleo-backend/internal/controllers"
	"sync"

	"github.com/gin-contrib/cors"
	"github.com/gin-gonic/gin"
	"golang.org/x/time/rate"
)

var ipLimiters = make(map[string]*rate.Limiter)
var ipLimitersMu sync.Mutex

func getLimiter(ip string) *rate.Limiter {
	ipLimitersMu.Lock()
	defer ipLimitersMu.Unlock()

	if l, ok := ipLimiters[ip]; ok {
		return l
	}

	l := rate.NewLimiter(rate.Limit(1), 3)
	ipLimiters[ip] = l
	return l
}

func RateLimitMiddleware() gin.HandlerFunc {
	return func(c *gin.Context) {
		ip := c.ClientIP()
		if ip == "" {
			ip = c.Request.RemoteAddr
		}

		limiter := getLimiter(ip)

		if !limiter.Allow() {
			c.AbortWithStatusJSON(429, gin.H{
				"success": false,
				"error":   "Too many requests - Rate limit exceeded",
			})
			return
		}

		c.Next()
	}
}

func SetupRoutes(healthController *controllers.HealthController, cacheController *controllers.CacheController, productController *controllers.ProductController, reviewController *controllers.ReviewController, bloodTestController *controllers.BloodTestController) *gin.Engine {
	gin.SetMode(gin.ReleaseMode)

	r := gin.Default()

	// CORS configuration
	config := cors.DefaultConfig()
	config.AllowOrigins = []string{"*"}
	config.AllowMethods = []string{"GET", "POST", "PUT", "DELETE", "OPTIONS"}
	config.AllowHeaders = []string{"Origin", "Content-Type", "Accept", "Authorization", "X-Requested-With"}
	r.Use(cors.New(config))

	r.Use(RateLimitMiddleware())

	// Health check endpoint
	r.GET("/health", healthController.HealthCheck)

	// Cache test endpoints
	cache := r.Group("/cache")
	{
		cache.POST("/test", cacheController.CacheTest)
		cache.GET("/:key", cacheController.GetCache)
	}

	// API v1
	api := r.Group("/api/v1")
	{
		products := api.Group("/products")
		{
			products.GET("/barcode/:barcode", productController.GetByBarcode)
			products.GET("/search", productController.SearchByName)
			// Reviews
			products.POST(":id/reviews", reviewController.CreateReview)
			products.GET(":id/reviews", reviewController.GetProductReviews)
		}
		// Blood tests
		bloodTests := api.Group("/blood-tests")
		{
			bloodTests.POST("/analyze", bloodTestController.Analyze)
		}
	}

	return r
}
