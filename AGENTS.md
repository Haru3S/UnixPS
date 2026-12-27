<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# UnixPS

UnixPS is a Windows-native Unix command compatibility layer for PowerShell that supplements Microsoft Coreutils.

## Instructions

- Read `docs/agents/context.md` before beginning work.
- Preserve established project decisions and conventions.
- Research existing implementations before introducing new functionality.
- Prefer native Windows functionality and avoid unnecessary dependencies.
- Preserve compatibility with PowerShell, Microsoft Coreutils, and Oh My Posh.
- Validate changes and document known limitations.
- Maintain `docs/agents/context.md` and `CHANGELOG.md` as development progresses.
- Repository-local agent skills may be added when beneficial.

## Directory Usage

| Path | Purpose |
| --- | --- |
| `.github/wiki/` | Authoritative user-facing documentation mirrored to GitHub Wiki. |
| `docs/dev/` | Developer documentation, architecture, and implementation details. |
| `docs/agents/` | Persistent agent context and development continuity. |
| `docs/reports/` | Agent-generated research, implementation, and validation reports. Organize reports as appropriate. |
| `commands/` | UnixPS command implementations. |
| `private/` | Shared internal functionality. |
| `native/` | Windows-native launcher source. |
| `build/` | Reproducible archives, release checksums and Wiki synchronization helpers. |
| `packaging/` | Per-user versioned package lifecycle and optional activation. |
| `themes/` | Terminal appearance and semantic color definitions. |
| `bin/` | Executable dependencies and local generated launchers. |
| `tests/` | Automated compatibility and regression tests. |

## Documentation

Follow the owner's established documentation style from repositories under [Haru3S](https://github.com/Haru3S).

Use the owner's Source-Footsteps README as the presentation template: centered project branding, an `h3` title and `h6` subtitle, a centered badge row, a concise introduction, emoji-prefixed sections such as Installing, How to Use, and Credits, and GitHub note/tip callouts where useful. Include logos, artwork, screenshots, and repository/release/license badges only when applicable assets and destinations exist. Store README artwork in `.github/assets/` with upstream provenance and applicable third-party licenses. Adapt branding and content to UnixPS; do not copy another project's identity, personal details, or unrelated instructions.

- `README.md` provides the project overview and essential usage information.
- `.github/wiki/` contains the authoritative portable Markdown Wiki source. Wiki Synchronization publishes it one-way on relevant main pushes or manual main dispatches; direct Wiki edits are replaced. Phoxel integration remains separate.
- Maintain `.github/workflows/wiki.yml` and `build/sync-wiki.ps1` together. Preserve source/deletion guards, serialized publication, ephemeral WIKI_TOKEN authentication, credential-free URLs, no-op detection and ordinary fast-forward pushes. Test only isolated repositories locally; hosted authentication/publication requires separate verification. Never inspect or print the secret.
- Keep bootstrap.ps1 self-contained for irm/iex. Validate release/archive/inventory before executing downloaded scripts; preserve official HTTPS destinations, dependency consent and lifecycle reuse. Release Packaging is tag-driven and separate from Wiki synchronization. Do not push tags, dispatch publishing or publish releases without explicit authorization. Remote installer availability must not be claimed before bootstrap/assets are published and hosted behavior is qualified.
- Wiki links must target published page routes without `.md` extensions, using standard Markdown with full `https://github.com/Haru3S/UnixPS/wiki/Page-Name` URLs. The Wiki is a separate Git repository: references to code, licenses and asset documentation must use explicit main-repository URLs, and embedded repository images must use raw image URLs. Repository README links to `.github/wiki/*.md` remain source-file links for local reading. Validate Wiki routes against local page names and repository URLs against their local targets; a local file-existence check alone does not validate Wiki navigation.
- `docs/dev/` contains technical documentation intended for developers.
- `docs/agents/context.md` maintains the current project state, established decisions, known limitations, and outstanding work.
- `docs/reports/` contains detailed agent-generated reports.
- `CHANGELOG.md` records meaningful changes throughout development.

Keep project context current by replacing outdated information rather than accumulating historical entries.

`docs/reports/` and `CHANGELOG.md` are excluded from Git tracking.

## Licensing

All original code, configuration, tests, installation/packaging scripts, code examples in documentation, and AGENTS.md are GPL-3.0-or-later. Original documentation prose is CC-BY-4.0; AGENTS.md is an explicit exception. Third-party material retains its original terms. See LICENSE.md, licenses/CC-BY-4.0.md, licenses/README.md, and licenses/THIRD-PARTY-NOTICES.md. Preserve full legal wording, upstream notices, copyright statements, and provenance; never invent copyright holders or relicense upstream files. Use SPDX identifiers on original files; mixed prose/code documents use CC-BY-4.0 AND GPL-3.0-or-later with these scope boundaries. Include applicable license/scope/notices and required source/build materials in packages; re-audit any newly bundled dependency. Future WinGet metadata must reflect these boundaries. Keep legal documents in readable Markdown without code fences.

## Git

Follow [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/).

### Commit Format

```text
<type>(<scope>): <description>
```

Scope is optional. Commit bodies and footers may be included when necessary.

### Commit Types

