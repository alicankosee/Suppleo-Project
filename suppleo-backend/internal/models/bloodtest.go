package models

import (
	"time"

	"go.mongodb.org/mongo-driver/bson/primitive"
)

type BloodTestResult struct {
	ID              primitive.ObjectID        `bson:"_id,omitempty" json:"id"`
	UserID          primitive.ObjectID        `bson:"user_id" json:"user_id"`
	TestDate        time.Time                 `bson:"test_date" json:"test_date"`
	LabName         string                    `bson:"lab_name" json:"lab_name"`
	Values          map[string]float64        `bson:"values" json:"values"`
	Units           map[string]string         `bson:"units" json:"units"`
	ReferenceRanges map[string]ReferenceRange `bson:"reference_ranges" json:"reference_ranges"`
	Notes           string                    `bson:"notes" json:"notes"`
	DocumentURL     string                    `bson:"document_url" json:"document_url"`
	CreatedAt       time.Time                 `bson:"created_at" json:"created_at"`
	UpdatedAt       time.Time                 `bson:"updated_at" json:"updated_at"`
}

type ReferenceRange struct {
	Min    float64 `bson:"min" json:"min"`
	Max    float64 `bson:"max" json:"max"`
	Unit   string  `bson:"unit" json:"unit"`
	Gender string  `bson:"gender" json:"gender"`
	AgeMin int     `bson:"age_min" json:"age_min"`
	AgeMax int     `bson:"age_max" json:"age_max"`
}

type NutrientDeficiency struct {
	Nutrient        string  `bson:"nutrient" json:"nutrient"`
	CurrentValue    float64 `bson:"current_value" json:"current_value"`
	NormalMin       float64 `bson:"normal_min" json:"normal_min"`
	NormalMax       float64 `bson:"normal_max" json:"normal_max"`
	DeficiencyLevel string  `bson:"deficiency_level" json:"deficiency_level"`
	Recommendation  string  `bson:"recommendation" json:"recommendation"`
	Priority        int     `bson:"priority" json:"priority"`
}

type SupplementRecommendation struct {
	ProductID         primitive.ObjectID `bson:"product_id" json:"product_id"`
	Reason            string             `bson:"reason" json:"reason"`
	ExpectedBenefit   string             `bson:"expected_benefit" json:"expected_benefit"`
	Priority          int                `bson:"priority" json:"priority"`
	Dosage            string             `bson:"dosage" json:"dosage"`
	Duration          string             `bson:"duration" json:"duration"`
	Contraindications []string           `bson:"contraindications" json:"contraindications"`
}

type BloodTestAnalysis struct {
	Deficiencies    []string             `json:"deficiencies"`
	Recommendations []RecommendationItem `json:"recommendations"`
	Summary         string               `json:"summary"`
}
type RecommendationItem struct {
	Advice     string    `bson:"advice" json:"advice"`
	SearchTerm string    `bson:"search_term" json:"search_term"`
	Products   []Product `bson:"products" json:"products"`
}
