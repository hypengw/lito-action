#!/usr/bin/env bash
set -euo pipefail

install_script="$(cd "$(dirname "$0")/.." && pwd)/scripts/install-lito.sh"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
export RUNNER_OS=Linux RUNNER_ARCH=X64 RUNNER_TOOL_CACHE="$work/cache" RUNNER_TEMP="$work"
export GITHUB_OUTPUT="$work/output" GITHUB_PATH="$work/path" GITHUB_ENV="$work/env"
export LITO_ACTION_GITHUB_TOKEN=test-only PATH="$work:$PATH"
unset LITO_ACTION_LATEST_VERSION LITO_VERSION

cat >"$work/curl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
url="${!#}"
echo "$url" >>"$RUNNER_TEMP/requests"
if [[ "$url" == https://api.github.com/repos/litocpp/lito/releases/latest ]]; then
  grep -qx 'Authorization: Bearer test-only'
  cat "$RUNNER_TEMP/release"
  exit 0
fi
[[ -z "${LITO_ACTION_GITHUB_TOKEN:-}" ]]
while [[ "$1" != --output ]]; do shift; done
file="${url##*/}"
[[ "$url" == "https://github.com/litocpp/lito/releases/download/$EXPECTED_VERSION/$file" ]]
cp "$RUNNER_TEMP/$file" "$2"
SH
chmod +x "$work/curl"

release() {
  export EXPECTED_VERSION="$1"
  local prefix="lito-$1-linux-$2"
  mkdir -p "$work/$prefix/bin"
  printf '%s\n' "$1" >"$work/$prefix/bin/lito"
  (
    cd "$work"
    tar -czf "$prefix.tar.gz" "$prefix"
    sha256sum "$prefix.tar.gz" >"$prefix.tar.gz.sha256"
  )
  printf '{"draft":false,"prerelease":false,"tag_name":"%s"}\n' "$1" >"$work/release"
}

install_release() {
  : >"$GITHUB_OUTPUT"
  : >"$GITHUB_PATH"
  : >"$work/requests"
  "$install_script"
  local bin="$RUNNER_TOOL_CACHE/lito/${1#v}/$2/bin"
  [[ -x "$bin/lito" && "$(cat "$bin/lito")" == "$1" ]]
  grep -Fxq "lito-version=$1" "$GITHUB_OUTPUT"
  grep -Fxq "executable=$bin/lito" "$GITHUB_OUTPUT"
  grep -Fxq "$bin" "$GITHUB_PATH"
  [[ "$(wc -l <"$work/requests")" == "$3" ]]
}

reject_release() {
  : >"$GITHUB_OUTPUT"
  : >"$GITHUB_ENV"
  if "$install_script"; then exit 1; fi
  [[ ! -s "$GITHUB_OUTPUT" && ! -s "$GITHUB_ENV" ]]
}

release v0.8.23 x86_64
install_release v0.8.23 x86_64 3
grep -Fxq 'LITO_ACTION_LATEST_VERSION=v0.8.23' "$GITHUB_ENV"
export LITO_VERSION=latest
install_release v0.8.23 x86_64 1
release v0.8.24 x86_64
export LITO_ACTION_LATEST_VERSION=v0.8.23
install_release v0.8.23 x86_64 0
LITO_VERSION=v0.8.24 install_release v0.8.24 x86_64 2
unset LITO_ACTION_LATEST_VERSION
install_release v0.8.24 x86_64 1
[[ ! -e "$RUNNER_TOOL_CACHE/lito/latest" ]]

LITO_VERSION=main reject_release
echo '{"draft":false,"prerelease":true,"tag_name":"v0.8.24"}' >"$work/release"
reject_release
echo '{"draft":false,"prerelease":false,"tag_name":"../main"}' >"$work/release"
reject_release
release v0.8.25 aarch64
export RUNNER_ARCH=ARM64
echo broken >>"$work/lito-v0.8.25-linux-aarch64.tar.gz"
reject_release
[[ ! -e "$RUNNER_TOOL_CACHE/lito/0.8.25/aarch64.complete" ]]
release v0.8.25 aarch64
install_release v0.8.25 aarch64 3
