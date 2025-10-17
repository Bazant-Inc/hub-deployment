#!/bin/bash

set -e

function deploy_config_service() {
  TMP_DIR=$1
  FUNCTION_NAME=$2

  git clone -q --depth 1 "https://github.com/Bazant-Inc/configuration-service" "$TMP_DIR"/config-service
  rm -rf "$TMP_DIR"/config-service/.git

  npm i --prefix "$TMP_DIR"/config-service

  npm run publish --prefix "$TMP_DIR"/config-service -- "$FUNCTION_NAME"
}

deploy_config_service "$1" "$2"