| Type | Purpose |
| --- | --- |
| `feat` | New functionality. |
| `fix` | Bug fixes. |
| `docs` | Documentation changes. |
| `content` | Content changes. |
| `style` | Formatting changes without functional changes. |
| `refactor` | Internal restructuring without behavioral changes. |
| `perf` | Performance improvements. |
| `test` | Test additions and modifications. |
| `build` | Build system and dependency changes. |
| `ci` | Continuous integration changes. |
| `chore` | Repository maintenance and miscellaneous changes. |
| `revert` | Reversion of previous changes. |

### Examples

```text
chore(repo): establish repository foundation
feat(shell): implement environment variable commands
feat(system): implement memory information utility
feat(formatting): introduce semantic terminal colors
fix(compatibility): resolve PowerShell alias conflicts
perf(formatting): optimize table width calculations
test(installation): validate profile restoration
docs(context): update agent continuity
```

### Commit Guidelines

- Use lowercase types, scopes, and concise imperative descriptions.
- Do not include trailing punctuation in commit subjects.
- Use meaningful scopes where applicable.
- Keep commits focused on related changes.
- Validate relevant changes before committing.
- Use commit bodies when additional context is necessary.
- Agents may create local commits autonomously within the authorized development scope.
- Remote pushes, repository publication, and release operations require explicit owner authorization.
- Do not rewrite existing Git history without owner authorization.

## Versioning

UnixPS follows Semantic Versioning 2.0.0 using the `MAJOR.MINOR.PATCH` format.

- **MAJOR:** Breaking changes to established public interfaces.
- **MINOR:** New functionality and backward-compatible capabilities.
- **PATCH:** Backward-compatible bug fixes and refinements.

During `0.x.x` development, interfaces may remain unstable.

The `ModuleVersion` field in `UnixPS.psd1` is the authoritative project version. Synchronize version references in documentation and the changelog when incrementing it.

Increment versions at meaningful development milestones rather than for every commit. Version increments and Git commits are independent.

Agents are authorized to determine appropriate version increments and create local commits without prior approval. Remote pushes remain owner-controlled.

Do not assume that `1.0.0` is the required milestone for public availability.

### Major Development Milestones

Version `1.0.0` represents the consolidation of UnixPS's foundational features into a cohesive, validated implementation.

The project should not remain indefinitely in `0.x.x` development. Once its foundational functionality is sufficiently complete, consolidate and stabilize the existing implementation as `1.0.0`.

Reaching `1.0.0` does not imply feature completeness, the end of development, or public availability.

Subsequent development continues through normal semantic version increments.

## Documentation Audience and Language

Public-facing documentation, including README.md and .github/wiki/, must be written for users and developers.

- Use neutral, professional, product-oriented language.
- Describe actual functionality, configuration, architecture, requirements, and limitations.
- Do not refer to the owner, owner approval, agent instructions, Codex, internal conversations, or development authorization.
- Do not expose internal development workflows or decision-making history unless technically relevant.
- Keep developer documentation focused on implementation and maintenance rather than agent interactions.
- Reserve agent-specific terminology, owner decisions, authorization boundaries, and continuity information for AGENTS.md, docs/agents/, and internal reports.
- Do not conceal genuine technical limitations when removing internal terminology.
- Review existing public-facing documentation for compliance whenever documentation is created or revised.

Documentation must remain useful and understandable independently of the conversations or agents involved in developing UnixPS.

### Source Code Style and Personality

Write maintainable, human-readable source code that blends seamlessly into the existing codebase. Contributions should feel like a natural continuation of the project's development rather than output from a generic code-generation system.

- Adapt to the project's existing naming conventions, formatting, architectural patterns, terminology, and commenting style.
- Avoid unnecessarily uniform code structures, repetitive documentation patterns, excessive abstraction, and formulaic commentary.
- Prefer straightforward implementations over unnecessarily elaborate solutions.
- Explain intent, assumptions, limitations, and non-obvious behavior rather than narrating obvious operations.
- Informal language, dry humor, sarcasm, developer shorthand, and occasional profanity are permitted in first-party source comments.
- Allow personality to arise naturally from genuine technical frustrations, unusual platform behavior, discoveries, and complicated workarounds.
- Do not force jokes into otherwise straightforward code or impose a frequency for humor or profanity.
- Preserve existing meaningful comments and their personality when refactoring. Only revise or remove them when they become inaccurate, misleading, or irrelevant.
- Do not manufacture bugs, technical debt, development history, personal experiences, or frustrations to imitate human authorship.
- Avoid unnecessary stylistic rewrites of existing code. New contributions should adapt to their surroundings rather than normalize the entire codebase.
- Preserve technical accuracy regardless of tone.
- Do not sacrifice code quality, readability, reliability, security, or maintainability for stylistic authenticity.
- Keep public documentation, user-facing messages, commit messages, and API contracts professional.
- Respect licensing, attribution, and any applicable authorship disclosure requirements.

Source code should read as the work of a developer familiar with the project and its underlying systems. AI-assisted contributions should integrate naturally with human-written contributions, without introducing conspicuous stylistic differences or generic machine-generated patterns.

Personality is encouraged where natural, but never required.

- Prioritize readability, explicit intent, and ease of debugging over minimizing line count.
- Avoid excessively condensed expressions, nested ternaries, deeply chained operations, and unnecessarily clever one-liners.
- Use descriptive variable names and intermediate variables where they improve comprehension.
- Use whitespace and logical grouping to separate distinct stages of an operation.
- Keep control flow explicit when compact alternatives would obscure behavior or error handling.
- Prefer naturally readable implementations over both excessive condensation and unnecessary verbosity.
- Do not expand simple, idiomatic expressions solely to increase line count.
