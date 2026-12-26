#!/usr/bin/env bash
# Download pinned OpenAPI specs and verify SHA-256 digests.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
DEST="$ROOT/specs"
mkdir -p "$DEST"

fetch() {
    local name="$1"
    local url="$2"
    local sha="$3"
    local out="$DEST/$name"
    if [[ -f "$out" ]]; then
        if echo "$sha  $out" | sha256sum -c --status; then
            echo "ok  $name (cached)"
            return
        fi
        echo "checksum mismatch for cached $name; re-downloading" >&2
        rm -f "$out"
    fi
    echo "get $name"
    curl -fsSL --retry 3 --retry-delay 1 -o "$out.tmp" "$url"
    echo "$sha  $out.tmp" | sha256sum -c --status
    mv "$out.tmp" "$out"
    echo "ok  $name"
}

# Small: Swagger Petstore, OpenAPI 3.0 (~23 KiB).
fetch petstore.yaml \
    "https://raw.githubusercontent.com/swagger-api/swagger-petstore/5cb909fc7780bc708151bce0014939acba8b212a/src/main/resources/openapi.yaml" \
    "65cfe2e8826c81db0eea34c51d18da3a305ae4840f1a778cd63b89d396efb687"

# Medium: Twilio API v2010, OpenAPI 3.0.1 (~1.8 MiB).
fetch twilio-api-v2010.json \
    "https://raw.githubusercontent.com/twilio/twilio-oai/a3e114330c3a24cf88118553ce9d4c69b7c0b67c/spec/json/twilio_api_v2010.json" \
    "8f8e40c6f0e3c9bda98cacb0610316ac2f86ceb5ef4cb68486bb2f6c99e37f3b"

# Large: Stripe OpenAPI spec3.json (~7.9 MiB).
fetch stripe-spec3.json \
    "https://raw.githubusercontent.com/stripe/openapi/bcfd59f49dcac84a84d63d304c62793dff6e5916/openapi/spec3.json" \
    "7cff4cc46d0654101a36a3302f7544640f5f73e4f3cad6f264f0e23c19fa1776"
