#!/usr/bin/env python3
"""Maintainer build for Linux amd64. Requires Go 1.27.5 and Python 3.10+."""
import gzip
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
NAME = "fzf-linux-amd64"
FZF = "github.com/junegunn/fzf@v0.76.0"
UPDATES = {
    "golang.org/x/text": ("v0.45.0", "h1:cld7bVBlRl50y3P0xk8sJHwwJGrV9w1Nl2dBJV9SHvs="),
    "golang.org/x/sys": ("v0.44.0", "h1:ildZl3J4uzeKP07r2F++Op7E9B29JRUy+a27EibtBTQ="),
}
ENV = dict(os.environ, GOENV="off", GOWORK="off", GOTOOLCHAIN="local",
           GOFLAGS="", GOOS="linux", GOARCH="amd64", GOAMD64="v1", CGO_ENABLED="0")


def go(cwd, *args):
    return subprocess.check_output(["go", *args], cwd=cwd, env=ENV, text=True).strip()


def build(tmp):
    if go(tmp, "env", "GOVERSION") != "go1.27.5":
        raise RuntimeError("The pinned toolchain is Go 1.27.5")
    upstream = json.loads(go(tmp, "mod", "download", "-json", FZF))
    if upstream["Sum"] != "h1:RvGcWUMk6jxlNElCF8svSe4MzgfI0K57DnuFy5rbgbc=":
        raise RuntimeError("Unexpected fzf source")
    src = tmp / "src"
    shutil.copytree(upstream["Dir"], src, copy_function=shutil.copyfile)
    requirements = [f"-require={name}@{v}" for name, (v, _) in UPDATES.items()]
    go(src, "mod", "edit", "-go=1.27.0", *requirements)
    for name, (version, checksum) in UPDATES.items():
        mod = json.loads(go(src, "mod", "download", "-json", name))
        if (mod["Version"], mod["Sum"]) != (version, checksum):
            raise RuntimeError(f"Unexpected {name} source")
    go(src, "mod", "download")
    go(src, "mod", "verify")
    binary = tmp / "fzf"
    go(src, "build", "-trimpath", "-buildvcs=false", "-mod=readonly",
       "-ldflags", "-s -w -X main.version=0.76.0 -X main.revision=96b2a980+zsh-pro",
       "-o", str(binary), ".")
    if hashlib.sha256(binary.read_bytes()).hexdigest() != "267535c76e2454780654dd61437f53783d15f49c9ab559938892a7228a2d701a":
        raise RuntimeError("fzf build differs from the verified binary")

    # Only include modules actually linked into the Linux binary.
    files = {"bin/fzf": binary.read_bytes(), "bin/fzf-tmux": (src / "bin/fzf-tmux").read_bytes(),
             "LICENSE": (src / "LICENSE").read_bytes(), "licenses/Go": (Path(go(src, "env", "GOROOT")) / "LICENSE").read_bytes(),
             "licenses/fzf-src": (src / "src/LICENSE").read_bytes()}
    modules = []
    for line in go(src, "version", "-m", str(binary)).splitlines():
        if line.startswith("\tdep\t"):
            _, _, name, version, checksum = line.split("\t")
            modules.append(f"{name}\t{version}\t{checksum}\n")
            directory = Path(go(src, "list", "-m", "-f", "{{.Dir}}", name))
            license_file = next(x for x in (directory / "LICENSE", directory / "LICENSE.txt") if x.is_file())
            files["licenses/" + name.replace("/", "-")] = license_file.read_bytes()
    files["modules.tsv"] = "".join(modules).encode()
    return files


def main():
    with tempfile.TemporaryDirectory() as work:
        files = build(Path(work).resolve())
    target = ROOT / "vendor/plugins" / (NAME + ".tar.gz")
    # Keep metadata independent of checkout path, umask and build time.
    with io.BytesIO() as raw:
        with tarfile.open(fileobj=raw, mode="w", format=tarfile.USTAR_FORMAT) as archive:
            for name, content in sorted(files.items()):
                entry = tarfile.TarInfo(NAME + "/" + name)
                entry.mode = 0o755 if name.startswith("bin/") else 0o644
                entry.size = len(content)
                archive.addfile(entry, io.BytesIO(content))
        with target.open("wb") as out, gzip.GzipFile(filename="", fileobj=out, mode="wb", mtime=0) as zipped:
            zipped.write(raw.getvalue())
    for manifest, path in [(target.parent / "SHA256SUMS", target),
                           (ROOT / "SOURCE.sha256", target.parent / "SHA256SUMS")]:
        lines = manifest.read_bytes().splitlines(keepends=True)
        indexes = [i for i, line in enumerate(lines) if line[66:].strip() == path.relative_to(manifest.parent).as_posix().encode()]
        index, = indexes
        lines[index] = hashlib.sha256(path.read_bytes()).hexdigest().encode() + lines[index][64:]
        manifest.write_bytes(b"".join(lines))


if __name__ == "__main__":
    main()
