# Generate keys
resource "nsc_nkey" "operator" {
  type = "operator"
}

resource "nsc_nkey" "account" {
  type = "account"
}

resource "nsc_nkey" "leaked_user" {
  type = "user"
}

resource "nsc_nkey" "former_partner" {
  type = "account"
}

# Account that rejects JWTs and activations issued before the given times
resource "nsc_account" "revoking" {
  name        = "RevokingAccount"
  subject     = nsc_nkey.account.public_key
  issuer_seed = nsc_nkey.operator.seed

  # User JWTs issued at or before these times are rejected
  revocations = {
    (nsc_nkey.leaked_user.public_key) = "2026-12-07T09:30:00Z"
    # Every user JWT issued before the cutover must be re-issued
    "*" = "2026-11-01T00:00:00Z"
  }

  export {
    subject        = "billing.api"
    type           = "service"
    token_required = true

    # Activation tokens issued to this account at or before the time are rejected
    revocations = {
      (nsc_nkey.former_partner.public_key) = "2026-12-01T00:00:00Z"
    }
  }
}
