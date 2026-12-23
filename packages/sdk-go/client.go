// Package stablecoinhot is the Go SDK for submitting listings to
// https://stablecoin.hot via an API token.
//
// Homepage: https://stablecoin.hot
// Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
package stablecoinhot

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"
)

const (
	DefaultBaseURL = "https://stablecoin.hot"
	userAgent      = "stablecoin-hot-submit-go/0.1.0"
	maxBodyBytes   = 1 << 20
)

// SubmissionPayload matches the JSON contract of POST /api/v1/submit.
type SubmissionPayload struct {
	Name              string   `json:"name"`
	Tagline           string   `json:"tagline"`
	Website           string   `json:"website"`
	Categories        []string `json:"categories"`
	Chains            []string `json:"chains,omitempty"`
	Stablecoins       []string `json:"stablecoins,omitempty"`
	Country           *string  `json:"country"`
	GeoFocus          []string `json:"geo_focus,omitempty"`
	Twitter           *string  `json:"twitter"`
	GitHub            *string  `json:"github"`
	Docs              *string  `json:"docs"`
	ContactEmail      string   `json:"contact_email"`
	TierRequested     string   `json:"tier_requested,omitempty"`
	BillingPeriod     string   `json:"billing_period,omitempty"`
	PaymentProvider   *string  `json:"payment_provider,omitempty"`
	FeaturedScopeSlug *string  `json:"featured_scope_slug,omitempty"`
}

func String(v string) *string { return &v }

// SubmitResult is returned on a successful submission.
type SubmitResult struct {
	Redirect     string `json:"redirect"`
	SubmissionID string `json:"submission_id"`
}

// APIError is returned when the API responds with a non-2xx status.
type APIError struct {
	StatusCode int
	Code       string
	Issues     []json.RawMessage
	Body       []byte
}

func (e *APIError) Error() string {
	return fmt.Sprintf("stablecoin.hot submit failed: HTTP %d: %s", e.StatusCode, e.Code)
}

// Client submits listings with a bearer token created at
// https://stablecoin.hot/developers/.
type Client struct {
	Token      string
	BaseURL    string
	HTTPClient *http.Client
}

// NewClient creates a client for the default API host. Pass a custom
// BaseURL (for example an httptest server) when testing.
func NewClient(token string) (*Client, error) {
	token = strings.TrimSpace(token)
	if token == "" {
		return nil, errors.New("stablecoin.hot API token is required")
	}
	return &Client{
		Token:      token,
		BaseURL:    DefaultBaseURL,
		HTTPClient: &http.Client{Timeout: 15 * time.Second},
	}, nil
}

// Submit calls POST /api/v1/submit. It does not retry failed submissions.
func (c *Client) Submit(ctx context.Context, payload SubmissionPayload) (*SubmitResult, error) {
	body, err := json.Marshal(payload)
	if err != nil {
		return nil, fmt.Errorf("encode submission payload: %w", err)
	}
	base := strings.TrimRight(c.BaseURL, "/")
	if base == "" {
		base = DefaultBaseURL
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, base+"/api/v1/submit", bytes.NewReader(body))
	if err != nil {
		return nil, fmt.Errorf("create request: %w", err)
	}
	req.Header.Set("Authorization", "Bearer "+c.Token)
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Accept", "application/json")
	req.Header.Set("User-Agent", userAgent)

	client := c.HTTPClient
	if client == nil {
		client = &http.Client{Timeout: 15 * time.Second}
	}
	res, err := client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("stablecoin.hot request failed: %w", err)
	}
	defer res.Body.Close()
	raw, readErr := io.ReadAll(io.LimitReader(res.Body, maxBodyBytes))
	if readErr != nil {
		return nil, fmt.Errorf("read response: %w", readErr)
	}
	return decodeResponse(res.StatusCode, raw)
}

// decodeResponse maps an HTTP status and body to a SubmitResult or *APIError.
func decodeResponse(status int, raw []byte) (*SubmitResult, error) {
	if status < 200 || status >= 300 {
		var errBody struct {
			Error  string            `json:"error"`
			Issues []json.RawMessage `json:"issues"`
		}
		// A non-JSON error body (proxy HTML page, empty 502) is expected;
		// the status-derived code below covers it and Body keeps the raw text.
		_ = json.Unmarshal(raw, &errBody)
		code := errBody.Error
		if code == "" {
			code = fmt.Sprintf("http_%d", status)
		}
		return nil, &APIError{
			StatusCode: status,
			Code:       code,
			Issues:     errBody.Issues,
			Body:       raw,
		}
	}

	var result SubmitResult
	if err := json.Unmarshal(raw, &result); err != nil || result.Redirect == "" {
		return nil, &APIError{
			StatusCode: status,
			Code:       "invalid_response",
			Body:       raw,
		}
	}
	return &result, nil
}
