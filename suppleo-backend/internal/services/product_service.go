package services

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strconv"
	"strings"
	"time"

	"suppleo-backend/internal/models"

	"go.mongodb.org/mongo-driver/mongo"
)

type ProductService struct {
	productRepo       ProductRepository
	cache             CacheService
	httpClient        *http.Client
	aiAnalysisService *AIAnalysisService
}

type ProductRepository interface {
	Create(ctx context.Context, product *models.Product) error
	GetByID(ctx context.Context, id string) (*models.Product, error)
	GetByBarcode(ctx context.Context, barcode string) (*models.Product, error)
	Search(ctx context.Context, query string) ([]*models.Product, error)
	Update(ctx context.Context, product *models.Product) error
	Delete(ctx context.Context, id string) error
}

type CacheService interface {
	Get(ctx context.Context, key string) (string, error)
	Set(ctx context.Context, key string, value interface{}, expiration time.Duration) error
	Delete(ctx context.Context, key string) error
}

func NewProductService(productRepo ProductRepository, cache CacheService, aiService *AIAnalysisService) *ProductService {
	return &ProductService{
		productRepo:       productRepo,
		cache:             cache,
		aiAnalysisService: aiService,
		httpClient: &http.Client{
			Timeout: 10 * time.Second,
		},
	}
}
func (s *ProductService) GetProductByBarcode(ctx context.Context, barcode string) (*models.Product, error) {
	cacheKey := "product:barcode:" + barcode

	// 1) Try cache
	if cached, err := s.cache.Get(ctx, cacheKey); err == nil && cached != "" {
		var p models.Product
		if err := json.Unmarshal([]byte(cached), &p); err == nil {
			return &p, nil
		}
		// continue if cache corrupt
	}

	// 2) Try DB
	product, err := s.productRepo.GetByBarcode(ctx, barcode)
	if err == nil && product != nil {
		// refresh cache best-effort
		if b, mErr := json.Marshal(product); mErr == nil {
			_ = s.cache.Set(ctx, cacheKey, string(b), 24*time.Hour)
		}
		return product, nil
	}
	if err != nil && !errors.Is(err, mongo.ErrNoDocuments) {
		// real DB error (connection, decode, etc.)
		return nil, err
	}
	// If ErrNoDocuments fall through to external fetch

	// 3) Fetch from OpenFoodFacts
	offURL := fmt.Sprintf("https://world.openfoodfacts.org/api/v0/product/%s.json", barcode)
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, offURL, nil)
	if err != nil {
		return nil, err
	}
	resp, err := s.httpClient.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("openfoodfacts returned status %d", resp.StatusCode)
	}
	var raw map[string]interface{}
	if err := json.NewDecoder(resp.Body).Decode(&raw); err != nil {
		return nil, err
	}
	product = mapOpenFoodFactsToProduct(raw, barcode)
	if product == nil {
		return nil, fmt.Errorf("failed to map product from external API")
	}
	// AI health score
	if s.aiAnalysisService != nil && len(product.Ingredients) > 0 {
		if score, aiErr := s.aiAnalysisService.AnalyzeIngredients(ctx, product.Ingredients); aiErr == nil {
			product.HealthScore = float64(score)
		}
	}
	if err := s.productRepo.Create(ctx, product); err != nil {
		return nil, err
	}
	if b, err := json.Marshal(product); err == nil {
		_ = s.cache.Set(ctx, cacheKey, string(b), 24*time.Hour)
	}
	return product, nil
}
func (s *ProductService) SearchProductsByName(ctx context.Context, name string) ([]*models.Product, error) {
	cacheKey := "search:" + strings.ToLower(name)

	// Try cache
	if cached, err := s.cache.Get(ctx, cacheKey); err == nil && cached != "" {
		var products []*models.Product
		if err := json.Unmarshal([]byte(cached), &products); err == nil {
			return products, nil
		}
		// if unmarshal fails, continue to repo
	}

	// Repo search (case-insensitive regex on name/brand)
	products, err := s.productRepo.Search(ctx, name)
	if err != nil {
		return nil, err
	}

	// Cache the results (best-effort)
	if b, err := json.Marshal(products); err == nil {
		_ = s.cache.Set(ctx, cacheKey, string(b), 24*time.Hour)
	}

	return products, nil
}

