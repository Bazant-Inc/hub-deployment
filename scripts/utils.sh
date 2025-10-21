#!/bin/bash

set -e

check_vars() {
  for var_name in "$@"; do
    if [[ -z "${!var_name}" ]]; then
      echo "Error: Environment variable '$var_name' is not set." >&2
      return 1
    fi
  done
  return 0
}

check_secrets() {
  local secret_file=./kubernetes/apps/secrets.yaml

  local to_check=("POSTGRES_USER" "POSTGRES_PASSWORD" "ARM_CLIENT_ID" "ARM_CLIENT_SECRET" "ARM_TENANT_ID" "ARM_SUBSCRIPTION_ID")

  for var in "${to_check[@]}"; do
    check=$(grep "^ *$var:" $secret_file | cut -d ':' -f2- | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//")

    if [[ -z $check ]]; then
      echo "Error: $var in empty" >&2
      return 1
    fi
  done
  return 0
}

get_tf_var() {
  local var_key="$1"
  local tf_dir="${2:-terraform}"

  if [[ -z "$var_key" ]]; then
    echo "Error: No variable key provided." >&2
    return 1
  fi

  echo "var.$var_key" | terraform -chdir="$tf_dir" console | tr -d '"'
}

get_tf_output() {
  local var_key="$1"
  local tf_dir="${2:-terraform}"

  if [[ -z "$var_key" ]]; then
    echo "Error: No variable key provided." >&2
    return 1
  fi

  echo terraform -chdir="$tf_dir" output "$var_key" | tr -d '"'
}

replace_kube_env() {
  local kube_file="$1"
  local env_name="$2"
  local env_value="$3"

  cd kubernetes
  sed -i "s#$env_name: \"\"#$env_name: \"$env_value\"#" "$kube_file"

  echo "Updated $env_name in kubernetes/$kube_file"
  cd ..
}