#!/bin/bash
# Deployt einen Teil eines Releases auf die EC2-Instanz (per SSM, ohne SSH).
# Ob danach die richtige Version laeuft, prueft scripts/smoke.sh.
# Aufruf: scripts/deploy.sh backend|frontend VERSION
# Braucht: AWS-Credentials (Umgebungsvariablen) und INSTANCE_ID
set -euo pipefail
PART="$1"
VERSION="$2"

# Auf der Instanz: tictactest-deploy (aus infra/setup.sh). Beim Backend zusaetzlich pruefen, ob das JAR startet.
COMMANDS="\"tictactest-deploy $PART $VERSION\""
if [ "$PART" = backend ]; then
  COMMANDS="$COMMANDS,\"echo | timeout 20 java -jar /opt/tictactest/tictactest.jar | grep -q 'where to put'\""
fi

COMMAND_ID=$(aws ssm send-command --instance-ids "$INSTANCE_ID" --document-name AWS-RunShellScript \
  --parameters "commands=[$COMMANDS]" --query Command.CommandId --output text)
# wait meldet einen Fehler, wenn der Befehl fehlschlaegt. Das Ergebnis holen wir trotzdem ab.
aws ssm wait command-executed --command-id "$COMMAND_ID" --instance-id "$INSTANCE_ID" || true
aws ssm get-command-invocation --command-id "$COMMAND_ID" --instance-id "$INSTANCE_ID" \
  --query '[Status,StandardOutputContent,StandardErrorContent]' --output text
STATUS=$(aws ssm get-command-invocation --command-id "$COMMAND_ID" --instance-id "$INSTANCE_ID" --query Status --output text)
if [ "$STATUS" != Success ]; then
  echo "::error::Deployment $PART $VERSION auf der Instanz fehlgeschlagen ($STATUS)"
  exit 1
fi

