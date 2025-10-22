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

  terraform -chdir="$tf_dir" output -raw "$var_key"
}

replace_kube_env() {
  local kube_file="$1"
  local env_name="$2"
  local env_value="$3"

  local escaped_env_value=$(escape_for_sed "$env_value")

  cd kubernetes

  sed -i -E "s#(^.*\b$env_name\b\s*:\s*\").*(\".*$)#\1$escaped_env_value\2#" "$kube_file"

  echo "Updated $env_name in kubernetes/$kube_file"
  cd ..
}

escape_for_sed() {
  printf '%s\n' "$1" | sed -e 's/[&#\\]/\\&/g'
}