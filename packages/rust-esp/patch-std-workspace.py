# Point every crates.io package in std's Cargo.lock at its copy in
# vendor/<name>-<version>, through the std workspace's [patch.crates-io].
# Unlike source replacement, the patch only applies to std's workspace, so
# -Zbuild-std works offline without touching the user's own dependencies.
import collections
import sys
import tomllib

library = sys.argv[1]
with open(f"{library}/Cargo.lock", "rb") as f:
    lock = tomllib.load(f)

packages = [p for p in lock["package"] if p.get("source", "").startswith("registry+")]
count = collections.Counter(p["name"] for p in packages)
patches = []
for p in sorted(packages, key=lambda p: (p["name"], p["version"])):
    name, version = p["name"], p["version"]
    key = name if count[name] == 1 else f"{name}-{version}"
    patches.append(f'"{key}" = {{ package = "{name}", path = "vendor/{name}-{version}" }}\n')

with open(f"{library}/Cargo.toml") as f:
    manifest = f.read()
header = "[patch.crates-io]\n"
assert header in manifest
manifest = manifest.replace(header, header + "".join(patches), 1)
with open(f"{library}/Cargo.toml", "w") as f:
    f.write(manifest)
