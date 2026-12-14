#!/bin/bash
# Uebernimmt die OpenTofu-Outputs einer Umgebung in das gleichnamige GitHub Environment.
# Nach jedem "tofu apply" ausfuehren, das die Instanz oder die IP aendert.
# Aufruf: infra/update-github-env.sh staging|prod
set -euo pipefail
ENV="$1"
DIR="$(dirname "$0")/envs/$ENV"
if [ ! -d "$DIR" ]; then
  echo "Unbekannte Umgebung: $ENV (staging oder prod)" >&2
  exit 1
fi

# Environment anlegen (macht nichts, wenn es schon existiert)
gh api --method PUT "repos/{owner}/{repo}/environments/$ENV" > /dev/null

# gleiche Namen in beiden Environments, nur die Werte unterscheiden sich
gh variable set INSTANCE_ID --env "$ENV" --body "$(tofu -chdir="$DIR" output -raw instance_id)"
gh variable set APP_URL --env "$ENV" --body "http://$(tofu -chdir="$DIR" output -raw public_ip)"
gh variable list --env "$ENV"
