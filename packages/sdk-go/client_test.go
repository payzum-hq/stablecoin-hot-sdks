package stablecoinhot

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestSubmitSuccess(t *testing.T) {
	var seenAuth string
	var seenBody map[string]any
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/api/v1/submit" {
			t.Errorf("unexpected path %s", r.URL.Path)
		}
		seenAuth = r.Header.Get("Authorization")
		if err := json.NewDecoder(r.Body).Decode(&seenBody); err != nil {
			t.Errorf("decode body: %v", err)
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}`))
	}))
	defer srv.Close()

	client, err := NewClient("sh_dir_test")
	if err != nil {
		t.Fatal(err)
	}
	client.BaseURL = srv.URL
	res, err := client.Submit(context.Background(), SubmissionPayload{
		Name: "Acme", Tagline: "Pay bills with USDC.", Website: "https://acme.test",
		Categories: []string{"payments"}, Chains: []string{"base"},
		Stablecoins: []string{"usdc"}, Country: String("AR"),
		ContactEmail: "founder@acme.test", TierRequested: "free",
	})
	if err != nil {
		t.Fatal(err)
	}
	if res.Redirect != "/directory/submit/thanks/" || res.SubmissionID != "sub_1" {
		t.Fatalf("unexpected result: %+v", res)
	}
	if seenAuth != "Bearer sh_dir_test" {
		t.Fatalf("unexpected auth header: %q", seenAuth)
	}
	if seenBody["name"] != "Acme" || seenBody["contact_email"] != "founder@acme.test" {
		t.Fatalf("unexpected payload: %+v", seenBody)
	}
}

func TestSubmitAPIError(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusTooManyRequests)
		_, _ = w.Write([]byte(`{"error":"rate_limited"}`))
	}))
	defer srv.Close()

	client, _ := NewClient("sh_dir_test")
	client.BaseURL = srv.URL
	_, err := client.Submit(context.Background(), SubmissionPayload{Name: "Acme"})
	var apiErr *APIError
	if !errors.As(err, &apiErr) {
		t.Fatalf("expected APIError, got %v", err)
	}
	if apiErr.StatusCode != http.StatusTooManyRequests || apiErr.Code != "rate_limited" {
		t.Fatalf("unexpected error: %+v", apiErr)
	}
}

func TestNewClientRequiresToken(t *testing.T) {
	if _, err := NewClient("  "); err == nil {
		t.Fatal("expected error for empty token")
	}
}
