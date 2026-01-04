package models

import (
	"time"

	"go.mongodb.org/mongo-driver/bson/primitive"
)

type Product struct {
	ID             primitive.ObjectID `bson:"_id,omitempty" json:"id"`
	Barcode        string             `bson:"barcode" json:"barcode"`
	Name           string             `bson:"name" json:"name"`
	Brand          string             `bson:"brand" json:"brand"`
	Category       string             `bson:"category" json:"category"`
	Description    string             `bson:"description" json:"description"`
	Ingredients    []Ingredient       `bson:"ingredients" json:"ingredients"`
	NutritionFacts NutritionFacts     `bson:"nutrition_facts" json:"nutrition_facts"`
	HealthScore    float64            `bson:"health_score" json:"health_score"`
	AverageRating  float64            `bson:"average_rating" json:"average_rating"`
	ReviewCount    int                `bson:"review_count" json:"review_count"`
	ImageURL       string             `bson:"image_url" json:"image_url"`
	CreatedAt      time.Time          `bson:"created_at" json:"created_at"`
	UpdatedAt      time.Time          `bson:"updated_at" json:"updated_at"`
}

type Ingredient struct {
	Name        string  `bson:"name" json:"name"`
	Amount      float64 `bson:"amount" json:"amount"`
	Unit        string  `bson:"unit" json:"unit"`
	Percentage  float64 `bson:"percentage" json:"percentage"`
	IsActive    bool    `bson:"is_active" json:"is_active"`
	Description string  `bson:"description" json:"description"`
}

type NutritionFacts struct {
	ServingSize    string                 `bson:"serving_size" json:"serving_size"`
	Calories       float64                `bson:"calories" json:"calories"`
	Macronutrients Macronutrients         `bson:"macronutrients" json:"macronutrients"`
	Vitamins       map[string]float64     `bson:"vitamins" json:"vitamins"`
	Minerals       map[string]float64     `bson:"minerals" json:"minerals"`
	Other          map[string]interface{} `bson:"other" json:"other"`
}

type Macronutrients struct {
	Protein      float64 `bson:"protein" json:"protein"`
	Carbohydrate float64 `bson:"carbohydrate" json:"carbohydrate"`
	Fat          float64 `bson:"fat" json:"fat"`
	Fiber        float64 `bson:"fiber" json:"fiber"`
	Sugar        float64 `bson:"sugar" json:"sugar"`
}
