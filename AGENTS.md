# Agents.md

## Overview

idam-user-dashboard is a frontend admin application for user account management.
The UI sits on top of idam-api which provides the backend endpoints.

## Node.js runtime

Local development and CI use Node.js `24.22.1` (see `.nvmrc`). The supported
runtime range is `^24.22.1`, keeping the application on patched Node.js 24.x
releases. Node.js `24.22.1` includes the fix for `CVE-2026-111497`.

## Workflow

- Plan code changes and summarise them for confirmation before applying them.
- Preserve unrelated worktree changes.
- Keep `package.json` and `yarn.lock` synchronized.
- Keep this file up to date when project conventions, known dependency constraints, or technical debt change.

## Playwright reporting

Functional and cross-browser suites use `src/test/playwright/run-with-allure.js`
to clear their generated Allure results and report directories before each run,
generate Allure once, and preserve test exit codes. Startup failures, process
errors or termination, and report-generation failures produce a diagnostic HTML
report at the existing Jenkins report location. Metadata files alone do not count
as test results. Do not add a separate Allure generation step to either suite's
execution script: it can overwrite the diagnostic report. The `*:allure` scripts
are available for manually regenerating reports from existing results.

## GOV.UK Frontend

The application uses `govuk-frontend@6.5.1`. Override the `govukHeader` template
block with `govukGenericHeader`, using its default black background. This service
explicitly retains the GOV.UK crown and wordmark, supplied through `logoHtml`
using `govukLogo` from `dist/govuk/macros/logo.njk`. The logo links to GOV.UK;
the dashboard name in Service navigation links to the application homepage.
`govukLogo` is an internal upstream macro, so recheck its contract and the logo
rendering tests when upgrading GOV.UK Frontend. This is a service-specific use
of the Generic header, with existing GOV.UK page branding retained.

Use Sass modules (`@use`) and Sass Loader's modern API. Each local Sass module
using GOV.UK functions or mixins needs its own module import; use
`govuk-functional-colour` for functional colours and `govuk-colour` for palette
colours.

Nunjucks loaders include the package root, so template imports use `dist/govuk/`
paths. Service/account navigation belongs in the `govukServiceNavigation` block,
the phase banner in `headerEnd`, breadcrumbs in `containerStart`, and footer
customisation in `govukFooter`. The build copies images, fonts and `manifest.json`.

Production CSP hashes must match rendered inline scripts. The shared-template
unit tests cover the GOV.UK support script and report scripts. Update the relevant
hash and tests when changing those scripts; do not allow arbitrary inline scripts.

The existing report-table layout hides tables at widths of 900px or less.
Use `display: none` there so hidden content cannot cause horizontal overflow.
A mobile report-table redesign remains a separate improvement.

## Dependency vulnerabilities

Audit production dependencies recursively before changing resolutions:

```bash
yarn npm audit --recursive --environment production
```

Treat `yarn-audit-known-issues` as a narrow, reviewed CI baseline—not a general
suppression file. Do not regenerate it before attempting remediation. Add an
entry only when current supported dependency versions provide no safe upgrade
path, and remove entries reported as resolved. Review its diff because Yarn
virtual dependency hashes can change when the lockfile changes.

Use resolutions only when a vulnerable transitive dependency cannot be fixed by
upgrading a declared dependency. Prefer the narrowest compatible resolution and
the minimum safe version. Treat resolutions as temporary exceptions and
periodically recheck whether supported declared dependency upgrades make them
unnecessary.

Never remove a resolution if doing so downgrades the package. Never introduce a
higher major merely to silence an audit. This project intentionally remains on
Express 4 types; the `@types/express` and
`@types/express-serve-static-core` resolutions prevent incompatible Express 5
types from entering transitive middleware declarations.

Do not force an unsupported transitive major override.

As of 2026-12-16, resolutions scoped to
`@launchdarkly/js-server-sdk-common/semver` and `jsonwebtoken/semver` pin production
Semver to `7.8.6`, fixing CVE-2026-137201 (GHSA-rfgr-cjwv-66j6). The latest
LaunchDarkly Node SDK 9.17.3 still requires JS Server SDK Common 2.27.1, which pins
Semver to the vulnerable `7.5.4`; recheck this temporary exception when LaunchDarkly
adopts a patched version. Jsonwebtoken 9.0.3 already supports `^7.5.4`, so its
scoped resolution keeps the patched minimum explicit within its supported range.
Both resolutions retain Semver 7. This production fix leaves the development
tooling's vulnerable Semver 5, 6 and 7 paths for separate remediation.

As of 2026-12-10, the lockfile resolves `protobufjs` to `7.6.6`, fixing
GHSA-85hq-9rm8-3w8q (malformed input crossing field/message boundaries) and
GHSA-vr58-973w-rrxh (unbounded recursion in runtime `Any.fromObject`). It is
required through Azure Monitor's OpenTelemetry gRPC exporters and
`@grpc/proto-loader@0.8.1`, whose `^7.5.5` range supports this patch. Both
advisories have a 7.6.6 backport; no protobufjs 8 override or audit baseline
entry is needed.

As of 2026-12-01, the application's direct glob dependency is ^14.0.6,
resolving to glob 14.0.7 and its supported minimatch 11 dependency. This
resolves the production glob cancellation bypass (GHSA-3g3m-2fjr-6pw4) and
minimatch pattern amplification (GHSA-g3hv-75wg-m249) findings; their production
audit baseline entries were removed. Application route discovery uses a fixed
startup glob without cancellation or user-supplied patterns. Glob 14.0.6 is
the minimum patched release for the ignore-pattern brace expansion limit
vulnerability (GHSA-qxr8-q827-836c); retain that minimum when updating Glob.

