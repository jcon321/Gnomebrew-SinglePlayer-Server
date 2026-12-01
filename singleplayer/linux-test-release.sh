#!/bin/bash
# A stand-in for this repo's GitHub releases, for testing Gnomebrew's Single Player release list,
# download, SHA-256 check and unpacking on Linux without a real release. Zips a Linux test bundle
# (linux-test-bundle.sh; its symlinks followed, so it's big) as release TAG into RELEASES_DIR, with
# its bundle-info.ini, and adds the release to RELEASES_DIR/releases.json, which reads like
# GitHub's GET /repos/.../releases with file:// download URLs. Run it again with another TAG for a
# second release (the newest is listed first, as GitHub does). --no-maps leaves the 468 MB of maps
# out (the zones run without them, no pathing).
#
#   singleplayer/linux-test-release.sh /tmp/sp-bundle /tmp/sp-releases v0.0.1 [--no-maps]
#
# Then point Gnomebrew's [source] releases_url (a singleplayer.ini next to the exe, or sp_check's
# --pins) at file:///tmp/sp-releases/releases.json.
set -euo pipefail
bundle="${1:?usage: $0 BUNDLE_DIR RELEASES_DIR TAG [--no-maps]}"
releases="${2:?usage: $0 BUNDLE_DIR RELEASES_DIR TAG [--no-maps]}"
tag="${3:?usage: $0 BUNDLE_DIR RELEASES_DIR TAG [--no-maps]}"
no_maps="${4:-}"
mkdir -p "$releases/$tag"
script="$(dirname "$(realpath "$0")")/linux_test_release.py"
python3 -I "$script" "$(realpath "$bundle")" "$(realpath "$releases")" "$tag" "$no_maps"
