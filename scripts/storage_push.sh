#!/bin/bash

set -e

storage_push_files() {
  local tmp_dir=$1
  local acc_name=$2

  # push tfstate to tfstate container
  az storage blob upload --account-name "$acc_name" -f terraform/terraform.tfstate -c tfstate -n hub.terraform.tfstate --overwrite

  # pull ansible repo
  git clone -q --depth 1 "https://github.com/Bazant-Inc/ansible" "$tmp_dir"/ansible-repo
  rm -rf "$tmp_dir"/ansible-repo/.git

  # push dirs to spoke container
  az storage blob upload-batch --account-name "$acc_name" -s "$tmp_dir"/ansible-repo/headscale -d spoke --destination-path headscale --overwrite
  az storage blob upload-batch --account-name "$acc_name" -s "$tmp_dir"/ansible-repo/master -d spoke --destination-path master --overwrite
}

# storage_push_files "$1" "$2"