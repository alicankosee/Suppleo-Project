package services

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log"
	"net/http"
	"net/url"
	"os"
	"strconv"
	"strings"
	"time"

	"suppleo-backend/internal/repository"
)

// IngestionService periodically pulls product lists from OpenFoodFacts and stores them in MongoDB.
type IngestionService struct {
	productRepo       *repository.ProductRepository
	aiAnalysisService *AIAnalysisService
	httpClient        *http.Client
	interval          time.Duration
	pageSize          int
	categories        []string
}

// NewIngestionService constructs the ingestion service. It reads configuration from environment variables:
// INGEST_INTERVAL_HOURS (default 24), INGEST_PAGE_SIZE (default 100), INGEST_CATEGORIES (comma-separated)
func NewIngestionService(productRepo *repository.ProductRepository, aiService *AIAnalysisService) *IngestionService {
	intervalHours := 24
	if v := os.Getenv("INGEST_INTERVAL_HOURS"); v != "" {
		if i, err := strconv.Atoi(v); err == nil && i > 0 {
			intervalHours = i
		}
	}

	pageSize := 100
	if v := os.Getenv("INGEST_PAGE_SIZE"); v != "" {
		if i, err := strconv.Atoi(v); err == nil && i > 0 {
			pageSize = i
		}
	}

	cats := []string{"breakfast_cereals", "beverages", "supplements"}
	if v := os.Getenv("INGEST_CATEGORIES"); v != "" {
		parts := strings.Split(v, ",")
		var cleaned []string
		for _, p := range parts {
			t := strings.TrimSpace(p)
			if t != "" {
				cleaned = append(cleaned, t)
			}
		}
		if len(cleaned) > 0 {
			cats = cleaned
		}
	}

	return &IngestionService{
		productRepo:       productRepo,
		aiAnalysisService: aiService,
		httpClient: &http.Client{
			Timeout: 30 * time.Second,
		},
		interval:   time.Duration(intervalHours) * time.Hour,
		pageSize:   pageSize,
		categories: cats,
	}
}

func (s *IngestionService) Start(ctx context.Context) {
	// run once immediately
	s.runOnce(ctx)

	ticker := time.NewTicker(s.interval)
	defer ticker.Stop()

	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			s.runOnce(ctx)
		}
	}
}

func (s *IngestionService) runOnce(ctx context.Context) {
	log.Printf("[Ingestion] Starting ingestion run with categories: %v, pageSize: %d", s.categories, s.pageSize)
	totalProducts := 0
	totalProcessed := 0
	totalSkipped := 0
	totalCreated := 0

	for _, cat := range s.categories {
		log.Printf("[Ingestion] Processing category: %s", cat)
		select {
		case <-ctx.Done():
			log.Printf("[Ingestion] Context canceled, stopping ingestion")
			return
		default:
		}
		// build OFF search URL using cgi/search.pl
		// example: https://world.openfoodfacts.org/cgi/search.pl?action=process&tagtype_0=categories&tag_contains_0=contains&tag_0=breakfast_cereals&page_size=100&json=true
		vals := url.Values{}
		vals.Set("action", "process")
		vals.Set("tagtype_0", "categories")
		vals.Set("tag_contains_0", "contains")
		vals.Set("tag_0", cat)
		vals.Set("page_size", strconv.Itoa(s.pageSize))
		vals.Set("json", "true")

		u := fmt.Sprintf("https://world.openfoodfacts.org/cgi/search.pl?%s", vals.Encode())

		req, err := http.NewRequestWithContext(ctx, http.MethodGet, u, nil)
		if err != nil {
			log.Printf("[Ingestion] Error creating request for category %s: %v", cat, err)
			continue
		}

		log.Printf("[Ingestion] Fetching products for category %s from: %s", cat, u)
		resp, err := s.httpClient.Do(req)
		if err != nil {
			log.Printf("[Ingestion] Error fetching category %s: %v", cat, err)
			continue
		}
		body, err := io.ReadAll(resp.Body)
		resp.Body.Close()
		if err != nil {
			log.Printf("[Ingestion] Error reading response for category %s: %v", cat, err)
			continue
		}

		var parsed struct {
			Count    int                      `json:"count"`
			Products []map[string]interface{} `json:"products"`
		}
		if err := json.Unmarshal(body, &parsed); err != nil {
			log.Printf("[Ingestion] Error parsing category %s response: %v", cat, err)
			continue
		}

		log.Printf("[Ingestion] Found %d products in category %s", parsed.Count, cat)
		totalProducts += parsed.Count

		// For each product, try map and upsert
		for _, pjson := range parsed.Products {
			select {
			case <-ctx.Done():
				return
			default:
			}

			// require barcode
			barcode := ""
			if b, ok := pjson["code"].(string); ok {
				barcode = b
			}
			if barcode == "" {
				continue
			}

			// Fetch full product detail from OFF (the search results are partial)
			detailURL := fmt.Sprintf("https://world.openfoodfacts.org/api/v0/product/%s.json", url.PathEscape(barcode))
			dreq, err := http.NewRequestWithContext(ctx, http.MethodGet, detailURL, nil)
			if err != nil {
				log.Printf("[Ingestion] Error creating detail request for product %s: %v", barcode, err)
				continue
			}

			//log.Printf("[Ingestion] Fetching details for product %s", barcode)
			dresp, err := s.httpClient.Do(dreq)
			if err != nil {
				log.Printf("[Ingestion] Error fetching details for product %s: %v", barcode, err)
				continue
			}
			dbody, err := io.ReadAll(dresp.Body)
			dresp.Body.Close()
			if err != nil {
				log.Printf("[Ingestion] Error reading detail response for product %s: %v", barcode, err)
				continue
			}

			var raw map[string]interface{}
			if err := json.Unmarshal(dbody, &raw); err != nil {
				log.Printf("[Ingestion] Error parsing detail response for product %s: %v", barcode, err)
				continue
			}

			prod := mapOpenFoodFactsToProduct(raw, barcode)
			if prod == nil {
				log.Printf("[Ingestion] Failed to map product %s from OpenFoodFacts data", barcode)
				continue
			}

			// upsert: if exists skip, else create. (Simple behavior to avoid overwriting)
			if _, err := s.productRepo.GetByBarcode(ctx, barcode); err == nil {
				// product exists -> skip (silent)
				totalSkipped++
				continue
			}

			// Calculate health score with AI before persisting
			if s.aiAnalysisService != nil && len(prod.Ingredients) > 0 {
				if score, err := s.aiAnalysisService.AnalyzeIngredients(ctx, prod.Ingredients); err == nil {
					prod.HealthScore = float64(score)
				}
				// If AI fails, we still save the product with score 0
			}

			// create
			if err := s.productRepo.Create(ctx, prod); err != nil {
				log.Printf("[Ingestion] Error creating product %s: %v", barcode, err)
				continue
			}
			totalCreated++
			log.Printf("[Ingestion] Successfully created product %s", barcode)

			totalProcessed++
			if totalProcessed%10 == 0 {
				log.Printf("[Ingestion] Progress: processed %d products, created %d, skipped %d",
					totalProcessed, totalCreated, totalSkipped)
			}

			// be gentle to the API
			time.Sleep(100 * time.Millisecond)
		}
	}

	log.Printf("[Ingestion] Completed ingestion run. Total products found: %d, Processed: %d, Created: %d, Skipped: %d",
		totalProducts, totalProcessed, totalCreated, totalSkipped)
}
