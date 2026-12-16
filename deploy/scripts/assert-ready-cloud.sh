#!/usr/bin/env bash
set -euo pipefail

READY_URL="${1:?READY_URL is required}"
EXPECTED_PROVIDER="${2:-cloud_api}"
EXPECTED_RELEASE_SHA="${3:-}"
ASSERT_READY_ATTEMPTS="${ASSERT_READY_ATTEMPTS:-12}"
ASSERT_READY_DELAY_SECONDS="${ASSERT_READY_DELAY_SECONDS:-5}"

export EXPECTED_PROVIDER
export EXPECTED_RELEASE_SHA

check_ready_once() {
  local payload
  payload="$(
    curl \
      --fail \
      --silent \
      --show-error \
      --location \
      --connect-timeout 10 \
      --max-time 30 \
      "${READY_URL}"
  )" || return 1

  READY_PAYLOAD="${payload}" node <<'NODE'
const payload = JSON.parse(process.env.READY_PAYLOAD ?? "{}")
const expectedProvider = process.env.EXPECTED_PROVIDER ?? "cloud_api"
const expectedReleaseSha = (process.env.EXPECTED_RELEASE_SHA ?? "").trim()

if (!payload.ok) {
  throw new Error("/ready returned ok=false")
}

if (expectedReleaseSha && payload.release?.sha !== expectedReleaseSha) {
  throw new Error(
    `Expected release.sha=${expectedReleaseSha}, got ${payload.release?.sha ?? "undefined"}. ` +
      "DNS may still point at a different VM, or the new release is not serving traffic yet.",
  )
}

if (payload.whatsapp?.provider !== expectedProvider) {
  throw new Error(`Expected whatsapp.provider=${expectedProvider}, got ${payload.whatsapp?.provider ?? "undefined"}`)
}

if (!payload.checks?.whatsappProviderConfigured) {
  throw new Error("WhatsApp Cloud provider is not fully configured according to /ready")
}

if (!payload.checks?.whatsappWebhookConfigured) {
  throw new Error("WhatsApp webhook path is not configured according to /ready")
}

console.log(`/ready ok: release.sha=${payload.release?.sha ?? "undefined"} provider=${payload.whatsapp?.provider}`)
NODE
}

for (( attempt = 1; attempt <= ASSERT_READY_ATTEMPTS; attempt += 1 )); do
  if check_ready_once; then
    exit 0
  fi

  if (( attempt < ASSERT_READY_ATTEMPTS )); then
    echo "Readiness assertion attempt ${attempt}/${ASSERT_READY_ATTEMPTS} failed; retrying in ${ASSERT_READY_DELAY_SECONDS}s." >&2
    sleep "${ASSERT_READY_DELAY_SECONDS}"
  fi
done

echo "Readiness assertion failed after ${ASSERT_READY_ATTEMPTS} attempts for ${READY_URL}." >&2
exit 1
