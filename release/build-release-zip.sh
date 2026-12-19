#!/usr/bin/env bash
#
# Builds the Mifos X release zip (mifosplatform-<release>.RELEASE.zip) and its release notes
# from a release definition file in release/releases/.
#
# Usage:
#   release/build-release-zip.sh release/releases/<release>.env [output-dir]
#
# The war and the web app are built inside Docker containers, so the only requirements are
# bash, git, docker (with buildx) and python3. Output goes to build/release/ by default:
#   mifosplatform-<release>.RELEASE.zip
#   mifosplatform-<release>.RELEASE.zip.sha256
#   RELEASE-NOTES-<release>.md   (also included in the zip)

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

DEF_FILE="${1:?usage: $0 <release-definition.env> [output-dir]}"
OUT_DIR="$(realpath -m "${2:-$REPO_ROOT/build/release}")"

log() { printf '\n==> %s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[ -f "$DEF_FILE" ] || die "release definition not found: $DEF_FILE"
# shellcheck source=/dev/null
source "$DEF_FILE"

for var in RELEASE_NAME FINERACT_REPO FINERACT_REF WEBAPP_REPO WEBAPP_REF PLATFORM_REF \
           FINERACT_IMAGE WEBAPP_IMAGE INSTALL_GUIDE_URL WEBAPP_ENV_JS; do
  [ -n "${!var:-}" ] || die "$var is not set in $DEF_FILE"
done
for cmd in git docker python3; do
  command -v "$cmd" >/dev/null || die "$cmd is required"
done

JAVA_BUILDER_IMAGE="${JAVA_BUILDER_IMAGE:-eclipse-temurin:21-jdk}"
NODE_BUILDER_IMAGE="${NODE_BUILDER_IMAGE:-node:24}"

BUNDLE="mifosplatform-${RELEASE_NAME}.RELEASE"
WORK="$OUT_DIR/work"
STAGE="$OUT_DIR/stage/$BUNDLE"
ZIP="$OUT_DIR/$BUNDLE.zip"
NOTES="$OUT_DIR/RELEASE-NOTES-${RELEASE_NAME}.md"

rm -rf "$OUT_DIR/stage" "$ZIP" "$ZIP.sha256" "$NOTES"
mkdir -p "$WORK/home" "$STAGE"

# Runs a command in a builder container as the current user, with $WORK mounted at /work.
in_container() {
  local image="$1" workdir="$2"; shift 2
  docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$WORK:/work" -w "$workdir" \
    -e HOME=/work/home \
    "$@"
}

# Clones a repository (full history and tags, file contents on demand) and checks out a ref.
# With a branch name, the ref must be on that branch and is checked out as a local branch of that
# name, so the build records the branch it came from.
clone_at() {
  local repo="$1" ref="$2" dir="$3" branch="${4:-}"
  if [ ! -d "$dir/.git" ]; then
    git clone --quiet --filter=blob:none --no-checkout "$repo" "$dir"
  fi
  git -C "$dir" fetch --quiet --tags origin
  if [ -n "$branch" ]; then
    git -C "$dir" merge-base --is-ancestor "$ref" "origin/$branch" \
      || die "$ref is not on branch $branch of $repo"
    git -C "$dir" checkout --quiet --force -B "$branch" "$ref"
  else
    git -C "$dir" -c advice.detachedHead=false checkout --quiet --force "$ref"
  fi
  git -C "$dir" clean -fdxq
}

repo_slug() { sed -E 's#^https://github.com/##; s#\.git$##' <<<"$1"; }

# ---------------------------------------------------------------------------------------------
log "Fineract: $FINERACT_REPO @ $FINERACT_REF"
clone_at "$FINERACT_REPO" "$FINERACT_REF" "$WORK/fineract" "${FINERACT_BRANCH:-}"
FINERACT_SHA="$(git -C "$WORK/fineract" rev-parse HEAD)"
FINERACT_DESCRIBE="$(git -C "$WORK/fineract" describe --tags --always)"

log "Building fineract-provider.war in $JAVA_BUILDER_IMAGE"
in_container "$JAVA_BUILDER_IMAGE" /work/fineract \
  -e GRADLE_USER_HOME=/work/home/.gradle \
  -e JAVA_TOOL_OPTIONS=-Duser.home=/work/home \
  "$JAVA_BUILDER_IMAGE" \
  ./gradlew --no-daemon --console=plain :fineract-war:war -x test
WAR="$WORK/fineract/fineract-war/build/libs/fineract-provider.war"
[ -f "$WAR" ] || die "war not found at $WAR"

# ---------------------------------------------------------------------------------------------
log "Web app: $WEBAPP_REPO @ $WEBAPP_REF"
clone_at "$WEBAPP_REPO" "$WEBAPP_REF" "$WORK/web-app" "${WEBAPP_BRANCH:-}"
WEBAPP_SHA="$(git -C "$WORK/web-app" rev-parse HEAD)"
WEBAPP_DESCRIBE="$(git -C "$WORK/web-app" describe --tags --always)"

log "Building the web app in $NODE_BUILDER_IMAGE"
rm -rf "$WORK/web-app-dist"
# Same build as the web-app Dockerfile: npm ci (which also writes the version file) and a production build.
in_container "$NODE_BUILDER_IMAGE" /work/web-app \
  -e NODE_OPTIONS=--max-old-space-size=4096 \
  -e PUPPETEER_SKIP_DOWNLOAD=true \
  "$NODE_BUILDER_IMAGE" \
  sh -c 'npm ci --no-audit --no-fund && npx ng build --configuration production --output-path=/work/web-app-dist'
[ -f "$WORK/web-app-dist/browser/index.html" ] || die "web app build output not found"

# ---------------------------------------------------------------------------------------------
log "Docker Compose files from mifosx-platform @ $PLATFORM_REF"
PLATFORM_COMMIT=""
for candidate in "$PLATFORM_REF" "origin/$PLATFORM_REF"; do
  if PLATFORM_COMMIT="$(git -C "$REPO_ROOT" rev-parse --verify --quiet "$candidate^{commit}")"; then
    break
  fi
done
[ -n "$PLATFORM_COMMIT" ] || die "mifosx-platform ref not found: $PLATFORM_REF (fetch it first)"

mkdir -p "$STAGE/docker"
git -C "$REPO_ROOT" archive "$PLATFORM_COMMIT" mariadb postgresql | tar -x -C "$STAGE/docker"
mv "$STAGE/docker/mariadb" "$STAGE/docker/mifosx-mariadb"
mv "$STAGE/docker/postgresql" "$STAGE/docker/mifosx-postgresql"

for compose in "$STAGE"/docker/*/docker-compose.yml; do
  sed -E -i \
    -e "s#^([[:space:]]*image:[[:space:]]*)openmf/fineract:[^[:space:]]*#\\1${FINERACT_IMAGE}#" \
    -e "s#^([[:space:]]*image:[[:space:]]*)openmf/web-app:[^[:space:]]*#\\1${WEBAPP_IMAGE}#" \
    "$compose"
  grep -qE "^[[:space:]]*image:[[:space:]]*${FINERACT_IMAGE}\$" "$compose" || die "fineract image not set in $compose"
  grep -qE "^[[:space:]]*image:[[:space:]]*${WEBAPP_IMAGE}\$" "$compose" || die "web-app image not set in $compose"
done

# ---------------------------------------------------------------------------------------------
log "Assembling $BUNDLE"
cp "$WAR" "$STAGE/fineract-provider.war"
cp -r "$WORK/web-app-dist/browser" "$STAGE/webapp"
cp "$REPO_ROOT/$WEBAPP_ENV_JS" "$STAGE/webapp/assets/env.js"
printf 'Installation Instructions for Linux and Windows\n\n%s' "$INSTALL_GUIDE_URL" > "$STAGE/README.txt"

# ---------------------------------------------------------------------------------------------
log "Writing release notes"
image_digest() {
  docker buildx imagetools inspect "$1" | awk '/^Digest:/ { print $2; exit }'
}
IMAGES="$(grep -hE '^[[:space:]]*image:' "$STAGE"/docker/*/docker-compose.yml | awk '{ print $2 }' | sort -u)"
FINERACT_VERSION="$(python3 - "$WAR" <<'EOF'
import re, sys, zipfile
names = zipfile.ZipFile(sys.argv[1]).namelist()
versions = {m.group(1) for n in names if (m := re.match(r"WEB-INF/lib/fineract-core-(.+)\.jar$", n))}
print(", ".join(sorted(versions)) or "unknown")
EOF
)"
WAR_SHA256="$(sha256sum "$WAR" | awk '{ print $1 }')"

