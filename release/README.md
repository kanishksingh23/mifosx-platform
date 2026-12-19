# Building a Mifos X release zip

`build-release-zip.sh` builds the Mifos X release zip that is published on SourceForge
(`mifosplatform-<release>.RELEASE.zip`) and writes release notes that record exactly what went into it.

## What is in the zip

```
mifosplatform-<release>.RELEASE/
├── README.txt                 link to the installation guide
├── RELEASE-NOTES.md           repository, commit and image digest of every component
├── fineract-provider.war      built from FINERACT_REPO at FINERACT_REF
├── webapp/                    built from WEBAPP_REPO at WEBAPP_REF, with assets/env.js from WEBAPP_ENV_JS
└── docker/
    ├── mifosx-mariadb/        mariadb/ of this repository at PLATFORM_REF, with the image tags set
    └── mifosx-postgresql/     postgresql/ of this repository at PLATFORM_REF, with the image tags set
```

## Release definitions

Each release has a file in `releases/` that pins every input: the Fineract and web app commits, the
branch of this repository the compose files come from, the Fineract and web app image tags, and the
installation guide link. See [`releases/25.12.25.env`](releases/25.12.25.env) for an example.

`FINERACT_BRANCH` and `WEBAPP_BRANCH` are optional. When set, the build fails unless the pinned
commit is on that branch, and records the branch name in the build information.

Keep the definition file of every release in this folder, so any release can be rebuilt and traced.

## Building a release

From GitHub: run the **Build release zip** workflow (Actions tab) and enter the release name, for
example `25.12.25`. The zip, its checksum and the release notes are attached to the workflow run.

Locally (needs bash, git, docker with buildx, and python3):

```console
release/build-release-zip.sh release/releases/25.12.25.env
```

The output goes to `build/release/`. The war and the web app are built inside Docker containers
(`eclipse-temurin:21-jdk` and `node:24`), the same way on a laptop and in GitHub Actions.

## Cutting a new release

1. Copy the last definition to `releases/<new release>.env` and update the commits, branch, image tags
   and installation guide link.
2. Run the workflow with the new release name.
3. Check the release notes, then publish the zip.
