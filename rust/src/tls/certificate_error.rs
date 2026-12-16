use rustls::CertificateError;
use rustls::pki_types::UnixTime;

/// Plain wording for a rejected server certificate, in place of rustls's variant names
/// (`invalid peer certificate: UnknownIssuer`).
pub(crate) fn describe_certificate_error(err: &CertificateError) -> String {
  match err {
    CertificateError::UnknownIssuer => {
      "server certificate is not trusted: it is self-signed or issued by an unknown certificate authority".into()
    }
    CertificateError::Expired => "server certificate has expired".into(),
    CertificateError::ExpiredContext { time, not_after } => format!(
      "server certificate expired on {} (checked on {})",
      utc_date(*not_after),
      utc_date(*time)
    ),
    CertificateError::NotValidYet => "server certificate is not valid yet".into(),
    CertificateError::NotValidYetContext { time, not_before } => format!(
      "server certificate is not valid until {} (checked on {})",
      utc_date(*not_before),
      utc_date(*time)
    ),
    CertificateError::NotValidForName => "server certificate is not valid for this host name".into(),
    CertificateError::NotValidForNameContext { expected, presented } => {
      let expected = expected.to_str();
      if presented.is_empty() {
        format!("server certificate is not valid for {expected}: it names no hosts")
      } else {
        format!(
          "server certificate is not valid for {expected}: it is for {}",
          presented
            .iter()
            .map(|name| plain_name(name))
            .collect::<Vec<_>>()
            .join(", ")
        )
      }
    }
    CertificateError::Revoked => "server certificate has been revoked".into(),
    CertificateError::UnknownRevocationStatus => "server certificate revocation status is unknown".into(),
    CertificateError::ExpiredRevocationList | CertificateError::ExpiredRevocationListContext { .. } => {
      "certificate revocation list has expired".into()
    }
    CertificateError::BadEncoding => "server certificate is malformed".into(),
    CertificateError::BadSignature => "server certificate signature is invalid".into(),
    CertificateError::UnsupportedSignatureAlgorithmContext { .. }
    | CertificateError::UnsupportedSignatureAlgorithmForPublicKeyContext { .. } => {
      "server certificate uses an unsupported signature algorithm".into()
    }
    CertificateError::UnhandledCriticalExtension => "server certificate has an unsupported critical extension".into(),
    CertificateError::InvalidPurpose | CertificateError::InvalidPurposeContext { .. } => {
      "server certificate is not valid for TLS server authentication".into()
    }
    CertificateError::InvalidOcspResponse => "server sent an invalid certificate status (OCSP) response".into(),
    CertificateError::ApplicationVerificationFailure => "server certificate failed verification".into(),
    CertificateError::Other(other) => format!(
      "server certificate was rejected: {}",
      platform_reason(&other.to_string())
    ),
    other => format!("server certificate was rejected ({other:?})"),
  }
}

/// The Apple platform verifier reports an unmapped trust failure as `<description>: <OSStatus>`
/// (`“*.badssl.com” certificate is not trusted: -67843`); name the number so it reads as a code.
fn platform_reason(reason: &str) -> String {
  match reason.rsplit_once(": ") {
    Some((description, code)) if code.parse::<i32>().is_ok() => format!("{description} (OSStatus {code})"),
    _ => reason.to_string(),
  }
}

/// webpki reports subjectAltName entries in Debug form (`DnsName("*.example.com")`, `IpAddress(10.0.0.1)`).
fn plain_name(name: &str) -> &str {
  name
    .strip_prefix("DnsName(\"")
    .and_then(|rest| rest.strip_suffix("\")"))
    .or_else(|| name.strip_prefix("IpAddress(").and_then(|rest| rest.strip_suffix(')')))
    .unwrap_or(name)
}

/// `YYYY-MM-DD` in UTC (civil-from-days, Howard Hinnant's algorithm).
fn utc_date(time: UnixTime) -> String {
  let days = (time.as_secs() / 86_400) as i64 + 719_468;
  let era = days.div_euclid(146_097);
  let day_of_era = days.rem_euclid(146_097);
  let year_of_era = (day_of_era - day_of_era / 1_460 + day_of_era / 36_524 - day_of_era / 146_096) / 365;
  let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100);
  let month_index = (5 * day_of_year + 2) / 153;
  let day = day_of_year - (153 * month_index + 2) / 5 + 1;
  let month = if month_index < 10 {
    month_index + 3
  } else {
    month_index - 9
  };
  let year = year_of_era + era * 400 + i64::from(month <= 2);
  format!("{year:04}-{month:02}-{day:02}")
}

#[cfg(test)]
mod tests {
  use super::*;
  use rustls::pki_types::ServerName;
  use std::time::Duration;

  fn at(secs: u64) -> UnixTime {
    UnixTime::since_unix_epoch(Duration::from_secs(secs))
  }

  #[test]
  fn unknown_issuer_names_the_cause() {
    assert_eq!(
      describe_certificate_error(&CertificateError::UnknownIssuer),
      "server certificate is not trusted: it is self-signed or issued by an unknown certificate authority"
    );
  }

  #[test]
  fn expired_context_shows_dates() {
    let err = CertificateError::ExpiredContext {
      time: at(1_765_843_200),
      not_after: at(1_428_796_799),
    };
    assert_eq!(
      describe_certificate_error(&err),
      "server certificate expired on 2015-04-11 (checked on 2025-12-16)"
    );
  }

  #[test]
  fn not_valid_yet_context_shows_dates() {
    let err = CertificateError::NotValidYetContext {
      time: at(0),
      not_before: at(951_782_400),
    };
    assert_eq!(
      describe_certificate_error(&err),
      "server certificate is not valid until 2000-02-29 (checked on 1970-01-01)"
    );
  }

  #[test]
  fn wrong_host_lists_presented_names() {
    let err = CertificateError::NotValidForNameContext {
      expected: ServerName::try_from("wrong.host.badssl.com").unwrap(),
      presented: vec!["DnsName(\"*.badssl.com\")".into(), "IpAddress(10.0.0.1)".into()],
    };
    assert_eq!(
      describe_certificate_error(&err),
      "server certificate is not valid for wrong.host.badssl.com: it is for *.badssl.com, 10.0.0.1"
    );
  }

  #[test]
  fn platform_verifier_reason_names_its_status_code() {
    let err = CertificateError::Other(rustls::OtherError(std::sync::Arc::new(std::io::Error::other(
      "“*.badssl.com” certificate is not trusted: -67843",
    ))));
    assert_eq!(
      describe_certificate_error(&err),
      "server certificate was rejected: “*.badssl.com” certificate is not trusted (OSStatus -67843)"
    );
  }

  #[test]
  fn variants_without_context_read_as_plain_text() {
    for (err, expected) in [
      (CertificateError::Expired, "server certificate has expired"),
      (
        CertificateError::NotValidForName,
        "server certificate is not valid for this host name",
      ),
      (CertificateError::Revoked, "server certificate has been revoked"),
      (
        CertificateError::BadSignature,
        "server certificate signature is invalid",
      ),
      (
        CertificateError::InvalidPurpose,
        "server certificate is not valid for TLS server authentication",
      ),
    ] {
      assert_eq!(describe_certificate_error(&err), expected);
    }
  }
}
