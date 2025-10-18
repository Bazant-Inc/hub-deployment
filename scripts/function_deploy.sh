#!/bin/bash

set -e

deploy_config_service() {
  local tmp_dir=$1
  local function_name=$2

  git clone -q --depth 1 "https://github.com/Bazant-Inc/configuration-service" "$tmp_dir"/config-service

  (
    cd "$tmp_dir"/config-service || exit 1

    rm -rf .git

    npm i

    FUNCTION_APP_NAME="$function_name" npm run publish
  )
}

# deploy_config_service "$1" "$2"