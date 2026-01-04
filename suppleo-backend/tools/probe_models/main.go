package main

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log"
	"net/http"
	"os"
	"strings"
	"time"

	"suppleo-backend/internal/config"

	"golang.org/x/oauth2"
	"golang.org/x/oauth2/google"
)

func main() {
	cfg := config.LoadConfig()
	if cfg.GCPProjectID == "" || cfg.GCPLocation == "" {
		log.Fatalf("GCP_PROJECT_ID and GCP_LOCATION must be set")
	}

	testModels := []string{
		"gemini-1.5-flash-002",
		"gemini-1.5-pro-002",
		"gemini-1.5-flash-001",
		"gemini-1.5-pro-001",
		"gemini-1.5-flash",
		"gemini-1.5-pro",
		"gemini-2.0-flash-exp",
		"gemini-1.0-pro-002",
		"gemini-1.0-pro-001",
		"gemini-1.0-pro",
		"gemini-pro",
		"text-bison@002",
		"text-bison@001",
		"text-bison",
	}

	client, err := buildOAuthClient(cfg.GoogleCredentialsFile)
	if err != nil {
		log.Fatalf("auth failed: %v", err)
	}

	fmt.Printf("Testing models in project=%s, location=%s\n\n", cfg.GCPProjectID, cfg.GCPLocation)

	for _, modelName := range testModels {
		testModel(client, cfg.GCPProjectID, cfg.GCPLocation, modelName)
		time.Sleep(500 * time.Millisecond)
	}
}

func testModel(client *http.Client, projectID, location, modelName string) {
	endpoint := fmt.Sprintf("https://%s-aiplatform.googleapis.com/v1/projects/%s/locations/%s/publishers/google/models/%s:generateContent",
		location, projectID, location, modelName,
	)

	payload := map[string]interface{}{
		"contents": []map[string]interface{}{
			{
				"role":  "user",
				"parts": []map[string]string{{"text": "Hello"}},
			},
		},
		"generationConfig": map[string]interface{}{
			"maxOutputTokens": 10,
			"temperature":     0.0,
		},
	}

	body, _ := json.Marshal(payload)
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	req, _ := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(body))
	req.Header.Set("Content-Type", "application/json")

	resp, err := client.Do(req)
	if err != nil {
		fmt.Printf("❌ %s: request failed\n", modelName)
		return
	}
	defer resp.Body.Close()

	respBody, _ := io.ReadAll(resp.Body)

	switch resp.StatusCode {
	case 200:
		fmt.Printf("✅ %s: WORKS\n", modelName)
	case 404:
		fmt.Printf("❌ %s: NOT FOUND\n", modelName)
	case 403:
		fmt.Printf("❌ %s: FORBIDDEN\n", modelName)
	case 400:
		var errResp struct {
			Error struct {
				Message string `json:"message"`
			} `json:"error"`
		}
		json.Unmarshal(respBody, &errResp)
		msg := errResp.Error.Message
		if len(msg) > 80 {
			msg = msg[:80] + "..."
		}
		fmt.Printf("❌ %s: BAD REQUEST - %s\n", modelName, msg)
	default:
		fmt.Printf("❌ %s: HTTP %d\n", modelName, resp.StatusCode)
	}
}

func buildOAuthClient(credentialsPath string) (*http.Client, error) {
	scopes := []string{"https://www.googleapis.com/auth/cloud-platform"}
	var creds *google.Credentials
	var err error
	if path := strings.TrimSpace(credentialsPath); path != "" {
		data, readErr := os.ReadFile(path)
		if readErr != nil {
			return nil, fmt.Errorf("failed to read credentials: %w", readErr)
		}
		creds, err = google.CredentialsFromJSON(oauth2.NoContext, data, scopes...)
		if err != nil {
			return nil, fmt.Errorf("failed to load credentials: %w", err)
		}
	} else {
		creds, err = google.FindDefaultCredentials(oauth2.NoContext, scopes...)
		if err != nil {
			return nil, fmt.Errorf("failed to find default credentials: %w", err)
		}
	}
	client := oauth2.NewClient(oauth2.NoContext, creds.TokenSource)
	client.Timeout = 15 * time.Second
	return client, nil
}
