#!/usr/bin/env bash
# Deploy the Athenaeum sync server for one release. This script runs ON the
# server host: release.yml's `deploy_server` job pipes it over SSH
# (`ssh ... bash -s -- <sha> <version> <server-changed> < tools/release/deploy_athenaeum.sh`),
# so the exact commands that run are the ones in the tagged commit.
#
# Usage:
#   deploy_athenaeum.sh <40-hex-commit-sha> <release-version> [<server-changed>]
#
#   <sha>      the commit the release tag points at; it is checked out detached,
#              never a branch tip, so a push to main mid-release cannot change
#              what is built.
#   <version>  the tag without its `v` (`0.7.0-beta`); it becomes the image tag
#              callers-compendium-athenaeum:<version>.
#   <server-changed>
#              `true` when this release changes the server (its
#              server/pubspec.yaml version differs from the previous release on
#              its line), `false` when it does not. Absent means `true`.
#
# It never replaces a newer release with an older one (see below), so a patch on
# an older release line, or recovering an old tag, cannot roll the server back.
# When the older release changes no server it leaves the newer one serving and
# succeeds; when it does change the server it fails, because that change has to
# ship on the newest line.
#
# The image is built from `git archive <sha>`, not from the checkout's working
# tree, so local edits or untracked files on the host never reach it.
#
# Any failure exits non-zero, which fails the release before the mobile uploads
# and the update manifest. The image is built BEFORE the running container is
# touched, so a broken build leaves the previous release serving. A failure after
# that point (the new container will not start or never answers /heartbeat) leaves
# the new container in place for inspection; the previous image is still on the
# host, and docs/dev/athenaeum-operations.md says how to roll back to it.
#
# Environment overrides (defaults target the real host; the test sets them):
#   ATHENAEUM_REPO_DIR            checkout to build from         (default: /opt/CallersCompendium)
#   ATHENAEUM_HEARTBEAT_URL       readiness probe                (default: http://127.0.0.1:33333/heartbeat)
#   ATHENAEUM_HEARTBEAT_ATTEMPTS  one-second probe attempts      (default: 30)
set -euo pipefail

sha="${1:?usage: deploy_athenaeum.sh <40-hex-commit-sha> <release-version>}"
version="${2:?usage: deploy_athenaeum.sh <40-hex-commit-sha> <release-version>}"
server_changed="${3-true}"

# The release workflow has already validated both, but this runs as a privileged
# user on a production host and the values reach docker and git, so check again.
if [[ ! "$sha" =~ ^[0-9a-f]{40}$ ]]; then
  echo "::error::'$sha' is not a full 40-character lowercase commit SHA" >&2
  exit 1
fi
core_re='(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)'
if [[ ! "$version" =~ ^${core_re}(-beta)?$ ]]; then
  echo "::error::'$version' is not an X.Y.Z or X.Y.Z-beta release version" >&2
  exit 1
fi
if [[ ! "$server_changed" =~ ^(true|false)$ ]]; then
  echo "::error::'$server_changed' is not true or false" >&2
  exit 1
fi

repo_dir="${ATHENAEUM_REPO_DIR:-/opt/CallersCompendium}"
heartbeat_url="${ATHENAEUM_HEARTBEAT_URL:-http://127.0.0.1:33333/heartbeat}"
heartbeat_attempts="${ATHENAEUM_HEARTBEAT_ATTEMPTS:-30}"
container=athenaeum
image="callers-compendium-athenaeum:${version}"