{
  echo "# Mifos X ${RELEASE_NAME}"
  echo
  echo "Built by \`release/build-release-zip.sh\` from \`$(realpath --relative-to="$REPO_ROOT" "$DEF_FILE")\`"
  echo "(mifosx-platform commit \`$(git -C "$REPO_ROOT" rev-parse HEAD)\`) on $(date -u +%Y-%m-%dT%H:%M:%SZ)."
  echo
  echo "## Source components"
  echo
  echo "| Component | In the zip | Repository | Ref | Commit | Version |"
  echo "|---|---|---|---|---|---|"
  echo "| Fineract | \`fineract-provider.war\` | $(repo_slug "$FINERACT_REPO") | \`$FINERACT_REF\` | \`$FINERACT_SHA\` | $FINERACT_VERSION (\`$FINERACT_DESCRIBE\`) |"
  echo "| Web app | \`webapp/\` | $(repo_slug "$WEBAPP_REPO") | \`$WEBAPP_REF\` | \`$WEBAPP_SHA\` | \`$WEBAPP_DESCRIBE\` |"
  echo "| Docker Compose setup | \`docker/\` | openMF/mifosx-platform | \`$PLATFORM_REF\` | \`$PLATFORM_COMMIT\` | |"
  echo
  echo "## Docker images used by docker/*/docker-compose.yml"
  echo
  echo "| Image | Digest |"
  echo "|---|---|"
  for image in $IMAGES; do
    echo "| \`$image\` | \`$(image_digest "$image")\` |"
  done
  echo
  echo "## Files"
  echo
  echo "| File | SHA-256 |"
  echo "|---|---|"
  echo "| \`fineract-provider.war\` | \`$WAR_SHA256\` |"
} > "$NOTES"
cp "$NOTES" "$STAGE/RELEASE-NOTES.md"

# ---------------------------------------------------------------------------------------------
log "Creating $ZIP"
(cd "$OUT_DIR/stage" && python3 -m zipfile -c "$ZIP" "$BUNDLE")
(cd "$OUT_DIR" && sha256sum "$BUNDLE.zip" > "$BUNDLE.zip.sha256")

log "Done"
echo "  $ZIP"
echo "  $ZIP.sha256"
echo "  $NOTES"
