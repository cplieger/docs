#!/usr/bin/env bash
# Boots the guide's messages-only example with a test webhook as the destination.
# Checks that an error line, as text and as JSON, a crash, an out-of-memory stop and a
# failed health check each send a message, that calm lines and an unlisted container
# send none, that a repeated error waits, and that the socket proxy refuses a change.
set -euo pipefail
# shellcheck source-path=SCRIPTDIR
source "$(dirname "$0")/../lib.sh"

use_example monitoring-messages examples/monitoring/messages-only
add_override tests/monitoring/messages-only.compose.yaml
export APPRISE_URL="json://sink:8080/"

# The example names its containers, so the probes take those names. A container that
# already has one belongs to somebody else: the test stops, and removes only its own.
PROBES=()
remove_probes() {
  [ "${#PROBES[@]}" -eq 0 ] || docker rm --force "${PROBES[@]}" >/dev/null 2>&1 || true
}
CLEANUP_FUNCS+=(remove_probes)
for name in alert-test caddy cert-converter not-listed; do
  ! docker container inspect "$name" >/dev/null 2>&1 || die "a container named $name exists on this host"
done

# messages PATTERN: how many messages so far hold PATTERN in their title or text.
messages() {
  curl -fsS http://127.0.0.1:8080/ \
    | jq --arg pattern "$1" '[.[] | select((.title // "") + " " + (.message // "") | test($pattern))] | length'
}
at_least_one() {
  [ "$(messages "$1")" -ge 1 ]
}

compose up --detach --quiet-pull
wait_for 90 "LoggiFly sent its start message" at_least_one '(?i)loggifly'

# Each probe waits first, so LoggiFly watches it before the line comes.
run() {
  local name="$1"
  shift
  PROBES+=("$(docker run --detach --name "$name" "$@")")
}
run alert-test alpine:3.24.2 sh -c 'sleep 10; echo "level=INFO msg=\"calm line\""; echo "level=INFO msg=\"calm line, a peer said level=ERROR\""; echo "time=2026-01-02T03:04:05.678Z level=ERROR msg=\"text error\""; sleep 5; echo "level=ERROR msg=\"second error\""; sleep 600'
run caddy alpine:3.24.2 sh -c 'sleep 10; echo "{\"level\":\"error\",\"msg\":\"json error\"}"; sleep 5; exit 3'
run cert-converter --health-cmd false --health-interval 2s --health-retries 2 alpine:3.24.2 sleep 600
run not-listed alpine:3.24.2 sh -c 'sleep 10; echo "level=ERROR msg=\"unlisted error\""; sleep 600'

wait_for 60 "an error line as text sent a message" at_least_one 'text error'
wait_for 60 "an error line as JSON sent a message" at_least_one 'json error'
curl -fsS http://127.0.0.1:8080/ | jq --exit-status 'any(.[]; .title == "alert-test logged an error")' >/dev/null \
  || die "no message is titled after its container"
wait_for 60 "a crash sent a message" at_least_one '(?i)caddy.*(crash|exit)|(crash|exit).*caddy'
wait_for 60 "a failed health check sent a message" at_least_one '(?i)unhealthy'
docker rm --force cert-converter >/dev/null
run cert-converter --memory 16m --memory-swap 16m alpine:3.24.2 sh -c 'sleep 10; tail /dev/zero'
wait_for 60 "an out-of-memory stop sent a message" at_least_one '(?i)cert-converter.*(oom|memory)|(oom|memory).*cert-converter'

sleep 15
[ "$(messages 'calm line')" = 0 ] || die "an INFO line sent a message"
[ "$(messages 'unlisted error')" = 0 ] || die "a container outside the list sent a message"
[ "$(messages 'second error')" = 0 ] || die "a second error did not wait for the cooldown"
pass "calm lines, unlisted containers and repeated errors send nothing"

# LoggiFly's own network: reading works, a change is refused.
api() {
  docker run --rm --network monitoring-messages_docker-api curlimages/curl:8.22.0 \
    --silent --output /dev/null --write-out '%{http_code}' "$@"
}
[ "$(api http://socket-proxy:2375/containers/json)" = 200 ] || die "the socket proxy does not list containers"
[ "$(api --request POST http://socket-proxy:2375/containers/alert-test/stop)" = 403 ] \
  || die "the socket proxy let a container be stopped"
pass "the socket proxy reads and refuses to change"
curl -fsS http://127.0.0.1:8080/ | jq -r '.[] | "message: \(.title) | \(.message)"' | cut -c1-200