# Everything below sits in one brace group. This script arrives on stdin
# (`bash -s`), and bash reads a stdin script a line at a time, so a command that
# reads stdin (git over an ssh remote does) would swallow the rest of the script
# and the deploy would exit 0 half done. A brace group is parsed whole before it
# runs, and the `exit` after it means bash never reads stdin again.
{
echo "Deploying Athenaeum ${version} from ${sha}"

# A recovery or an older line's release must not replace a newer server with an
# older one: clients on the newer release would then be ahead of their server.
# Order is the updater's: X.Y.Z-beta precedes X.Y.Z. A container whose image tag
# is not a release version (the legacy date tag, say) cannot be ordered and is
# replaced. The newer server already serves the older line's clients (it must:
# most users are on stable while a beta's server is live), so an older release
# that changes no server has nothing to deploy.
version_key() {
  local v="$1" stable=1 major minor patch
  if [[ "$v" == *-beta ]]; then stable=0; fi
  IFS=. read -r major minor patch <<< "${v%-beta}"
  printf '%09d%09d%09d%d' "$((10#$major))" "$((10#$minor))" "$((10#$patch))" "$stable"
}
if sudo -n docker container inspect "$container" >/dev/null 2>&1; then
  running_image="$(sudo -n docker inspect --format '{{.Config.Image}}' "$container")"
  running_version="${running_image##*:}"
  if [[ "$running_version" =~ ^${core_re}(-beta)?$ ]] \
    && [[ "$(version_key "$running_version")" > "$(version_key "$version")" ]]; then
    if [ "$server_changed" = "false" ]; then
      echo "::notice::${container} is running ${running_version}, newer than ${version}, and ${version} changes no server: nothing deployed, ${running_version} keeps serving."
      exit 0
    fi
    echo "::error::${container} is already running ${running_version}, newer than ${version}, and ${version} changes the server; refusing to downgrade the server. Ship the server change on the newest release line, take it out of this release, and re-tag before publishing the draft (docs/dev/releasing.md#release-lines)." >&2
    exit 1
  fi
fi

cd "$repo_dir"
# Fetch the commit itself rather than a branch: the tag may sit on a commit
# main has since moved past, and GitHub serves reachable commits by SHA.
git fetch origin "$sha"
git checkout --detach "$sha"
if [ "$(git rev-parse HEAD)" != "$sha" ]; then
  echo "::error::checkout is at $(git rev-parse HEAD), expected $sha" >&2
  exit 1
fi

# Build from the commit, not the working tree. `git archive` emits exactly the
# tree $sha records, so a local edit, an untracked file, or an ignored build
# output left in the checkout cannot reach the image while the line at the end
# reports $sha as serving. The tar arrives as the build context on stdin
# (`docker build -`), where --file names a path inside it; pipefail fails the
# deploy if either side fails.
git archive --format=tar "$sha" |
  sudo -n docker build \
    --file server/Dockerfile \
    --tag "$image" \
    -

if sudo -n docker container inspect "$container" >/dev/null 2>&1; then
  sudo -n docker stop "$container"
  sudo -n docker rm "$container"
fi

sudo -n docker run --detach \
  --name "$container" \
  --network host \
  --restart unless-stopped \
  --read-only \
  --tmpfs /tmp:rw,noexec,nosuid,size=64m \
  --mount type=bind,src=/var/lib/athenaeum,dst=/var/lib/athenaeum \
  --env-file /root/athenaeum.env \
  "$image"

# `docker run --detach` succeeds as soon as the container exists, so a server
# that crashes on start (a bad migration, a missing pepper) would otherwise pass.
# Wait for the liveness endpoint (which takes no sync ID), then confirm the container is
# the one just started and has not been restarting.
ready=false
for ((attempt = 1; attempt <= heartbeat_attempts; attempt++)); do
  if curl --fail --silent --show-error --max-time 5 --output /dev/null "$heartbeat_url"; then
    ready=true
    break
  fi
  sleep 1
done
if [ "$ready" != true ]; then
  echo "::error::${container} did not answer ${heartbeat_url} within ${heartbeat_attempts}s" >&2
  exit 1
fi

state="$(sudo -n docker inspect --format '{{.State.Running}} {{.Config.Image}} {{.RestartCount}}' "$container")"
if [ "$state" != "true ${image} 0" ]; then
  echo "::error::${container} is not the fresh ${image} container (running/image/restarts: ${state})" >&2
  exit 1
fi

echo "Athenaeum ${version} (${sha}) is serving."
}
exit $?
