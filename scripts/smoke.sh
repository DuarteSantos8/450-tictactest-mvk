#!/bin/bash
# Smoke-Test nach einem Deployment: laeuft die Umgebung grundsaetzlich? Liest nur, veraendert nichts.
# Aufruf: scripts/smoke.sh APP_URL BACKEND_VERSION FRONTEND_VERSION
set -uo pipefail
URL="$1"
BACKEND="$2"
FRONTEND="$3"
FAILED=0

# Versionen: nach einem Neustart kann es kurz dauern, darum max. 60 Sekunden warten
for i in $(seq 1 12); do
  B=$(curl -fsS "$URL/backend/version.txt")
  F=$(curl -fsS "$URL/version.txt")
  if [ "$B" = "$BACKEND" ] && [ "$F" = "$FRONTEND" ]; then
    break
  fi
  sleep 5
done

check() {
  if [ "$2" = ok ]; then
    echo "OK     $1"
  else
    echo "::error::Smoke-Test fehlgeschlagen: $1"
    FAILED=1
  fi
}
[ "$B" = "$BACKEND" ] && R=ok || R=nok
check "Backend meldet $BACKEND (ist: '$B')" $R
[ "$F" = "$FRONTEND" ] && R=ok || R=nok
check "Frontend meldet $FRONTEND (ist: '$F')" $R
curl -fsS "$URL/" | grep -q '<title>TicTacTest</title>' && R=ok || R=nok
check "Frontend erreichbar ($URL/)" $R
curl -fsS "$URL/config.js" | grep -q TICTACTEST_CONFIG && R=ok || R=nok
check "config.js erreichbar" $R
curl -fsS "$URL/tty/" > /dev/null && R=ok || R=nok
check "Web-Konsole erreichbar ($URL/tty/)" $R
exit $FAILED
