#!/usr/bin/env bash
# Pushes backend/Code.gs to the test or the family Apps Script project and
# moves that Sheet's existing web-app deployment to the new code, so its /exec
# URL stays the same. Every run creates a new numbered Apps Script version.
#
#   scripts/deploy-backend.sh test   any branch, uncommitted changes allowed
#   scripts/deploy-backend.sh prod   only a clean, pushed main; tags the release
set -euo pipefail
cd "$(dirname "$0")/.."

env="${1:-}"
case "$env" in
  test) url_const=TEST_SYNC_URL ;;
  prod) url_const=PROD_SYNC_URL ;;
  *) echo "usage: $0 test|prod" >&2; exit 1 ;;
esac

# The deployment id is the part between /s/ and /exec of the app's own backend URL, e.g. ".../s/AKfycbx.../exec" -> AKfycbx...
# Why: reading it from the app means a deploy always updates the backend the app really calls.
deployment_id=$(sed -n "s|^const $url_const = \".*/s/\(.*\)/exec\";\$|\1|p" pwa/index.html)
if [ -z "$deployment_id" ]; then
  echo "No deployment id found in $url_const in pwa/index.html." >&2; exit 1
fi

app_version=$(sed -n 's/^const APP_VERSION = "\(.*\)";$/\1/p' pwa/index.html)
server_version=$(sed -n "s/^var SERVER_VERSION = '\(.*\)';$/\1/p" backend/Code.gs)
if [ -z "$app_version" ] || [ "$app_version" != "$server_version" ]; then
  echo "APP_VERSION in pwa/index.html ($app_version) and SERVER_VERSION in backend/Code.gs ($server_version) must match." >&2
  exit 1
fi

commit=$(git rev-parse --short HEAD)
description="v$app_version ($commit)"

if [ "$env" = prod ]; then
  # The app goes live from main on GitHub Pages, so the family backend must be
  # built from exactly that commit – otherwise app and server drift apart.
  if [ "$(git branch --show-current)" != main ]; then
    echo "Release from main (now on $(git branch --show-current))." >&2; exit 1
  fi
  if [ -n "$(git status --porcelain)" ]; then
    echo "Uncommitted changes – prod must match a commit." >&2; exit 1
  fi
  git fetch --quiet origin main
  if [ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]; then
    echo "Local main differs from origin/main – pull or push first." >&2; exit 1
  fi
  if git rev-parse --quiet --verify "refs/tags/v$app_version" >/dev/null; then
    echo "v$app_version is already released – bump APP_VERSION and SERVER_VERSION." >&2; exit 1
  fi
elif [ -n "$(git status --porcelain)" ]; then
  description="$description + uncommitted changes"
fi

# clasp 3.4 rejects a relative project path ("escapes project root"), so pass it absolute.
project="$PWD/backend/clasp-$env.json"
npx clasp -P "$project" push --force
npx clasp -P "$project" deploy --deploymentId "$deployment_id" --description "$description"

if [ "$env" = prod ]; then
  git tag "v$app_version"
  echo "Released $description. Publish the tag with: git push origin v$app_version"
else
  echo "Deployed $description to the test Sheet."
fi
