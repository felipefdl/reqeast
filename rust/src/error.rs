use thiserror::Error;

#[derive(Debug, Error, uniffi::Error)]
pub enum ReqeastError {
  #[error("HTTP error: {0}")]
  HttpError(String),

  #[error("Connection failed: {0}")]
  ConnectionFailed(String),

  #[error("Not connected")]
  NotConnected,

  #[error("TLS error: {0}")]
  TlsError(String),

  #[error("Invalid configuration: {0}")]
  InvalidConfig(String),

  #[error("Request timed out: {0}")]
  Timeout(String),

  #[error("Internal error: {0}")]
  InternalError(String),

  #[error("WebSocket error: {0}")]
  WebSocketError(String),

  #[error("SSE error: {0}")]
  SseError(String),
}

impl From<reqwest::Error> for ReqeastError {
  fn from(err: reqwest::Error) -> Self {
    let msg = err.to_string();

    if err.is_timeout() {
      ReqeastError::Timeout(msg)
    } else if err.is_builder() {
      ReqeastError::InvalidConfig(msg)
    } else if err.is_redirect() {
      ReqeastError::HttpError(format!("redirect loop: {msg}"))
    } else if err.is_connect() {
      map_connect_error(&err)
    } else if err.is_body() {
      ReqeastError::HttpError(format!("request body error: {msg}"))
    } else if err.is_decode() {
      ReqeastError::HttpError(format!("response decode error: {msg}"))
    } else if err.is_request() {
      ReqeastError::InvalidConfig(msg)
    } else {
      ReqeastError::HttpError(msg)
    }
  }
}

