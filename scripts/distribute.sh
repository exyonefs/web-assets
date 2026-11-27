#!/usr/bin/env bash
#
# Local counterpart of .github/workflows/release.yml.
#
# Builds dist/js and dist/css, then commits, tags and pushes them so jsDelivr
# can serve:
#
#   https://cdn.jsdelivr.net/gh/<owner>/<repo>@<tag>/dist/js/jekyll-enhance.min.js
#   https://cdn.jsdelivr.net/gh/<owner>/<repo>@<tag>/dist/css/jekyll-enhance.min.css
#
# Usage:
#   bash scripts/distribute.sh [--dry-run] [--tag v1.0.0] [--remote origin]

set -euo pipefail

cd "$(dirname "$0")/.."

JS_ASSET="dist/js/jekyll-enhance.min.js"
CSS_ASSET="dist/css/jekyll-enhance.min.css"
REMOTE="origin"
TAG=""
DRY_RUN=false

help() {
  cat <<'EOF'
Usage: bash scripts/distribute.sh [options]

Options:
  -n, --dry-run        Build and validate only; do not commit, tag or push.
  -t, --tag TAG        Override the version tag (default: v<package.json version>).
  -r, --remote NAME    Git remote to push to (default: origin).
  -h, --help           Print this help.
EOF
}

while (($#)); do
  case "$1" in
    -n | --dry-run) DRY_RUN=true; shift ;;
    -t | --tag) TAG="${2:?--tag needs a value}"; shift 2 ;;
    -r | --remote) REMOTE="${2:?--remote needs a value}"; shift 2 ;;
    -h | --help) help; exit 0 ;;
    *) echo "Unknown option: $1" >&2; help >&2; exit 1 ;;
  esac
done

command -v node >/dev/null || { echo "node is required" >&2; exit 1; }
command -v npm >/dev/null || { echo "npm is required" >&2; exit 1; }
command -v git >/dev/null || { echo "git is required" >&2; exit 1; }

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
  echo "This directory is not a git repository. Initialise it and add a GitHub remote first." >&2
  exit 1
}

if ! git remote get-url "$REMOTE" >/dev/null 2>&1; then
  echo "Remote '$REMOTE' is not configured. Add it with: git remote add $REMOTE <url>" >&2
  exit 1
fi

if [ -z "$TAG" ]; then
  VERSION="$(node -p "require('./package.json').version")"
  TAG="v${VERSION}"
fi

if [[ ! "$TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+([-.][0-9A-Za-z.-]+)?$ ]]; then
  echo "Invalid tag '$TAG': expected a semver tag such as v1.0.0" >&2
  exit 1
fi

if [ "$DRY_RUN" = false ]; then
  if [ -n "$(git status --porcelain)" ]; then
    echo "Working tree is dirty. Commit or stash changes before distributing." >&2
    git status --short >&2
    exit 1
  fi
  if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
    echo "Tag $TAG already exists. Bump the version in package.json or pass --tag." >&2
    exit 1
  fi
fi

if [ ! -d node_modules ]; then
  echo "==> Installing dependencies"
  npm install --no-audit --no-fund
fi

echo "==> Type-checking"
npm run typecheck

echo "==> Building JS and CSS"
npm run build

for asset in "$JS_ASSET" "$CSS_ASSET"; do
  if [ ! -s "$asset" ]; then
    echo "Build did not produce $asset" >&2
    exit 1
  fi
  echo "==> $asset: $(wc -c < "$asset") bytes"
done

REMOTE_URL="$(git remote get-url "$REMOTE")"
case "$REMOTE_URL" in
  *github.com:*) SLUG="${REMOTE_URL#*github.com:}" ;;
  *github.com/*) SLUG="${REMOTE_URL#*github.com/}" ;;
  *) SLUG="" ;;
esac
SLUG="${SLUG%.git}"
SLUG="${SLUG#/}"

JS_URL="https://cdn.jsdelivr.net/gh/${SLUG}@${TAG}/${JS_ASSET}"
CSS_URL="https://cdn.jsdelivr.net/gh/${SLUG}@${TAG}/${CSS_ASSET}"

echo "==> JS CDN:  $JS_URL"
echo "==> CSS CDN: $CSS_URL"

if [ "$DRY_RUN" = true ]; then
  echo "==> Dry run complete; nothing was committed or pushed."
  exit 0
fi

BRANCH="$(git rev-parse --abbrev-ref HEAD)"
if [ "$BRANCH" = "HEAD" ]; then
  echo "Detached HEAD; check out a branch before distributing." >&2
  exit 1
fi

echo "==> Committing assets"
git add -- "$JS_ASSET" "$CSS_ASSET"
if ! git diff --cached --quiet; then
  git commit -m "chore: build assets $TAG"
else
  echo "    No asset changes to commit."
fi

echo "==> Tagging $TAG"
git tag -a "$TAG" -m "Assets $TAG"

echo "==> Pushing $BRANCH and $TAG to $REMOTE"
git push "$REMOTE" "$BRANCH"
git push "$REMOTE" "$TAG"

echo "==> Published. jsDelivr may need a few minutes to refresh:"
echo "    $JS_URL"
echo "    $CSS_URL"
