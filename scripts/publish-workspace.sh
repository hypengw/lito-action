#!/usr/bin/env bash

set -euo pipefail

fail() {
  printf 'lito action: %s\n' "$*" >&2
  exit 1
}

[[ -x "${LITO_EXECUTABLE:-}" ]] || fail "Lito executable is unavailable"
[[ -n "${LITO_SOURCE_DIRECTORY:-}" ]] || fail "source directory is not set"
[[ -d "$LITO_SOURCE_DIRECTORY" ]] || fail "source directory does not exist"
[[ -n "${RUNNER_TEMP:-}" ]] || fail "RUNNER_TEMP is not set"

case "${LITO_WORKSPACE_OPERATION:-}" in
  pack)
    [[ -n "${GITHUB_OUTPUT:-}" ]] || fail "GITHUB_OUTPUT is not set"
    [[ -z "${LITO_ACTION_PACKAGE:-}" || -z "${LITO_ACTION_PACKAGES:-}" ]] ||
      fail "package and packages cannot be used together"

    packages=()
    if [[ -n "${LITO_ACTION_PACKAGES:-}" ]]; then
      while IFS= read -r package; do
        package="${package%$'\r'}"
        [[ -n "$package" ]] || continue
        [[ "$package" != *[[:space:]]* ]] ||
          fail "packages must contain one package name per line"
        packages+=("$package")
      done <<<"$LITO_ACTION_PACKAGES"
      (("${#packages[@]}" > 0)) || fail "packages must contain at least one package name"
    elif [[ -n "${LITO_ACTION_PACKAGE:-}" ]]; then
      [[ "${LITO_ACTION_PACKAGE}" != *[[:space:]]* ]] ||
        fail "package must contain one package name"
      packages+=("$LITO_ACTION_PACKAGE")
    else
      packages+=("")
    fi
    (("${#packages[@]}" <= 1024)) || fail "attest supports at most 1024 workspace packages"

    package_directory="$(mktemp -d "${RUNNER_TEMP}/lito-publish.XXXXXX")"
    package_list="$package_directory/packages"
    : >"$package_list"

    for index in "${!packages[@]}"; do
      package="${packages[$index]}"
      archive="$package_directory/$index.tar.zst"
      arguments=(pack --registry litocpp --output "$archive")
      if [[ -n "$package" ]]; then
        arguments+=(--package "$package")
      fi
      "$LITO_EXECUTABLE" -C "$LITO_SOURCE_DIRECTORY" "${arguments[@]}"
      printf '%s\n' "$package" >>"$package_list"
    done
    printf 'directory=%s\n' "$package_directory" >>"$GITHUB_OUTPUT"
    ;;
  publish)
    [[ -n "${LITO_ACTION_PACKAGE_DIRECTORY:-}" ]] ||
      fail "workspace package archives are unavailable"
    package_directory="$LITO_ACTION_PACKAGE_DIRECTORY"
    package_list="$package_directory/packages"
    [[ -f "$package_list" ]] || fail "workspace package list is unavailable"
    [[ -f "${LITO_PROVENANCE_BUNDLE:-}" ]] || fail "provenance bundle is unavailable"
    trap 'rm -rf -- "$package_directory"' EXIT

    index=0
    while IFS= read -r package || [[ -n "$package" ]]; do
      archive="$package_directory/$index.tar.zst"
      [[ -s "$archive" ]] || fail "archive for package $index is unavailable"
      arguments=(publish --registry litocpp --archive "$archive" --provenance "$LITO_PROVENANCE_BUNDLE")
      if [[ -n "$package" ]]; then
        arguments+=(--package "$package")
      fi
      "$LITO_EXECUTABLE" -C "$LITO_SOURCE_DIRECTORY" "${arguments[@]}"
      index=$((index + 1))
    done <"$package_list"
    ((index > 0)) || fail "workspace package list is empty"
    ;;
  *)
    fail "operation must be pack or publish"
    ;;
esac