/// Map a connect/transport error using timeout vs TLS vs DNS vs refused heuristics.
pub(crate) fn map_connect_error(err: &(dyn std::error::Error + 'static)) -> ReqeastError {
  if is_timeout_error(err) {
    return ReqeastError::Timeout("connection attempt exceeded the connect timeout".to_string());
  }
  let chain = full_error_chain(err);
  let causes: Vec<String> = chain.iter().map(|message| without_url(message)).collect();
  let is_dns = is_dns_error(&causes);
  if find_rustls_error(err).is_some() || (!is_dns && is_tls_error(&causes)) {
    ReqeastError::TlsError(extract_tls_detail(&chain))
  } else if is_dns {
    ReqeastError::ConnectionFailed(extract_dns_detail(&chain))
  } else {
    ReqeastError::ConnectionFailed(extract_connect_detail(&chain))
  }
}

/// reqwest names the URL in its outer message (`error sending request for url (https://…)`); a host
/// such as `self-signed.badssl.com` must not read as a TLS cause, so the URL is left out of the
/// text the heuristics look at.
fn without_url(message: &str) -> String {
  let range = message
    .find(" for url (")
    .and_then(|start| message[start..].find(')').map(|end| start..start + end + 1));
  match range {
    Some(range) => format!("{}{}", &message[..range.start], &message[range.end..]),
    None => message.to_string(),
  }
}

/// A connect timeout surfaces as tokio's `Elapsed` ("deadline has elapsed", tonic's
/// `connect_timeout`), directly or wrapped in an `io::Error`, or as an `io::Error` of kind
/// `TimedOut` somewhere in the source chain.
fn is_timeout_error(err: &(dyn std::error::Error + 'static)) -> bool {
  let mut current = Some(err);
  while let Some(e) = current {
    if e.is::<tokio::time::error::Elapsed>() {
      return true;
    }
    if let Some(io) = e.downcast_ref::<std::io::Error>()
      && (io.kind() == std::io::ErrorKind::TimedOut
        || io
          .get_ref()
          .is_some_and(|inner| inner.is::<tokio::time::error::Elapsed>()))
    {
      return true;
    }
    current = e.source();
  }
  false
}

/// Collect all Display messages from the error source chain.
pub(crate) fn full_error_chain(err: &(dyn std::error::Error + 'static)) -> Vec<String> {
  let mut chain = vec![error_message(err)];
  let mut current = err.source();
  while let Some(src) = current {
    chain.push(error_message(src));
    current = src.source();
  }
  chain
}

/// The source chain as one line, outermost first. A cause whose text its wrapper already shows
/// (`TLS error: rustls error: …` over `rustls error: …`) is not repeated.
pub(crate) fn error_chain_text(err: &(dyn std::error::Error + 'static)) -> String {
  let mut text = String::new();
  for message in full_error_chain(err) {
    if text.contains(&message) {
      continue;
    }
    if !text.is_empty() {
      text.push_str(": ");
    }
    text.push_str(&message);
  }
  text
}

/// Display one error, with a rejected certificate in plain words instead of rustls's variant
/// names (`invalid peer certificate: UnknownIssuer`). The wrapper's own text is kept around it.
fn error_message(err: &(dyn std::error::Error + 'static)) -> String {
  let message = err.to_string();
  match find_rustls_error(err) {
    Some(rustls_error @ rustls::Error::InvalidCertificate(cert)) => {
      let readable = crate::tls::describe_certificate_error(cert);
      let raw = rustls_error.to_string();
      if message.contains(&raw) {
        message.replace(&raw, &readable)
      } else {
        message
      }
    }
    _ => message,
  }
}

/// The rustls error under `err`. It arrives inside nested `io::Error`s (hyper-rustls wraps
/// tokio-rustls's), whose `source()` skips the wrapped error, so they are unwrapped with `get_ref`;
/// tungstenite boxes it in `TlsError::Rustls`, which has no `source()`.
fn find_rustls_error<'a>(err: &'a (dyn std::error::Error + 'static)) -> Option<&'a rustls::Error> {
  use tokio_tungstenite::tungstenite::error::{Error as WsError, TlsError as WsTlsError};
  let mut current = Some(err);
  while let Some(e) = current {
    if let Some(rustls_error) = e.downcast_ref::<rustls::Error>() {
      return Some(rustls_error);
    }
    if let Some(WsTlsError::Rustls(rustls_error)) = e.downcast_ref::<WsTlsError>() {
      return Some(rustls_error);
    }
    if let Some(WsError::Tls(WsTlsError::Rustls(rustls_error))) = e.downcast_ref::<WsError>() {
      return Some(rustls_error);
    }
    current = match e.downcast_ref::<std::io::Error>().and_then(std::io::Error::get_ref) {
      Some(inner) => Some(inner),
      None => e.source(),
    };
  }
  None
}

pub(crate) fn is_tls_error(chain: &[String]) -> bool {
  chain.iter().any(|s| {
    let lower = s.to_ascii_lowercase();
    lower.contains("certificate")
      || lower.contains("handshake")
      || lower.contains("ssl")
      || lower.contains("invalidcertificate")
      || lower.contains("certnotvalidfor")
      || lower.contains("certexpired")
      || (lower.contains("tls") && !lower.contains("atlas"))
  })
}

pub(crate) fn is_dns_error(chain: &[String]) -> bool {
  chain.iter().any(|s| {
    let lower = s.to_ascii_lowercase();
    lower.contains("dns error")
      || lower.contains("failed to lookup")
      || lower.contains("no such host")
      || lower.contains("name or service not known")
      || lower.contains("nodename nor servname")
      || lower.contains("getaddrinfo")
      || lower.contains("resolve")
  })
}

/// Extract the most specific TLS error message from the chain.
pub(crate) fn extract_tls_detail(chain: &[String]) -> String {
  // Walk from the deepest cause upward; the innermost TLS-related message is most specific
  for s in chain.iter().rev() {
    let lower = s.to_ascii_lowercase();
    if lower.contains("certificate")
      || lower.contains("handshake")
      || lower.contains("invalidcertificate")
      || lower.contains("certnotvalidfor")
      || lower.contains("certexpired")
    {
      return s.clone();
    }
  }
  chain.last().cloned().unwrap_or_default()
}

/// Extract a clean DNS error message.
pub(crate) fn extract_dns_detail(chain: &[String]) -> String {
  for s in chain.iter().rev() {
    let lower = s.to_ascii_lowercase();
    if lower.contains("dns")
      || lower.contains("lookup")
      || lower.contains("resolve")
      || lower.contains("nodename")
      || lower.contains("getaddrinfo")
    {
      return s.clone();
    }
  }
  chain.last().cloned().unwrap_or_default()
}

/// Extract connection detail (refused, reset, etc.)
pub(crate) fn extract_connect_detail(chain: &[String]) -> String {
  // Prefer the deepest (most specific) cause
  chain.last().cloned().unwrap_or_default()
}

impl From<std::io::Error> for ReqeastError {
  fn from(err: std::io::Error) -> Self {
    ReqeastError::ConnectionFailed(err.to_string())
  }
}

impl From<tokio_tungstenite::tungstenite::Error> for ReqeastError {
  fn from(err: tokio_tungstenite::tungstenite::Error) -> Self {
    ReqeastError::WebSocketError(err.to_string())
  }
}

#[cfg(test)]
mod tests {
  use super::*;

  #[test]
  fn http_error_display_includes_message() {
    let err = ReqeastError::HttpError("404 not found".into());
    assert_eq!(format!("{err}"), "HTTP error: 404 not found");
  }

  #[test]
  fn connection_failed_display() {
    let err = ReqeastError::ConnectionFailed("timeout".into());
    assert_eq!(format!("{err}"), "Connection failed: timeout");
  }

  #[test]
  fn not_connected_display() {
    let err = ReqeastError::NotConnected;
    assert_eq!(format!("{err}"), "Not connected");
  }

  #[test]
  fn tls_error_display() {
    let err = ReqeastError::TlsError("cert expired".into());
    assert_eq!(format!("{err}"), "TLS error: cert expired");
  }

  #[test]
  fn invalid_config_display() {
    let err = ReqeastError::InvalidConfig("bad port".into());
    assert_eq!(format!("{err}"), "Invalid configuration: bad port");
  }

  #[test]
  fn timeout_display() {
    let err = ReqeastError::Timeout("30s elapsed".into());
    assert_eq!(format!("{err}"), "Request timed out: 30s elapsed");
  }

  #[test]
  fn internal_error_display() {
    let err = ReqeastError::InternalError("oops".into());
    assert_eq!(format!("{err}"), "Internal error: oops");
  }

  #[test]
  fn websocket_error_display() {
    let err = ReqeastError::WebSocketError("protocol error".into());
    assert_eq!(format!("{err}"), "WebSocket error: protocol error");
  }

  #[test]
  fn sse_error_display() {
    let err = ReqeastError::SseError("stream closed".into());
    assert_eq!(format!("{err}"), "SSE error: stream closed");
  }

  #[test]
  fn platform_verifier_certificate_error_reads_as_plain_text() {
    let verifier_error = std::io::Error::other("“*.orbit.test” certificate is expired");
    let rustls_error = rustls::Error::InvalidCertificate(rustls::CertificateError::Other(rustls::OtherError(
      std::sync::Arc::new(verifier_error),
    )));
    // hyper-rustls wraps tokio-rustls's io::Error in another io::Error, as reqwest reports it.
    let err = std::io::Error::other(std::io::Error::new(std::io::ErrorKind::InvalidData, rustls_error));
    let mapped = map_connect_error(&err);
    assert_eq!(
      format!("{mapped}"),
      "TLS error: server certificate was rejected: “*.orbit.test” certificate is expired"
    );
  }

  #[test]
  fn unknown_issuer_through_io_errors_reads_as_plain_text() {
    let rustls_error = rustls::Error::InvalidCertificate(rustls::CertificateError::UnknownIssuer);
    let err = std::io::Error::other(std::io::Error::new(std::io::ErrorKind::InvalidData, rustls_error));
    assert_eq!(
      format!("{}", map_connect_error(&err)),
      "TLS error: server certificate is not trusted: it is self-signed or issued by an unknown certificate authority"
    );
  }

  #[test]
  fn tcp_handshake_error_chain_reads_as_plain_text() {
    let err = std::io::Error::new(
      std::io::ErrorKind::InvalidData,
      rustls::Error::InvalidCertificate(rustls::CertificateError::Expired),
    );
    assert_eq!(error_chain_text(&err), "server certificate has expired");
  }

  #[test]
  fn websocket_tls_error_keeps_wrappers_without_repeats() {
    use tokio_tungstenite::tungstenite::error::{Error as WsError, TlsError as WsTlsError};
    let err = WsError::Tls(WsTlsError::Rustls(Box::new(rustls::Error::InvalidCertificate(
      rustls::CertificateError::Revoked,
    ))));
    assert_eq!(
      error_chain_text(&err),
      "TLS error: rustls error: server certificate has been revoked"
    );
  }

  #[test]
  fn non_certificate_tls_error_is_unchanged() {
    let err = std::io::Error::new(
      std::io::ErrorKind::InvalidData,
      rustls::Error::General("handshake broke".into()),
    );
    assert_eq!(error_chain_text(&err), "unexpected error: handshake broke");
  }

  #[test]
  fn badssl_host_in_url_does_not_make_a_dns_or_reset_failure_a_tls_error() {
    #[derive(Debug)]
    struct SendError(std::io::Error);
    impl std::fmt::Display for SendError {
      fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("error sending request for url (https://self-signed.badssl.com/)")
      }
    }
    impl std::error::Error for SendError {
      fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        Some(&self.0)
      }
    }

    let dns = SendError(std::io::Error::other(
      "failed to lookup address information: nodename nor servname provided, or not known",
    ));
    assert!(matches!(map_connect_error(&dns), ReqeastError::ConnectionFailed(_)));

    let reset = SendError(std::io::Error::new(
      std::io::ErrorKind::ConnectionReset,
      "Connection reset by peer (os error 54)",
    ));
    assert_eq!(
      format!("{}", map_connect_error(&reset)),
      "Connection failed: Connection reset by peer (os error 54)"
    );
  }

  #[test]
  fn connect_timeout_maps_to_timeout() {
    let runtime = tokio::runtime::Builder::new_current_thread()
      .enable_time()
      .build()
      .unwrap();
    let elapsed = runtime
      .block_on(async { tokio::time::timeout(std::time::Duration::ZERO, std::future::pending::<()>()).await })
      .unwrap_err();
    let err = std::io::Error::other(elapsed);
    assert!(matches!(map_connect_error(&err), ReqeastError::Timeout(_)));
  }
}
