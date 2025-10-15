#!/bin/bash

set -e

function storage_push_files() {
  TMP_DIR=$1
  AZURE_ACC_NAME=$2

  # push tfstate to tfstate container
  az storage blob upload --account-name "$AZURE_ACC_NAME" -f terraform.tfstate -c tfstate -n hub.terraform.tfstate

  # pull ansible repo
  git clone -q --depth 1 "https://github.com/Bazant-Inc/ansible" "$TMP_DIR"/ansible
  rm -rf "$TMP_DIR"/ansible/.git

  # push dirs to spoke container
  az storage blob upload-batch --account-name "$AZURE_ACC_NAME" -s "$TMP_DIR"/ansible/headscale -d spoke
  az storage blob upload-batch --account-name "$AZURE_ACC_NAME" -s "$TMP_DIR"/ansible/master -d spoke
}

storage_push_files "$1" "$2"