use std::io::{Read, Write};
use std::net::TcpListener;
use std::thread;
use std::time::Duration;

use stablecoin_hot_submit::{SubmissionPayload, SubmitClient, SubmitError};

fn spawn_server(response: &'static str, status_line: &'static str) -> (String, thread::JoinHandle<String>) {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap();
    let handle = thread::spawn(move || {
        let (mut stream, _) = listener.accept().unwrap();
        stream.set_read_timeout(Some(Duration::from_millis(200))).unwrap();
        let mut data = Vec::new();
        let mut buf = [0u8; 4096];
        loop {
            match stream.read(&mut buf) {
                Ok(0) => break,
                Ok(n) => {
                    data.extend_from_slice(&buf[..n]);
                    if let Some(pos) = data.windows(4).position(|w| w == b"\r\n\r\n") {
                        let header = String::from_utf8_lossy(&data[..pos]);
                        let content_len = header
                            .lines()
                            .find_map(|line| {
                                let (k, v) = line.split_once(':')?;
                                if k.eq_ignore_ascii_case("content-length") {
                                    v.trim().parse::<usize>().ok()
                                } else {
                                    None
                                }
                            })
                            .unwrap_or(0);
                        if data.len() >= pos + 4 + content_len {
                            break;
                        }
                    }
                }
                Err(_) => break,
            }
        }
        let req = String::from_utf8_lossy(&data).to_string();
        let response = format!(
            "{status_line}\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}",
            response.len(),
            response
        );
        stream.write_all(response.as_bytes()).unwrap();
        req
    });
    (format!("http://{addr}"), handle)
}

#[test]
fn submits_with_bearer_token() {
    let (base, handle) = spawn_server(
        r#"{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}"#,
        "HTTP/1.1 200 OK",
    );
    let client = SubmitClient::new("sh_dir_test")
        .unwrap()
        .with_base_url(base)
        .with_timeout(Duration::from_secs(5));
    let result = client
        .submit(&SubmissionPayload::new(
            "Acme",
            "Pay bills with USDC.",
            "https://acme.test",
            ["payments"],
            "founder@acme.test",
        ))
        .unwrap();
    assert_eq!(result.redirect, "/directory/submit/thanks/");
    assert_eq!(result.submission_id, "sub_1");
    let request = handle.join().unwrap();
    assert!(request.starts_with("POST /api/v1/submit "));
    assert!(request.contains("Authorization: Bearer sh_dir_test"));
    assert!(request.contains("\"name\":\"Acme\""));
}

#[test]
fn maps_http_errors() {
    let (base, handle) = spawn_server(r#"{"error":"rate_limited"}"#, "HTTP/1.1 429 Too Many Requests");
    let client = SubmitClient::new("sh_dir_test").unwrap().with_base_url(base);
    let err = client
        .submit(&SubmissionPayload::new(
            "Acme",
            "x",
            "https://acme.test",
            ["payments"],
            "a@acme.test",
        ))
        .unwrap_err();
    assert!(matches!(err, SubmitError::Http { status: 429, ref code, .. } if code == "rate_limited"));
    let _ = handle.join();
}

#[test]
fn requires_token() {
    assert!(matches!(SubmitClient::new("  "), Err(SubmitError::MissingToken)));
}

#[test]
fn rejects_success_without_redirect() {
    let (base, handle) = spawn_server(r#"{"ok":true}"#, "HTTP/1.1 200 OK");
    let client = SubmitClient::new("sh_dir_test").unwrap().with_base_url(base);
    let err = client
        .submit(&SubmissionPayload::new("Acme", "x", "https://acme.test", ["payments"], "a@acme.test"))
        .unwrap_err();
    assert!(matches!(err, SubmitError::InvalidResponse(_)));
    let _ = handle.join();
}
