package models

import (
	"time"

	"go.mongodb.org/mongo-driver/bson/primitive"
)

type User struct {
	ID            primitive.ObjectID   `bson:"_id,omitempty" json:"id"`
	Email         string               `bson:"email" json:"email"`
	Username      string               `bson:"username" json:"username"`
	PasswordHash  string               `bson:"password_hash" json:"-"`
	FirstName     string               `bson:"first_name" json:"first_name"`
	LastName      string               `bson:"last_name" json:"last_name"`
	Age           int                  `bson:"age" json:"age"`
	Gender        string               `bson:"gender" json:"gender"`
	Weight        float64              `bson:"weight" json:"weight"`
	Height        float64              `bson:"height" json:"height"`
	ActivityLevel string               `bson:"activity_level" json:"activity_level"`
	Goals         []string             `bson:"goals" json:"goals"`
	BloodTests    []BloodTest          `bson:"blood_tests" json:"blood_tests"`
	Favorites     []primitive.ObjectID `bson:"favorites" json:"favorites"`
	CreatedAt     time.Time            `bson:"created_at" json:"created_at"`
	UpdatedAt     time.Time            `bson:"updated_at" json:"updated_at"`
}

type BloodTest struct {
	ID        primitive.ObjectID `bson:"_id,omitempty" json:"id"`
	TestDate  time.Time          `bson:"test_date" json:"test_date"`
	Values    map[string]float64 `bson:"values" json:"values"`
	Unit      string             `bson:"unit" json:"unit"`
	LabName   string             `bson:"lab_name" json:"lab_name"`
	Notes     string             `bson:"notes" json:"notes"`
	CreatedAt time.Time          `bson:"created_at" json:"created_at"`
}

type UserProfile struct {
	UserID          primitive.ObjectID `bson:"user_id" json:"user_id"`
	Deficiencies    []Deficiency       `bson:"deficiencies" json:"deficiencies"`
	Recommendations []Recommendation   `bson:"recommendations" json:"recommendations"`
	LastAnalysis    time.Time          `bson:"last_analysis" json:"last_analysis"`
	UpdatedAt       time.Time          `bson:"updated_at" json:"updated_at"`
}

type Deficiency struct {
	Nutrient       string  `bson:"nutrient" json:"nutrient"`
	Level          float64 `bson:"level" json:"level"`
	NormalMin      float64 `bson:"normal_min" json:"normal_min"`
	NormalMax      float64 `bson:"normal_max" json:"normal_max"`
	Severity       string  `bson:"severity" json:"severity"` // mild, moderate, severe
	Recommendation string  `bson:"recommendation" json:"recommendation"`
}

type Recommendation struct {
	ProductID       primitive.ObjectID `bson:"product_id" json:"product_id"`
	Reason          string             `bson:"reason" json:"reason"`
	Priority        int                `bson:"priority" json:"priority"`
	ExpectedBenefit string             `bson:"expected_benefit" json:"expected_benefit"`
}
