//! Rust SDK for submitting listings to <https://stablecoin.hot> with an API
//! token created at <https://stablecoin.hot/developers/>.
//!
//! Homepage: <https://stablecoin.hot>
//! Source: <https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot>

use serde::Serialize;
use std::fmt;
use std::time::Duration;

pub const DEFAULT_BASE_URL: &str = "https://stablecoin.hot";
const USER_AGENT: &str = "stablecoin-hot-submit-rust/0.1.0";

#[derive(Debug, Clone, Default, Serialize)]
pub struct SubmissionPayload {
    pub name: String,
    pub tagline: String,
    pub website: String,
    pub categories: Vec<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub chains: Vec<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub stablecoins: Vec<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub country: Option<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub geo_focus: Vec<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub twitter: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub github: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub docs: Option<String>,
    pub contact_email: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub tier_requested: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub billing_period: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub payment_provider: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub featured_scope_slug: Option<String>,
}

impl SubmissionPayload {
    pub fn new(
        name: impl Into<String>,
        tagline: impl Into<String>,
        website: impl Into<String>,
        categories: impl IntoIterator<Item = impl Into<String>>,
        contact_email: impl Into<String>,
    ) -> Self {
        Self {
            name: name.into(),
            tagline: tagline.into(),
            website: website.into(),
            categories: categories.into_iter().map(Into::into).collect(),
            contact_email: contact_email.into(),
            ..Self::default()
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SubmitResult {
    pub redirect: String,
    pub submission_id: String,
}

#[derive(Debug, Clone)]
pub enum SubmitError {
    MissingToken,
    InvalidPayload(String),
    Network(String),
    Http { status: u16, code: String, body: String },
    InvalidResponse(String),
}

impl fmt::Display for SubmitError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            SubmitError::MissingToken => write!(f, "a stablecoin.hot API token is required"),
            SubmitError::InvalidPayload(msg) => write!(f, "invalid submission payload: {msg}"),
            SubmitError::Network(msg) => write!(f, "could not reach stablecoin.hot: {msg}"),
            SubmitError::Http { status, code, .. } => {
                write!(f, "submission failed: HTTP {status}: {code}")
            }
            SubmitError::InvalidResponse(msg) => write!(f, "invalid response: {msg}"),
        }
    }
}

impl std::error::Error for SubmitError {}

#[derive(Debug, Clone)]
pub struct SubmitClient {
    token: String,
    base_url: String,
    timeout: Duration,
}

impl SubmitClient {
    pub fn new(token: impl Into<String>) -> Result<Self, SubmitError> {
        let token = token.into().trim().to_string();
        if token.is_empty() {
            return Err(SubmitError::MissingToken);
        }
        Ok(Self {
            token,
            base_url: DEFAULT_BASE_URL.to_string(),
            timeout: Duration::from_secs(15),
        })
    }

    pub fn with_base_url(mut self, base_url: impl Into<String>) -> Self {
        self.base_url = base_url.into();
        self
    }

    pub fn with_timeout(mut self, timeout: Duration) -> Self {
        self.timeout = timeout;
        self
    }

    pub fn submit(&self, payload: &SubmissionPayload) -> Result<SubmitResult, SubmitError> {
        let url = format!(
            "{}/api/v1/submit",
            self.base_url.trim_end_matches('/')
        );
        let body = serde_json::to_string(payload)
            .map_err(|e| SubmitError::InvalidPayload(e.to_string()))?;
        let response = ureq::post(&url)
            .timeout(self.timeout)
            .set("Authorization", &format!("Bearer {}", self.token))
            .set("Content-Type", "application/json")
            .set("Accept", "application/json")
            .set("User-Agent", USER_AGENT)
            .send_string(&body);

        match response {
            Ok(resp) => {
                let status = resp.status();
                let text = resp
                    .into_string()
                    .map_err(|e| SubmitError::Network(e.to_string()))?;
                parse_success(status, &text)
            }
            Err(ureq::Error::Status(status, resp)) => {
                let text = resp.into_string().unwrap_or_default();
                let code = serde_json::from_str::<serde_json::Value>(&text)
                    .ok()
                    .and_then(|v| v.get("error").and_then(|e| e.as_str()).map(str::to_string))
                    .unwrap_or_else(|| format!("http_{status}"));
                Err(SubmitError::Http {
                    status,
                    code,
                    body: text,
                })
            }
            Err(ureq::Error::Transport(err)) => Err(SubmitError::Network(err.to_string())),
        }
    }
}

fn parse_success(status: u16, text: &str) -> Result<SubmitResult, SubmitError> {
    if !(200..300).contains(&status) {
        return Err(SubmitError::InvalidResponse(format!("HTTP {status}")));
    }
    let value: serde_json::Value = serde_json::from_str(text)
        .map_err(|e| SubmitError::InvalidResponse(format!("{e}: {text}")))?;
    let redirect = value
        .get("redirect")
        .and_then(|v| v.as_str())
        .filter(|s| !s.is_empty())
        .ok_or_else(|| SubmitError::InvalidResponse("missing redirect".to_string()))?
        .to_string();
    let submission_id = value
        .get("submission_id")
        .and_then(|v| v.as_str())
        .unwrap_or("")
        .to_string();
    Ok(SubmitResult {
        redirect,
        submission_id,
    })
}
