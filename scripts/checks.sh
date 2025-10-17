#!/bin/bash

function check_vars() {
  for var_name in "$@"; do
    if [[ -z "${!var_name}" ]]; then
      echo "Error: Environment variable '$var_name' is not set." >&2
      return 1
    fi
  done
  return 0
}

function check_secrets() {
  SECRET_FILE=./kubernetes/apps/secrets.yaml

  TO_CHECK=("POSTGRES_USER" "POSTGRES_PASSWORD" "ARM_CLIENT_ID" "ARM_CLIENT_SECRET" "ARM_TENANT_ID" "ARM_SUBSCRIPTION_ID")

  for var in "${TO_CHECK[@]}"; do
    check=$(grep "^ *$var:" $SECRET_FILE | cut -d ':' -f2- | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//")

    if [[ -z $check ]]; then
      echo "Error: $var in empty" >&2
      return 1
    fi
  done
  return 0
}