// mapOpenFoodFactsToProduct takes the decoded JSON from OFF and converts to *models.Product
// It's intentionally permissive: missing fields will be left empty.
func mapOpenFoodFactsToProduct(raw map[string]interface{}, barcode string) *models.Product {
	// Initialize product with default values
	prod := &models.Product{
		Barcode:     barcode,
		CreatedAt:   time.Now(),
		UpdatedAt:   time.Now(),
		Name:        "",                    // default empty string
		Brand:       "",                    // default empty string
		Category:    "",                    // default empty string
		Description: "",                    // default empty string
		ImageURL:    "",                    // default empty string
		Ingredients: []models.Ingredient{}, // default empty slice
		NutritionFacts: models.NutritionFacts{ // initialize with zero values
			ServingSize: "",
			Calories:    0,
			Macronutrients: models.Macronutrients{
				Protein:      0,
				Carbohydrate: 0,
				Fat:          0,
				Fiber:        0,
				Sugar:        0,
			},
			Vitamins: make(map[string]float64),
			Minerals: make(map[string]float64),
			Other:    make(map[string]interface{}),
		},
		HealthScore:   0, // default zero
		AverageRating: 0, // default zero
		ReviewCount:   0, // default zero
	}

	// If raw is nil, return the product with default values
	if raw == nil {
		return prod
	}

	// Safely extract status
	status, ok := raw["status"].(float64)
	if !ok {
		// Try as a number in string format
		if statusStr, ok := raw["status"].(string); ok {
			if s, err := strconv.ParseFloat(statusStr, 64); err == nil {
				status = s
			}
		}
	}
	if int(status) != 1 {
		// Return product with default values if status is not 1
		return prod
	}

	// Safely get product object
	productObj, ok := raw["product"].(map[string]interface{})
	if !ok {
		// Return product with default values if no product object
		return prod
	}

	// Helper function to safely get string value
	getString := func(obj map[string]interface{}, key string) string {
		if val, ok := obj[key].(string); ok {
			return strings.TrimSpace(val)
		}
		return ""
	}

	// Helper function to safely get float64 value
	getFloat := func(obj map[string]interface{}, key string) float64 {
		if val, ok := obj[key].(float64); ok {
			return val
		}
		if str, ok := obj[key].(string); ok {
			if val, err := strconv.ParseFloat(str, 64); err == nil {
				return val
			}
		}
		return 0
	}

	// Map basic fields with safe getters
	prod.Name = getString(productObj, "product_name")
	prod.Brand = getString(productObj, "brands")
	prod.Category = getString(productObj, "categories")
	prod.ImageURL = getString(productObj, "image_url")
	prod.Description = getString(productObj, "generic_name")
	if prod.Description == "" {
		// Try alternate fields for description
		prod.Description = getString(productObj, "description")
	}

	// Safely handle nutriments
	if nutriments, ok := productObj["nutriments"].(map[string]interface{}); ok {
		nf := &prod.NutritionFacts

		// Try multiple possible keys for calories
		nf.Calories = getFloat(nutriments, "energy_kcal")
		if nf.Calories == 0 {
			nf.Calories = getFloat(nutriments, "energy-kcal")
		}
		if nf.Calories == 0 {
			nf.Calories = getFloat(nutriments, "energy") / 4.184 // convert kJ to kcal if needed
		}

		// Safely get macronutrients
		macro := &nf.Macronutrients
		macro.Protein = getFloat(nutriments, "proteins")
		macro.Carbohydrate = getFloat(nutriments, "carbohydrates")
		macro.Fat = getFloat(nutriments, "fat")
		macro.Fiber = getFloat(nutriments, "fiber")
		macro.Sugar = getFloat(nutriments, "sugars")

		// Map known vitamins and minerals if present
		vitamins := []string{"vitamin-a", "vitamin-c", "vitamin-d", "vitamin-e", "vitamin-k", "vitamin-b1", "vitamin-b2", "vitamin-b3", "vitamin-b6", "vitamin-b9", "vitamin-b12"}
		for _, v := range vitamins {
			if val := getFloat(nutriments, v); val > 0 {
				nf.Vitamins[v] = val
			}
		}

		minerals := []string{"calcium", "iron", "magnesium", "phosphorus", "potassium", "sodium", "zinc", "copper", "manganese", "selenium"}
		for _, m := range minerals {
			if val := getFloat(nutriments, m); val > 0 {
				nf.Minerals[m] = val
			}
		}
	}

	// Safely handle ingredients
	if ingredientsText := getString(productObj, "ingredients_text"); ingredientsText != "" {
		parts := splitAndTrim(ingredientsText, ",")
		for _, p := range parts {
			if p != "" {
				prod.Ingredients = append(prod.Ingredients, models.Ingredient{
					Name:        p,
					Amount:      0,     // default zero
					Unit:        "",    // default empty
					Percentage:  0,     // default zero
					IsActive:    false, // default false
					Description: "",    // default empty
				})
			}
		}
	}

	return prod
}

// splitAndTrim is a tiny helper
func splitAndTrim(s string, sep string) []string {
	var out []string
	for _, part := range strings.Split(s, sep) {
		t := strings.TrimSpace(part)
		if t != "" {
			out = append(out, t)
		}
	}
	return out
}
