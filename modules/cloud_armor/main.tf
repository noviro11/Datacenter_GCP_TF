// Web application firewall in front of the external load balancer: checked before any request reaches a VM
// Rules run by priority (lowest number first); the first match decides
resource "google_compute_security_policy" "policy" {
  name        = var.name
  description = "WAF and rate limiting for the public entry point"
  type        = "CLOUD_ARMOR"

  // Google's preconfigured OWASP rules: block SQL injection attempts
  rule {
    action      = "deny(403)"
    priority    = 1000
    description = "Block SQL injection (OWASP)"
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('sqli-v33-stable', {'sensitivity': 1})"
      }
    }
  }

  // Block cross-site scripting attempts
  rule {
    action      = "deny(403)"
    priority    = 1001
    description = "Block cross-site scripting (OWASP)"
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('xss-v33-stable', {'sensitivity': 1})"
      }
    }
  }

  // Each client IP gets at most var.requests_per_minute; above that it gets HTTP 429 (too many requests)
  rule {
    action      = "throttle"
    priority    = 2000
    description = "Rate limit per client IP"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
    rate_limit_options {
      conform_action = "allow"
      exceed_action  = "deny(429)"
      enforce_on_key = "IP"
      rate_limit_threshold {
        count        = var.requests_per_minute
        interval_sec = 60
      }
    }
  }

  // Everything that passed the rules above is allowed (required last rule)
  rule {
    action      = "allow"
    priority    = 2147483647
    description = "Default: allow"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
  }
}
