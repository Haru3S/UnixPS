<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Wiki synchronization

`.github/wiki/` is authoritative. The **Wiki Synchronization** workflow mirrors its contents into the root of `Haru3S/UnixPS.wiki.git`. Edits made directly in the Wiki are replaced or deleted on the next synchronization. Make lasting changes in the main repository instead. Synchronization is one-way; no Phoxel integration is implemented.

## Execution

The workflow runs on Ubuntu 24.04 for pushes to `main` affecting `.github/wiki/**`, `.github/workflows/wiki.yml`, or `build/sync-wiki.ps1`. To retry or publish unchanged workflow sources, open **Actions → Wiki Synchronization → Run workflow**, select `main`, and run it. Other branches and forks cannot publish through this job.

One concurrency group serializes runs without cancelling an active publication. Each run checks out current `main`, so a queued event does not restore an older documentation snapshot. The Wiki commit records the actual checked-out source commit, which may be newer than the triggering event. GitHub may replace a pending run with a newer one; the current source remains authoritative.

`build/sync-wiki.ps1` validates source and destination, mirrors files and commits changes. The workflow alone handles authentication, cloning and pushing. The helper never pushes. It requires a nonempty `Home.md`, rejects linked paths and nested Git metadata, requires a clean standalone destination checkout, and refuses overlapping source/destination paths. It checks the entire file tree before deleting any destination content. Only children of the verified checkout root are removed; its `.git` directory and history remain intact. A failed copy leaves a disposable checkout and cannot publish a partial commit.

New, changed, renamed and deleted files are mirrored, including `Home.md`, `_Sidebar.md` and `_Footer.md`. Authoritative files are staged even when matching an ignore rule. Unchanged Git content creates neither a commit nor a push. Changes use `github-actions[bot]` and `docs(wiki): synchronize from <source commit>`. Pushes are ordinary fast-forward pushes. A concurrent external Wiki edit can cause rejection; retry after checking the source. No force push or history reset is used.

## Authentication

Configure the repository Actions secret **WIKI_TOKEN** with an expiring personal access token whose account can write this Wiki. The workflow's built-in `GITHUB_TOKEN` has only `contents: read` for source checkout; it is not used to publish the separate Wiki repository.

[GitHub's token documentation](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens) describes HTTPS Git authentication using a token as the password. The workflow supplies a nonempty username and `WIKI_TOKEN` through `GIT_ASKPASS`. The ephemeral helper contains variable references, never the token itself, and is removed on exit. Credential helpers and global/system Git configuration are disabled for publication. Checkout credential persistence is disabled. Remote URLs contain no credentials. The token is not passed as a command argument, written to a file, or printed.

For a classic PAT, use `public_repo` for this public repository; `repo` is needed if publishing a private repository's Wiki. These are broad account-level scopes: use a dedicated account with limited repository access where feasible, expiration, and rotation. No `workflow`, administration or deletion scope is needed for Wiki publication. See GitHub's [scope definitions](https://docs.github.com/en/apps/oauth-apps/building-oauth-apps/scopes-for-oauth-apps). Prefer repository-limited fine-grained tokens where supported by the target Wiki and account policy; successful Wiki Git access with such a token must be confirmed in the hosted run. General repository Contents permissions alone are not evidence of Wiki access. Do not broaden permissions blindly on authentication failure.

The Wiki must already be enabled and initialized with a first page. The authoritative `Home.md` replaces that initial page. Never diagnose authentication by echoing the token, enabling Git HTTP traces, putting credentials in URLs, or saving a credential store. Rotate a token if it is exposed.

## Maintenance and validation

Keep Wiki routes extensionless and case-correct. Code and license links target the main repository explicitly; screenshots use canonical raw URLs in the main repository. No screenshots are copied into the Wiki checkout. Standard Markdown remains portable for a future migration.

Run the isolated mirror suite in either supported PowerShell host:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/wiki-sync.ps1
pwsh -NoProfile -File tests/wiki-sync.ps1
```

Validate workflow edits with `actionlint` and the embedded Bash with `bash -n` when available. Source archives include the workflow and helper; Runtime archives omit both. These are development tools, not runtime dependencies.

Local fixture tests establish mirroring, refusals, no-op detection and history preservation without accessing the live Wiki. They do not establish hosted runner behavior, live token authorization, branch policy compatibility, or remote publication. The first hosted run must verify those separately after the workflow reaches `main`. Confirm the Wiki commit's source identifier and navigation after that run.

## Troubleshooting

| Failure | Check |
| --- | --- |
| Missing `WIKI_TOKEN` | Verify the exact repository Actions secret name and availability to the run. |
| Authentication denied or repository not found | Verify Wiki initialization, account write access, token expiration/scopes, organization approval and SSO requirements. A public clone succeeding does not prove push authorization. |
| Invalid source | Restore a nonempty `Home.md`; remove links and nested Git metadata. Do not bypass deletion guards. |
| Non-fast-forward push | Review external Wiki changes, move intended content into `.github/wiki/`, then retry. |
| No commit | The current source and Wiki content are already identical. |
| Changes do not trigger a run | Check the branch and path filters; use manual execution on `main` to retry. |

Publishing the Wiki does not create a main-repository commit, tag, release, package or bidirectional import.
