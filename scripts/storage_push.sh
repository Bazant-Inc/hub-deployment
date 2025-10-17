#!/bin/bash

set -e

function storage_push_files() {
  TMP_DIR=$1
  AZURE_ACC_NAME=$2

  # push tfstate to tfstate container
  az storage blob upload --account-name "$AZURE_ACC_NAME" -f terraform/terraform.tfstate -c tfstate -n hub.terraform.tfstate

  # pull ansible repo
  git clone -q --depth 1 "https://github.com/Bazant-Inc/ansible" "$TMP_DIR"/ansible-repo
  rm -rf "$TMP_DIR"/ansible-repo/.git

  # push dirs to spoke container
  az storage blob upload-batch --account-name "$AZURE_ACC_NAME" -s "$TMP_DIR"/ansible-repo/headscale -d spoke --destination-path headscale
  az storage blob upload-batch --account-name "$AZURE_ACC_NAME" -s "$TMP_DIR"/ansible-repo/master -d spoke --destination-path master
}

# storage_push_files "$1" "$2"