The former global minimatch resolution is now scoped to the existing legacy
request ranges, preserving their resolved 10.2.6 version without downgrades.
These retain the pre-existing major-version exceptions for older tooling while
allowing glob 14 to use its supported minimatch 11 range. Do not extend these
exceptions or force minimatch 11 into unsupported tooling ranges. Recheck the
scoped resolutions as upstream dependencies upgrade.

As of 2026-12-02, the lockfile resolves Glob's `minimatch@^11.0.5` to
`11.0.10`, clearing audit findings 1251016, 1251034 and 1251035 without a
resolution override. It also resolves `node-gyp`'s `tar@^7.5.4` to `7.5.24`,
which clears finding 1251118. The remaining Tar findings require Tar 8.0.2 or
later, and `node-gyp@13.1.0` still declares `tar@^7.5.7`. Recheck when a
supported `node-gyp` release adopts a patched Tar 8 version.

Jest helpers, Playwright/axe test tooling and npm-run-all2 belong in
`devDependencies`. Moving these out of production dependencies removed the
Jest/coverage glob 10.5.0 and 13.0.6 paths from the production audit. Latest
`@jest/reporters@30.5.2` and `test-exclude@8.0.0` still require glob ^13.0.6;
test-exclude also requires minimatch ^10.2.2, so development dependencies retain
these findings pending supported upgrades.

Sass and Sass Loader belong in `devDependencies`; the Docker build stage
compiles the assets before a separate runtime stage installs production
dependencies. Template rendering uses Nunjucks directly and disables its cache
in development so template edits are picked up without a file watcher. The
production audit excludes the remaining 17 Tar findings because `node-gyp`
is only reachable from build and test tooling. Keep tracking those findings in
the development audit until a supported `node-gyp` release adopts patched Tar.
The HMCTS `24-alpine` base image inspected on 2026-12-02 also bundles
`tar@7.5.22` inside npm. That copy is outside Yarn's application audit and needs
to be addressed through a base image update.

Joi is pinned to 18.3.1 to fix GHSA-4528-x5fx-h6hg. This preserves the existing
Joi 18 major-version exception over express-openid-connect's Joi 17 range;
removing it would downgrade Joi. The exact pin replaces the unbounded >=18.2.1
resolution. Recheck it when express-openid-connect supports Joi 18 or later.
The inspected OpenID Connect configuration validation does not use the affected
`string().email({ multiple: true })` rule.

The former `braces@3.0.3` advisory was withdrawn on 2026-10-23. Its audit
baseline entry and resolution were removed after confirming the supported
dependency ranges still resolve to `braces@3.0.3`.

As of 2026-11-05, Deepmerge through Jest configuration is no longer reachable
from production dependencies, and its production audit baseline entry was removed.
The development dependency finding remains: `deepmerge@4.3.1` has no patched
release documented here, and the inspected `jest-config@30.5.2` still requires
`deepmerge@^4.3.1`. Recheck when Deepmerge publishes a patched release or Jest
removes the dependency.

The former `http-cache-semantics@4.1.1` advisory (GHSA-ch52-4w7c-c8xp) was
withdrawn on 2026-10-28 because it was not a valid vulnerability. Its obsolete
audit baseline entry was removed on 2026-11-02.

As of 2026-11-05, `@azure/identity@4.14.1` supports `@azure/msal-node@^7.1.0`.
The lockfile refresh within the existing Azure Identity dependency ranges resolves
MSAL Node to 7.2.0, fixing GHSA-xcx6-jx8p-x3h5 without a transitive major override.
The MSAL production audit baseline entry was removed after confirming resolution.

As of 2026-11-20, Azure Monitor 1.20.1 and the latest stable 1.21.0 still require
`@opentelemetry/instrumentation-http@^0.221.0`, which is affected by
GHSA-3v2p-hm54-8qcq. The resolution scoped to Azure Monitor pins HTTP
instrumentation to the minimum patched version, 0.222.0. This is a temporary
exception to Azure's declared range; keep it scoped and recheck it when Azure
Monitor supports a patched version. The application's direct HTTP instrumentation
dependency already uses the patched `^0.222.0` range.

As of 2026-10-21, the production audit also reports the deprecation of
`@opentelemetry/sdk-trace-web@2.5.0`, required by
`@azure/opentelemetry-instrumentation-azure-sdk@1.1.0-beta.1` through
`@azure/monitor-opentelemetry@1.20.1`. The current supported Azure Monitor
release still requires this package and the deprecation applies to newer 2.x
versions too, so the finding is recorded in the narrow audit baseline until
Azure publishes a dependency update. Recheck this entry when Azure Monitor
removes the dependency.

The same Azure Monitor dependency tree also reports deprecations for
`@opentelemetry/sdk-trace-node@2.10.0`,
`@opentelemetry/sdk-trace-base@2.5.0`, and
`@opentelemetry/propagator-jaeger@2.11.0`, through
`@opentelemetry/sdk-node@0.221.0` and `@opentelemetry/sdk-trace-web@2.5.0`.
These are recorded in the same narrow baseline until the upstream Azure and
OpenTelemetry packages remove the deprecated dependencies. Rechecked on
2026-11-05: Azure Monitor 1.20.1 still requires the OpenTelemetry 2.x trace
packages and SDK Node ^0.221.0. The latest 2.12.0 trace packages and Jaeger
propagator remain deprecated. SDK Node 0.300.0 uses the replacement SDK Trace
3.0.0 and removes Jaeger, but is outside Azure Monitor's supported ranges; do
not force that migration through resolutions.

After dependency changes, run:

```bash
yarn install
yarn npm audit --recursive --environment production
yarn typecheck
yarn build
yarn lint
yarn test --runInBand
```

Local development serves plain HTTP at `http://localhost:3100`.
