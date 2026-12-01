"""linux-test-release.sh's work: the zip, bundle-info.ini and releases.json (see that script)."""

import datetime
import hashlib
import json
import os
import sys
import zipfile


def bundle_ini(bundle, tag, no_maps):
    """The bundle's bundle.ini as release TAG (without Maps' line when they're left out)."""
    lines = []
    for line in open(os.path.join(bundle, "bundle.ini")).read().splitlines():
        if line.startswith("version="):
            line = "version=" + tag
        if no_maps and line.startswith("Maps="):
            continue
        lines.append(line)
    return "\n".join(lines) + "\n"


def main():
    bundle, releases, tag, no_maps = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] == "--no-maps"
    name = "gnomebrew-sp-server-%s-win64.zip" % tag
    zip_path = os.path.join(releases, tag, name)
    ini = bundle_ini(bundle, tag, no_maps)
    unpacked = len(ini)
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED, compresslevel=1) as z:
        z.writestr("bundle.ini", ini)
        for root, dirs, files in os.walk(bundle, followlinks=True):
            dirs.sort()
            rel_root = os.path.relpath(root, bundle)
            top = rel_root.split(os.sep)[0]
            if no_maps and top == "Maps":
                dirs[:] = []
                continue
            for f in sorted(files):
                arc = os.path.normpath(os.path.join(rel_root, f)).replace(os.sep, "/")
                if arc == "bundle.ini":
                    continue
                path = os.path.join(root, f)
                z.write(path, arc)
                unpacked += os.path.getsize(path)

    digest = hashlib.sha256()
    with open(zip_path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    sha = digest.hexdigest()
    size = os.path.getsize(zip_path)
    info = ini + "\n[zip]\nname=%s\nsize=%d\nunpacked=%d\nsha256=%s\n" % (name, size, unpacked, sha)
    with open(os.path.join(releases, tag, "bundle-info.ini"), "w") as f:
        f.write(info)

    listing = os.path.join(releases, "releases.json")
    data = json.load(open(listing)) if os.path.exists(listing) else []
    data = [r for r in data if r["tag_name"] != tag]

    def url(file_name):
        return "file://" + os.path.join(releases, tag, file_name)

    data.insert(0, {
        "tag_name": tag,
        "name": "Single player server " + tag,
        "draft": False,
        "prerelease": False,
        "published_at": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "html_url": "https://github.com/jcon321/Gnomebrew-SinglePlayer-Server/releases/tag/" + tag,
        "assets": [
            {"name": name, "size": size, "browser_download_url": url(name), "digest": "sha256:" + sha},
            {"name": "bundle-info.ini", "size": len(info), "browser_download_url": url("bundle-info.ini")},
        ],
    })
    with open(listing, "w") as f:
        json.dump(data, f, indent=1)
    print("%s: %s (%d bytes, unpacked %d), sha256 %s" % (tag, zip_path, size, unpacked, sha))


main()
