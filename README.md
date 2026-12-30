# Lito Action

Use the composite action to check formatting. Use the reusable workflow to publish one or more
packages to the [litocpp Registry](https://pkgs.litocpp.org) with GitHub Actions provenance.

## Formatting

```yaml
- uses: actions/checkout@v4
- name: Check formatting
  uses: hypengw/lito-action@<commit-sha>
  with:
    command: format-check
```

The action downloads a verified Lito release into the GitHub Runner tool cache. The default
`lito-version` is `latest`, which resolves the newest published stable Lito release. Set a tag
such as `v0.8.23` to pin the release. The selected version is available as the action's
`lito-version` output.

## Publishing

Configure a trusted publisher for each package in the Registry account. Enter the package
repository, its caller workflow filename (for example `publish.yml`), and the optional
environment. Pin Lito Action to a full commit SHA in the caller's `uses` line. If the Registry
shows an existing workflow restriction, it stays in effect until an owner removes it.

The package workflow can publish one package:

```yaml
name: Publish

on:
  push:
    tags: ["v*"]

permissions:
  contents: read
  id-token: write
  attestations: write

jobs:
  publish:
    uses: hypengw/lito-action/.github/workflows/publish.yml@<commit-sha>
    with:
      package: liuuid
      environment: release
```

For a workspace, list packages in publication order. Lito Action creates one archive per package,
attests all archives in one GitHub Actions run, then publishes each package with that shared
provenance bundle:

```yaml
jobs:
  publish:
    uses: hypengw/lito-action/.github/workflows/publish.yml@<commit-sha>
    with:
      packages: |
        rstd-basic
        rstd-runtime
        rstd-core
      environment: release
```

Use either `package` or `packages`. If neither is set, Lito selects the package using the
project's normal default selection. The workflow accepts tag push and release events. A package
must already be registered and its trusted publisher policy must authorize this repository and
workflow before the first OIDC publication.

## Reusable workflow inputs

| Input | Default | Description |
| --- | --- | --- |
| `lito-version` | `latest` | Latest stable release or an exact release tag such as `v0.8.23`. |
| `package` | — | One workspace package name. Conflicts with `packages`. |
| `packages` | — | Package names in publication order, one per line. Conflicts with `package`. |
| `environment` | `release` | GitHub Actions environment used by the publish job and trusted publisher policy. |

The reusable workflow currently supports Linux x86_64 and aarch64 GitHub-hosted runners.

## Composite action inputs

Use these inputs with `uses: hypengw/lito-action@<commit-sha>` for formatting checks or direct
publishing.

| Input | Default | Description |
| --- | --- | --- |
| `command` | Required | `format-check` or `publish`. |
| `token` | — | Registry key for direct publishing. Omit it when the package's trusted publisher is configured and the selected Lito release supports OIDC. |
| `package` | — | Single package selection. |
| `packages` | — | Direct-publish package names in order, one per line. |
| `publish-interval-seconds` | `0` | Delay between direct publishes. |
| `lito-version` | `latest` | Latest stable release or an exact release tag such as `v0.8.23`. |
| `working-directory` | `.` | Lito project directory. |
