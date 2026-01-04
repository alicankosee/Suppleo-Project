package services

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"regexp"
	"strings"
	"time"

	"suppleo-backend/internal/config"
	"suppleo-backend/internal/models"

	"golang.org/x/oauth2"
	"golang.org/x/oauth2/google"
)

type AIAnalysisService struct {
	productRepo ProductRepository
	userRepo    UserRepository
	cache       CacheService
	cfg         *config.Config
}

func NewAIService(cfg *config.Config, productRepo ProductRepository, userRepo UserRepository, cache CacheService) *AIAnalysisService {
	return &AIAnalysisService{
		productRepo: productRepo,
		userRepo:    userRepo,
		cache:       cache,
		cfg:         cfg,
	}
}

func (s *AIAnalysisService) AnalyzeProductIngredients(ctx context.Context, product *models.Product) (*models.Product, error) {
	// Delegate to AnalyzeIngredients which returns an integer score
	ing := product.Ingredients
	score, err := s.AnalyzeIngredients(ctx, ing)
	if err != nil {
		return nil, err
	}
	product.HealthScore = float64(score)
	return product, nil
}

func (s *AIAnalysisService) AnalyzeIngredients(ctx context.Context, ingredients []models.Ingredient) (int, error) {
	if s.cfg == nil {
		return 0, errors.New("config not provided to AIAnalysisService")
	}
	if s.cfg.GCPProjectID == "" || s.cfg.GCPLocation == "" {
		return 0, errors.New("Vertex AI not configured: set GCP_PROJECT_ID and GCP_LOCATION")
	}
	model := s.cfg.GeminiModel
	if model == "" {
		model = "gemini-2.0-flash-exp"
	}

	var parts []string
	for _, ing := range ingredients {
		if ing.Name == "" {
			continue
		}
		parts = append(parts, ing.Name)
	}
	ingText := ""
	if len(parts) > 0 {
		ingText = strings.Join(parts, ", ")
	} else {
		ingText = "(no ingredient list provided)"
	}

	// Build prompt, inserting the ingredient list
	prompt := fmt.Sprintf(`Role: You are an expert nutritionist and food chemist specializing in dietary supplements.

Task: I will provide a list of ingredients for a supplement product. Analyze this list.

Evaluation Criteria:
1.  **Main Component Quality:** Bioavailability of active ingredients (e.g., magnesium citrate vs. oxide).
2.  **Fillers:** Are there unnecessary fillers or anti-caking agents (magnesium stearate, silicon dioxide)?
3.  **Artificial Additives:** Are there artificial sweeteners (aspartame, sucralose), colorings, or preservatives?
4.  **Overall Synergy:** Do the ingredients support each other, or are the dosages nonsensical?

Required Output Format:
Based on your analysis, determine a health score from 0 (Very Poor) to 100 (Excellent). Respond ONLY with the following JSON format. Do not add any explanatory text or pre-chat.

{
  "score": <integer between 0 and 100>,
  "analysis": "<A brief, 1-2 sentence technical justification for why you gave this score.>"
}

Ingredient List:
%s`, ingText)

	// Vertex AI endpoint for public Google models
	endpoint := fmt.Sprintf("https://%s-aiplatform.googleapis.com/v1/projects/%s/locations/%s/publishers/google/models/%s:generateContent",
		s.cfg.GCPLocation, s.cfg.GCPProjectID, s.cfg.GCPLocation, model,
	)

	// Vertex expects contents/parts and generationConfig similar to Gemini
	reqBody := map[string]interface{}{
		"contents": []map[string]interface{}{
			{
				"role":  "user",
				"parts": []map[string]string{{"text": prompt}},
			},
		},
		// generation options inside generationConfig
		"generationConfig": map[string]interface{}{
			"maxOutputTokens": 300,
			"temperature":     0.0,
			"topP":            0.95,
			"topK":            40,
		},
	}
	buf := &bytes.Buffer{}
	if err := json.NewEncoder(buf).Encode(reqBody); err != nil {
		return 0, fmt.Errorf("failed to encode request: %w", err)
	}

	httpReq, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, buf)
	if err != nil {
		return 0, fmt.Errorf("failed to create request: %w", err)
	}
	httpReq.Header.Set("Content-Type", "application/json")

	client, err := s.vertexHTTPClient(ctx)
	if err != nil {
		return 0, err
	}
	resp, err := client.Do(httpReq)
	if err != nil {
		return 0, fmt.Errorf("request to Vertex AI failed: %w", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		// read body for debugging info
		b, _ := io.ReadAll(resp.Body)
		return 0, fmt.Errorf("vertex AI returned status %d: %s", resp.StatusCode, string(b))
	}

	// Decode into structured Vertex response and extract text
	var vresp struct {
		Candidates []struct {
			Content struct {
				Parts []struct {
					Text string `json:"text"`
				} `json:"parts"`
			} `json:"content"`
		} `json:"candidates"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&vresp); err != nil {
		return 0, fmt.Errorf("failed to decode Vertex response: %w", err)
	}
	for _, c := range vresp.Candidates {
		for _, p := range c.Content.Parts {
			if score := extractScoreFromText(p.Text); score >= 0 {
				return score, nil
			}
		}
	}

	return 0, errors.New("could not extract score from Vertex model response")
}

func (s *AIAnalysisService) AnalyzeBloodTest(ctx context.Context, userID string, bloodTest *models.BloodTest) ([]*models.NutrientDeficiency, error) {
	return []*models.NutrientDeficiency{}, nil
}

func (s *AIAnalysisService) GenerateSupplementRecommendations(ctx context.Context, userID string, deficiencies []*models.NutrientDeficiency) ([]*models.SupplementRecommendation, error) {
	return []*models.SupplementRecommendation{}, nil
}

func (s *AIAnalysisService) CalculateHealthScore(ctx context.Context, product *models.Product) float64 {
	return product.HealthScore
}

func (s *AIAnalysisService) vertexHTTPClient(ctx context.Context) (*http.Client, error) {
	scopes := []string{"https://www.googleapis.com/auth/cloud-platform"}
	var creds *google.Credentials
	var err error
	if path := strings.TrimSpace(s.cfg.GoogleCredentialsFile); path != "" {
		data, readErr := os.ReadFile(path)
		if readErr != nil {
			return nil, fmt.Errorf("failed to read GOOGLE_APPLICATION_CREDENTIALS file: %w", readErr)
		}
		creds, err = google.CredentialsFromJSON(ctx, data, scopes...)
		if err != nil {
			return nil, fmt.Errorf("failed to load credentials from JSON: %w", err)
		}
	} else {
		creds, err = google.FindDefaultCredentials(ctx, scopes...)
		if err != nil {
			return nil, fmt.Errorf("failed to find default Google credentials: %w", err)
		}
	}
	client := oauth2.NewClient(ctx, creds.TokenSource)
	client.Timeout = 30 * time.Second
	return client, nil
}

func (s *AIAnalysisService) AnalyzeBloodTestImage(ctx context.Context, fileData []byte, mimeType string) (*models.BloodTestAnalysis, error) {
	if s.cfg == nil {
		return nil, errors.New("config not provided to AIAnalysisService")
	}
	if s.cfg.GCPProjectID == "" || s.cfg.GCPLocation == "" {
		return nil, errors.New("Vertex AI not configured: set GCP_PROJECT_ID and GCP_LOCATION")
	}
	model := s.cfg.GeminiModel
	if model == "" {
		model = "gemini-2.0-flash-exp"
	}

	prompt := `Role: You are an expert hematologist and nutritionist.
Task: Analyze the attached blood test report image. Extract the test results, compare them with standard reference ranges, and identify deficiencies.

CRITICAL RULES:
1. Return ONLY a single JSON object as the raw response. Do NOT include markdown, explanatory text, or any additional content.
2. Keep the JSON keys in English exactly: "deficiencies", "recommendations", "summary".
3. All values/content INSIDE the JSON must be in TURKISH.

SPECIFIC STRUCTURE REQUIREMENTS:
- "deficiencies": an array of Turkish strings naming detected deficiencies (e.g. "Vitamin D Eksikliği", "Demir Eksikliği").
- "recommendations": an array of objects. Each object MUST have the following fields:
	- "advice": a full Turkish sentence advising the user (e.g. "D3 vitamini takviyesi alınması önerilir.")
	- "search_term": a short English/Turkish keyword to use for product search (e.g. "Vitamin D3", "Iron", "B12").
	Example recommendation object: {"advice": "D3 vitamini takviyesi alınması önerilir.", "search_term": "Vitamin D3"}
- "summary": a concise Turkish medical summary addressed to the patient.

Example full JSON (only for format reference, output must follow this exactly and be in Turkish for values):
{
	"deficiencies": ["Vitamin D Eksikliği", "Demir Eksikliği"],
	"recommendations": [
		{"advice": "D3 vitamini takviyesi alınması önerilir.", "search_term": "Vitamin D3"},
		{"advice": "Oral demir takviyesi ve demir açısından zengin diyet önerilir.", "search_term": "Iron"}
	],
	"summary": "Sonuçların profesyonel, anlaşılır ve kısa bir Türkçe tıbbi özeti."
}

ADDITIONAL IMPORTANT RULE (search_term language):
The "search_term" MUST be a short, technical keyword in ENGLISH to ensure reliable database/product matching (for example, use "Iron" instead of "Demir", "Folic Acid" instead of "Folat", "Vitamin D3" instead of "D Vitamini"). The "advice" field MUST remain a natural Turkish sentence.

Return only the single JSON object that follows these rules. Do not output anything else.
`

	// Vertex AI endpoint for configured Gemini model
	endpoint := fmt.Sprintf("https://%s-aiplatform.googleapis.com/v1/projects/%s/locations/%s/publishers/google/models/%s:generateContent",
		s.cfg.GCPLocation, s.cfg.GCPProjectID, s.cfg.GCPLocation, model,
	)

	// Encode fileData as base64
	b64data := base64.StdEncoding.EncodeToString(fileData)

	// Build request body with proper structure for Vertex AI
	type TextPart struct {
		Text string `json:"text"`
	}
	type InlineDataPart struct {
		InlineData struct {
			MimeType string `json:"mimeType"`
			Data     string `json:"data"`
		} `json:"inlineData"`
	}
	type Content struct {
		Role  string        `json:"role"`
		Parts []interface{} `json:"parts"`
	}
	type GenerationConfig struct {
		MaxOutputTokens int     `json:"maxOutputTokens"`
		Temperature     float32 `json:"temperature"`
		TopP            float32 `json:"topP"`
		TopK            int     `json:"topK"`
	}
	type VertexRequest struct {
		Contents         []Content        `json:"contents"`
		GenerationConfig GenerationConfig `json:"generationConfig"`
	}

	textPart := TextPart{Text: prompt}
	imagePart := InlineDataPart{}
	imagePart.InlineData.MimeType = mimeType
	imagePart.InlineData.Data = b64data

	reqBody := VertexRequest{
		Contents: []Content{
			{
				Role: "user",
				Parts: []interface{}{
					textPart,
					imagePart,
				},
			},
		},
		GenerationConfig: GenerationConfig{
			MaxOutputTokens: 500,
			Temperature:     0.2,
			TopP:            0.95,
			TopK:            40,
		},
	}

	buf := &bytes.Buffer{}
	if err := json.NewEncoder(buf).Encode(reqBody); err != nil {
		return nil, fmt.Errorf("failed to encode request: %w", err)
	}

	httpReq, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, buf)
	if err != nil {
		return nil, fmt.Errorf("failed to create request: %w", err)
	}
	httpReq.Header.Set("Content-Type", "application/json")

	client, err := s.vertexHTTPClient(ctx)
	if err != nil {
		return nil, err
	}
	resp, err := client.Do(httpReq)
	if err != nil {
		return nil, fmt.Errorf("request to Vertex AI failed: %w", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		b, _ := io.ReadAll(resp.Body)
		return nil, fmt.Errorf("vertex AI returned status %d: %s", resp.StatusCode, string(b))
	}

	// Decode Vertex response and extract analysis JSON
	var vresp struct {
		Candidates []struct {
			Content struct {
				Parts []struct {
					Text string `json:"text"`
				} `json:"parts"`
			} `json:"content"`
		} `json:"candidates"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&vresp); err != nil {
		return nil, fmt.Errorf("failed to decode Vertex response: %w", err)
	}

	// Extract and parse the JSON response
	var lastErr error
	var lastRawText string
	for _, c := range vresp.Candidates {
		for _, p := range c.Content.Parts {
			text := strings.TrimSpace(p.Text)
			lastRawText = text

			// Clean up Markdown code blocks (```json ... ```)
			text = strings.TrimPrefix(text, "```json")
			text = strings.TrimPrefix(text, "```")
			text = strings.TrimSuffix(text, "```")
			text = strings.TrimSpace(text)

			// Find the JSON object: first { to last }
			startIdx := strings.Index(text, "{")
			endIdx := strings.LastIndex(text, "}")
			if startIdx >= 0 && endIdx > startIdx {
				text = text[startIdx : endIdx+1]
			}
			text = strings.TrimSpace(text)

			// Try to unmarshal
			var analysis models.BloodTestAnalysis
			if err := json.Unmarshal([]byte(text), &analysis); err == nil {
				return &analysis, nil
			}
			lastErr = err
		}
	}

	// If we got here, no valid JSON was found. Return debug info.
	if lastErr != nil {
		return nil, fmt.Errorf("failed to parse JSON from Vertex response. Raw text: %q, Parse error: %w", lastRawText, lastErr)
	}
	return nil, errors.New("could not extract valid JSON from Vertex model response")

}

func extractScoreFromText(s string) int {
	s = strings.TrimSpace(s)
	if s == "" {
		return -1
	}
	// Look for inline JSON score field
	re := regexp.MustCompile(`\{\s*\"score\"\s*:\s*(\d{1,3})`)
	m := re.FindStringSubmatch(s)
	if len(m) >= 2 {
		var score int
		fmt.Sscanf(m[1], "%d", &score)
		if score < 0 {
			score = 0
		}
		if score > 100 {
			score = 100
		}
		return score
	}
	return -1
}
