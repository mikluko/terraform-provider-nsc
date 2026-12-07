# ADR-009: User and Activation Revocations as Maps on nsc_account

## Status

Proposed

## Context

A NATS JWT v2 revocation is an entry in a revocation list: a public key, or `*` for every key,
mapped to a unix time. The server rejects a JWT whose subject matches an entry and whose `iat` is at
or before that time. Two claims carry such a list:

- **Account claims** `revocations`: user JWTs the account rejects (`nsc revocations add-user`)
- **Export** `revocations`: activation tokens the export rejects, keyed by the importing account
  (`nsc revocations add-activation`)

Operator claims carry no revocation list. An operator cannot revoke an account through a JWT; it
stops trusting one by removing its JWT from the resolver, which this provider does not manage.

Both lists live in JWTs the `nsc_account` resource already signs, so a revocation is a change to
that resource's configuration followed by a re-sign.

## Decision

Add an optional `revocations` attribute, a map from public key or `*` to an RFC3339 time:

- on `nsc_account`, keyed by user public keys
- on each `export` block, keyed by importing account public keys

A key of the wrong kind fails the apply before the JWT is signed. The time is always given explicitly; there is no
"revoke now".

```hcl
resource "nsc_account" "app" {
  revocations = {
    (nsc_nkey.leaked_user.public_key) = "2026-12-07T09:30:00Z"
  }

  export {
    subject        = "billing.api"
    type           = "service"
    token_required = true
    revocations = {
      (nsc_nkey.former_partner.public_key) = "2026-12-01T00:00:00Z"
    }
  }
}
```

## Rationale

- **Map, not a nested block**: the JWT list is a map with unique keys; a Terraform map enforces the
  same uniqueness, where repeated blocks would need a duplicate check
- **Explicit time, not apply time**: `time.Now()` at apply would differ between plan and apply and
  on every re-sign, producing perpetual diffs; an explicit time is reproducible and auditable
- **On the account, not a separate `nsc_revocation` resource**: a separate resource would have to
  re-sign the account JWT it does not own, two resources writing one JWT
- **Keys validated by kind**: nats-jwt encodes any key unchecked, and an account key in the user
  list would silently revoke nothing

## Consequences

- Revoking a user is an account change: the new account JWT must be pushed to the resolver before
  the revocation takes effect
- Re-signing the user after the revocation time (any `nsc_user` update) yields a JWT the account
  accepts again; a revocation does not need removing to re-admit a rotated user
- The map grows with every revocation until an entry is removed by hand; `*` with a later time
  supersedes earlier per-key entries, but the provider does not compact the map
- Account revocation by the operator stays out of scope, as no JWT field expresses it
