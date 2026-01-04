package main

import (
	"context"
	"fmt"
	"log"
	"time"

	"suppleo-backend/internal/config"
	"suppleo-backend/internal/models"
	"suppleo-backend/internal/services"
)

func main() {
	cfg := config.LoadConfig()
	// We can pass nil for repos/cache because AnalyzeIngredients only needs cfg and doesn't use repos.
	ai := services.NewAIService(cfg, nil, nil, nil)

	ingredients := []models.Ingredient{
		{Name: "Magnesium citrate"},
		{Name: "Magnesium oxide"},
		{Name: "Magnesium stearate"},
		{Name: "Microcrystalline cellulose"},
	}

	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()

	score, err := ai.AnalyzeIngredients(ctx, ingredients)
	if err != nil {
		log.Fatalf("AI analyze failed: %v", err)
	}
	fmt.Printf("Score: %d\n", score)
}
