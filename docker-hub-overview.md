```
   ___                      _ _____           _       ___ _             __ _      _   
  / __\___  _ __  ___ _   _| /__   \___ _ __ | |_    / _ \ |_ ___      / /| |_ __| |  
 / /  / _ \| '_ \/ __| | | | | / /\/ _ \ '_ \| __|  / /_)/ __/ _ \    / / | __/ _` |  
/ /__| (_) | | | \__ \ |_| | |/ / |  __/ | | | |_  / ___/| ||  __/_  / /__| || (_| |_ 
\____/\___/|_| |_|___/\__,_|_|\/   \___|_| |_|\__| \/     \__\___(_) \____/\__\__,_(_)
```                                                                     
https://consultent.ltd/
<br>
https://github.com/ConsulTent/azure-pipelines-vsts-agent/

DROP-IN replacement for Microsoft VSTS Agent containers, with 100% VSTS Agent compatibility for ~~[https://hub.docker.com/r/microsoft/vsts-agent/](https://web.archive.org/web/20230108165523/https://hub.docker.com/_/microsoft-azure-pipelines-vsts-agent)~~ (now defunct)

**Variants**: Ubuntu <strike>18.04</strike> 22.04 / 24.04 / 26.04, plus hardened flavors built on Docker Hardened Images (Debian 13 and Alpine 3.24 bases)

**We have moved to a fast CISA CVE release cycle due to the threat of new AI-based CVE exploits.** The new release cycle is augmented by the [CISA.gov Known Exploited Vulnerabilities (KEV) feed](https://www.cisa.gov/known-exploited-vulnerabilities-catalog). We check it every 6 hours, and whenever CISA updates it and a published image has a KEV-listed CVE with a fix a rebuild can apply, a release build runs automatically, on top of the monthly rebuild.

ATTENTION: Ubuntu 18.04 is Deprecated as per GitHub Announcement https://github.com/actions/runner-images/issues/6002  
Use tag `ubuntu-18.04` for the last available Ubuntu 18.04 image.  
Base images are now Ubuntu 22.04 (`ubuntu-22.04`), Ubuntu 24.04 (`ubuntu-24.04`), Ubuntu 26.04 (`ubuntu-26.04`), DHI-hardened Debian 13 (`dhi-debian13`), and DHI-hardened Alpine 3.24 (`dhi-alpine3.24`).

This repository is rebuilt monthly by GitHub Actions (1st of the month, ~04:17 UTC), and whenever CISA's KEV catalog lists a vulnerability a rebuild can fix. Each build automatically includes the latest Azure CLI and PowerShell.

### Pull

```
docker pull consultent/azure-pipelines-vsts-agent:latest        # Ubuntu 26.04
docker pull consultent/azure-pipelines-vsts-agent:ubuntu-24.04  # also ubuntu-22.04, ubuntu-26.04
docker pull consultent/azure-pipelines-vsts-agent:dhi-latest    # DHI-hardened Debian 13
docker pull consultent/azure-pipelines-vsts-agent:dhi-alpine    # DHI-hardened Alpine 3.24
```

The Alpine flavor runs the agent's musl build: pipelines install packages with `apk`, not `apt-get`, and tools built only for glibc won't run.

### This image includes pool cleanup code for dead agents.

### Tags come in three kinds:

A container upgrades Azure CLI at start; set `AZ_UPGRADE=false` to run exactly the az version a pinned tag shipped with.

- **Rolling tags** (mutable, re-pointed by every build): `latest` (newest LTS, currently Ubuntu 26.04), `ubuntu-22.04`, `ubuntu-24.04`, `ubuntu-26.04`, `dhi-latest`, `dhi-debian13`, `dhi-alpine`, `dhi-alpine3.24`
- **Per-build tags** (immutable, protected by Docker Hub tag immutability): `<variant>-<run_number>-<run_id>`, e.g. `26.04-7-40258889030` — always resolves to exactly the image built that run; pin one for reproducibility
- **Monthly version tags** (immutable): `<year>-<month>-<azure cli version>-<powershell version>`, e.g. `2026-10-2.91.0-7.6.9`. This is how Azure CLI / PowerShell versioning works: the first build of `latest` each month, and any later one with new tool versions, is re-tagged with the exact tool versions inside it, so the tag name tells you what a build ships — and pinning one gets you precisely those versions, whatever newer builds have since released. Version tags are frozen: a security rebuild with the same tool versions doesn't move them, so use a rolling tag or a newer per-build tag to pick up its fixes.

### Security

- Every build is scanned by Docker Scout right after it is pushed.
- OS packages get every published fix, including distro backports, from a full upgrade at build time.
- Azure CLI upgrades itself to its newest release at every container start, so its fixes reach running agents without a rebuild.
- If a KEV CVE with a released fix remains, the build turns red. The image is still published, and the CVEs are listed in the run summary. The check uses Docker Scout's KEV data, cross-checked against CISA's feed.
- Scan results: Docker Scout on this page (re-analyzed on every push), and each build's run summary at https://github.com/ConsulTent/azure-pipelines-vsts-agent/actions/workflows/docker-image.yml

VSTS agents must be started with account connection information, which is provided through environment variables:

* VSTS_ACCOUNT: the name of the Visual Studio account
* VSTS_TOKEN: a personal access token (PAT) for the Visual Studio account that has been given at least the Agent Pools (read, manage) scope
* VSTS_POOL: (optional) the agent pool to join; defaults to `Default`
* AZ_UPGRADE: (optional) defaults to `true`, which upgrades Azure CLI to its newest release at container start (needs packages.microsoft.com, or dhi.io on Alpine); set `false` to keep the image's version or when egress is restricted

To run the agent image for a specific Visual Studio account:

```
docker run \
  -e VSTS_ACCOUNT=<name> \
  -e VSTS_TOKEN=<pat> \
  -e VSTS_POOL=<pool> \
  -d consultent/azure-pipelines-vsts-agent:latest
```

Other entrypoints: `./start-once.sh` runs one job and exits; `./start-none.sh` starts no agent and sleeps (debug target).

Azure CLI and PowerShell are automatically updated to the latest version upon each build, and Azure CLI again at every container start. To select or check tool versions, use the monthly version tags described above; current per-variant versions are also documented in the GitHub README. Please use tags to pin versions.

Support available: <a href="mailto:consul+client@consultent.ltd?Subject=Support+Needed+for+Azure" target="_blank">consul+docker@consultent.ltd</a>
