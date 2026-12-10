# Docker Hub: [consultent/azure-pipelines-vsts-agent](https://hub.docker.com/r/consultent/azure-pipelines-vsts-agent)

[![Docker Image](https://github.com/ConsulTent/azure-pipelines-vsts-agent/actions/workflows/docker-image.yml/badge.svg)](https://github.com/ConsulTent/azure-pipelines-vsts-agent/actions/workflows/docker-image.yml)
[![Docker Pulls](https://img.shields.io/docker/pulls/consultent/azure-pipelines-vsts-agent)](https://hub.docker.com/r/consultent/azure-pipelines-vsts-agent)
[![Version](https://img.shields.io/docker/v/consultent/azure-pipelines-vsts-agent?sort=date)](https://hub.docker.com/r/consultent/azure-pipelines-vsts-agent/tags)
[![Renovate enabled](https://img.shields.io/badge/renovate-enabled-brightgreen.svg?logo=renovatebot)](https://renovatebot.com)

An Ubuntu-based Docker image (plus DHI-hardened Debian 13 and Alpine 3.24 flavors) with the Azure CLI and PowerShell preinstalled that registers itself as a self-hosted Azure Pipelines agent on container start. It is a drop-in replacement for Microsoft's deprecated [`microsoft/vsts-agent`](https://hub.docker.com/r/microsoft/vsts-agent/) image.

The agent binary is not baked into the image — it is downloaded on every start, so each container always runs the newest agent release. Azure CLI is upgraded the same way: every start installs its newest packaged release (`AZ_UPGRADE=false` keeps the version the image shipped with). Before registering, the container deletes any stale offline agent with the same name from the pool, so restarted pods do not collide with their old registration. Images are rebuilt monthly, and on CISA KEV updates, with fresh OS packages, Azure CLI, and PowerShell.

> **We have moved to a fast CISA CVE release cycle due to the threat of new AI-based CVE exploits.** The new release cycle is augmented by the [CISA.gov Known Exploited Vulnerabilities (KEV) feed](https://www.cisa.gov/known-exploited-vulnerabilities-catalog). We check it every 6 hours, and whenever CISA updates it and a published image has a KEV-listed CVE with a fix a rebuild can apply, a release build runs automatically, on top of the monthly rebuild. See [Security](#security).

## Pull the image

**Images on Docker Hub: [consultent/azure-pipelines-vsts-agent](https://hub.docker.com/r/consultent/azure-pipelines-vsts-agent)** ([all tags](https://hub.docker.com/r/consultent/azure-pipelines-vsts-agent/tags))

```bash
docker pull consultent/azure-pipelines-vsts-agent:latest        # Ubuntu 26.04
docker pull consultent/azure-pipelines-vsts-agent:ubuntu-24.04  # also ubuntu-22.04, ubuntu-26.04
docker pull consultent/azure-pipelines-vsts-agent:dhi-latest    # DHI-hardened Debian 13
docker pull consultent/azure-pipelines-vsts-agent:dhi-alpine    # DHI-hardened Alpine 3.24
```

Rolling tags move with every build: monthly, plus CISA-triggered security rebuilds. To pin, pull a per-build or monthly version tag (see [Tags & variants](#tags--variants)).

## Quick start

```bash
docker run -d --name vsts-agent \
  -e VSTS_ACCOUNT=<org> \
  -e VSTS_TOKEN=<pat> \
  -e VSTS_POOL=<pool> \
  consultent/azure-pipelines-vsts-agent:latest
```

`VSTS_TOKEN` must be a personal access token with **Agent Pools (read, manage)** scope. See Microsoft's [self-hosted Linux agent docs](https://learn.microsoft.com/en-us/azure/devops/pipelines/agents/v2-linux) for how tokens and pools work.

## Tags & variants

Three kinds of tags, with different guarantees. A container upgrades Azure CLI at start; set `AZ_UPGRADE=false` to run exactly the az version a pinned tag shipped with.

- **Rolling tags are mutable** and re-pointed by every build: `latest` (newest LTS, currently Ubuntu 26.04), `ubuntu-22.04` / `ubuntu-24.04` / `ubuntu-26.04`, `dhi-latest` / `dhi-debian13` and `dhi-alpine` / `dhi-alpine3.24` (the hardened-base flavors). Pull these for the latest build, security rebuilds included.
- **Per-build tags are immutable**: `<variant>-<run_number>-<run_id>`, e.g. `26.04-2-40245352308`. Docker Hub's selective tag immutability protects them, so a build tag always resolves to exactly the image built that day. Pin one when you need reproducibility.
- **Monthly version tags** are immutable and describe the tools inside: `<year>-<month>-<az cli version>-<powershell version>`, e.g. `2026-10-2.91.0-7.6.8`. The first successful build each month, and any later one with new tool versions, re-tags the 26.04/`latest` image with the exact Azure CLI and PowerShell versions it ships — one tag answers "what tools did the October build have?". Version tags are frozen: a security rebuild with the same tool versions doesn't move them, so use a rolling tag or a newer per-build tag to pick up its fixes.

The tables below update after **every** build run: each row shows that variant's latest build status, and a variant's build tag advances only when its build succeeded — on failure the row keeps the last successful tag and versions.

### Variants

<!-- variants:start -->
| Distro | Status | Rolling tag | Current build | Size |
| --- | --- | --- | --- | --- |
| Ubuntu 22.04 | ![status](https://img.shields.io/badge/22.04-passing-brightgreen) | `ubuntu-22.04` | `22.04-14-48545091384` (2026-12-10) | ![size](https://img.shields.io/docker/image-size/consultent/azure-pipelines-vsts-agent/ubuntu-22.04) |
| Ubuntu 24.04 | ![status](https://img.shields.io/badge/24.04-passing-brightgreen) | `ubuntu-24.04` | `24.04-14-48545091384` (2026-12-10) | ![size](https://img.shields.io/docker/image-size/consultent/azure-pipelines-vsts-agent/ubuntu-24.04) |
| Ubuntu 26.04 | ![status](https://img.shields.io/badge/26.04-passing-brightgreen) | `ubuntu-26.04` (`latest`) | `26.04-14-48545091384` (2026-12-10) | ![size](https://img.shields.io/docker/image-size/consultent/azure-pipelines-vsts-agent/ubuntu-26.04) |
| Debian 13 (DHI hardened) | ![status](https://img.shields.io/badge/dhi--debian13-passing-brightgreen) | `dhi-debian13` (`dhi-latest`) | `dhi-debian13-14-48545091384` (2026-12-10) | ![size](https://img.shields.io/docker/image-size/consultent/azure-pipelines-vsts-agent/dhi-debian13) |
| Alpine 3.24 (DHI hardened) | ![status](https://img.shields.io/badge/dhi--alpine3.24-passing-brightgreen) | `dhi-alpine3.24` (`dhi-alpine`) | `dhi-alpine3.24-14-48545091384` (2026-12-10) | ![size](https://img.shields.io/docker/image-size/consultent/azure-pipelines-vsts-agent/dhi-alpine3.24) |
<!-- variants:end -->

The Debian 13 flavor is built on [Docker Hardened Images](https://docs.docker.com/dhi/) `debian-base` — Docker's minimal, continuously-scanned hardened base — for teams that want a hardened supply chain. It behaves identically to the Ubuntu flavors at run time.

The Alpine 3.24 flavor is built on DHI `alpine-base` and runs the agent's musl (`linux-musl-x64`) build. It differs at run time: pipelines install packages with `apk`, not `apt-get`, and tools built only for glibc won't run.

### Installed software versions

<!-- versions:start -->
| Variant | Azure CLI | PowerShell | As of |
| --- | --- | --- | --- |
| Ubuntu 22.04 | 2.94.1 | 7.7.1 | 2026-12-10 |
| Ubuntu 24.04 | 2.94.1 | 7.7.1 | 2026-12-10 |
| Ubuntu 26.04 | 2.94.1 | 7.7.1 | 2026-12-10 |
| Debian 13 (DHI hardened) | 2.94.1 | 7.7.1 | 2026-12-10 |
| Alpine 3.24 (DHI hardened) | 2.94.1 | 7.7.1 | 2026-12-10 |
<!-- versions:end -->

## Security

- Every build is scanned by [Docker Scout](https://docs.docker.com/scout/) right after it is pushed.
- OS packages get every published fix, including distro backports, from a full upgrade at build time.
- Azure CLI upgrades itself to its newest release at every container start, so its fixes reach running agents without a rebuild.
- If a KEV CVE with a released fix remains, the build turns red. The image is still published, and the CVEs are listed in the run summary. The check uses Docker Scout's KEV data, cross-checked against CISA's feed.
- Scan results: Docker Scout on Docker Hub (re-analyzed on every push), and each build's run summary in [GitHub Actions](https://github.com/ConsulTent/azure-pipelines-vsts-agent/actions/workflows/docker-image.yml).
- Monthly version tags are frozen. For KEV fixes, use a rolling tag or the newest per-build tag.

## Environment variables

| Variable | Required | Default | Purpose |
| --- | --- | --- | --- |
| `VSTS_ACCOUNT` | yes | — | Azure DevOps organization name |
| `VSTS_TOKEN` | yes | — | PAT with Agent Pools (read, manage) scope; written to `/vsts/.token`, then unset |
| `VSTS_POOL` | no | `Default` | Agent pool to join |
| `VSTS_AGENT` | no | `hostname` | Agent name; `$(...)` expressions are expanded |
| `VSTS_WORK` | no | — | Agent work directory; `$(...)` expressions are expanded |
| `VSTS_TOKEN_FILE` | no | — | Read the token from a file instead of `VSTS_TOKEN` |
| `AZ_UPGRADE` | no | `true` | Upgrade Azure CLI to its newest release at container start (needs packages.microsoft.com, or dhi.io on Alpine); set `false` to keep the image's version or when egress is restricted |

## Run modes

| Entrypoint | Behavior |
| --- | --- |
| `./start.sh` *(default)* | Registers the agent and runs until stopped; deregisters on INT/TERM. A tiny HTTP server on port 80 redirects to your organization's agent pool page. |
| `./start-once.sh` | Registers, runs **one** job, then exits — for one-shot container jobs. |
| `./start-none.sh` | Registers nothing and sleeps 10 hours — a debug target for exec'ing into the image. |

```bash
# one job, then exit
docker run --rm \
  -e VSTS_ACCOUNT=<org> -e VSTS_TOKEN=<pat> -e VSTS_POOL=<pool> \
  consultent/azure-pipelines-vsts-agent:latest ./start-once.sh

# no agent; keep the container alive for debugging
docker run -it \
  -e VSTS_ACCOUNT=<org> \
  consultent/azure-pipelines-vsts-agent:latest ./start-none.sh
```

## Building and CI

The image builds monthly (1st of the month, ~04:17 UTC), on CISA KEV updates that a rebuild can fix ([`.github/workflows/kev-watch.yml`](.github/workflows/kev-watch.yml)), and on manual dispatch via [`.github/workflows/docker-image.yml`](.github/workflows/docker-image.yml), as a matrix over Ubuntu 22.04 / 24.04 / 26.04 and the DHI-hardened Debian 13 and Alpine 3.24 flavors, pushed to Docker Hub. Dependencies are kept current by [Renovate](https://renovatebot.com) (GitHub Enterprise app, not a workflow); it does not move the base images.

To build locally:

```bash
docker build ubuntu/                                                # builds the ARG default (ubuntu:26.04, pinned; distro bumps are manual)
docker build --build-arg BASE_IMAGE=ubuntu:22.04 --build-arg VARIANT=22.04 ubuntu/
docker build -f ubuntu/Dockerfile.alpine ubuntu/                     # DHI Alpine 3.24; needs docker login dhi.io
```

The `XXGITVERXX` placeholder in the Dockerfile is replaced with `git describe --always --long` during CI; local builds keep the literal placeholder in `/etc/git_version`.

---

Vendor: **ConsulTent Pte. Ltd.** — [consultent.ltd](https://consultent.ltd) — support: [consul+docker@consultent.ltd](mailto:consul+docker@consultent.ltd)
