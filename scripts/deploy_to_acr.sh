
#!/bin/bash

set -e

deploy_orchestrator_to_acr() {
  local tmp_dir=$1
  local acr_server=$2

  git clone -q --depth 1 "https://github.com/Bazant-Inc/orchestrator" "$tmp_dir"/orchestrator

  (
    cd "$tmp_dir"/orchestrator || exit 1

    rm -rf .git

    az acr build -t orchestrator:latest -r $acr_server --agent-pool acr-agent-pool .
  )
}
