package main

import (
	"context"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"suppleo-backend/internal/cache"
	"suppleo-backend/internal/config"
	"suppleo-backend/internal/controllers"
	"suppleo-backend/internal/repository"
	"suppleo-backend/internal/router"
	"suppleo-backend/internal/services"
)

func main() {
	// Load configuration
	cfg := config.LoadConfig()
	log.Printf("Starting Suppleo Backend Server on %s:%s", cfg.Server.Host, cfg.Server.Port)

	// Initialize MongoDB
	mongoDB, err := repository.NewMongoDB(cfg.MongoDB.URI, cfg.MongoDB.Database)
	if err != nil {
		log.Fatalf("Failed to connect to MongoDB: %v", err)
	}
	defer mongoDB.Close()

	// Initialize Redis
	redisCache, err := cache.NewRedisCache(cfg.Redis.Host, cfg.Redis.Port, cfg.Redis.Password, cfg.Redis.DB)
	if err != nil {
		log.Fatalf("Failed to connect to Redis: %v", err)
	}
	defer redisCache.Close()

	// Initialize controllers
	healthController := &controllers.HealthController{
		MongoDB: mongoDB,
		Redis:   redisCache,
	}

	cacheController := &controllers.CacheController{
		Cache: redisCache,
	}

	// Product repository/service/controller wiring
	productRepo := repository.NewProductRepository(mongoDB)

	// Initialize AI Analysis Service
	aiService := services.NewAIService(cfg, productRepo, nil, redisCache)

	// Initialize Product Service with AI service
	productService := services.NewProductService(productRepo, redisCache, aiService)
	productController := &controllers.ProductController{
		Service: productService,
	}

	// Ingestion service (runs in background)
	ingestionService := services.NewIngestionService(productRepo, aiService)
	ingestCtx, ingestCancel := context.WithCancel(context.Background())
	go ingestionService.Start(ingestCtx)

	// Reviews wiring
	reviewRepo := repository.NewReviewRepository(mongoDB)
	reviewService := services.NewReviewService(reviewRepo, productRepo)
	reviewController := &controllers.ReviewController{Service: reviewService}

	// Blood test controller wiring
	bloodTestController := controllers.NewBloodTestController(aiService, productRepo)

	// Setup routes
	router := router.SetupRoutes(healthController, cacheController, productController, reviewController, bloodTestController)

	// Create HTTP server
	server := &http.Server{
		Addr:    cfg.Server.Host + ":" + cfg.Server.Port,
		Handler: router,
	}

	// Start server in a goroutine
	go func() {
		log.Printf("Server is running on http://%s:%s", cfg.Server.Host, cfg.Server.Port)
		log.Println("Available endpoints:")
		log.Println("  GET  /health - Health check")
		log.Println("  POST /cache/test - Cache test")
		log.Println("  GET  /cache/:key - Get cache value")
		log.Println("  GET  /api/v1/products/barcode/:barcode - Get product by barcode (AI scoring automatic)")
		log.Println("  GET  /api/v1/products/search?name=... - Search products")
		log.Println("  POST /api/v1/products/:id/reviews - Create review")
		log.Println("  GET  /api/v1/products/:id/reviews - Get reviews for product")
		log.Println("  POST /api/v1/blood-tests/analyze - Analyze blood test image ")

		if err := server.ListenAndServe(); err != nil && err != http.ErrServerClosed {
			log.Fatalf("Failed to start server: %v", err)
		}
	}()

	// Wait for interrupt signal to gracefully shutdown the server
	quit := make(chan os.Signal, 1)
	signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
	<-quit
	log.Println("Shutting down server...")

	// stop ingestion
	ingestCancel()

	// Give outstanding requests 30 seconds to complete
	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()

	if err := server.Shutdown(ctx); err != nil {
		log.Fatalf("Server forced to shutdown: %v", err)
	}

	log.Println("Server exited")
}
