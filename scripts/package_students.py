#!/usr/bin/env python3
"""Package the student code, guides and report walkthrough.

From the repository folder run:
    python3 scripts/package_students.py --output ../DDCorr_student_package.zip

The code handout includes the completed Iceland report. Share Iceland100.zip
alongside it for students who want to rerun the lab on the SAC recordings.
"""
import argparse
import hashlib
from pathlib import Path
import zipfile


def course_files(root):
    files = [root / name for name in ("README.md", "DDCorr.toml", "Project.toml", "Manifest.toml", "requirements-download.txt")]
    formats = {".cc", ".csv", ".html", ".md", ".png", ".toml", ".txt", ".jl", ".py", ".json"}
    for directory in ("bin", "src", "scripts", "test", "docs", "tools", "examples"):
        files.extend(p for p in (root / directory).rglob("*")
                     if p.is_file() and p.suffix in formats and "__pycache__" not in p.parts
                     and "synthetic" not in p.relative_to(root).parts)
    return sorted(set(files))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--output", type=Path, required=True, help="Destination ZIP file.")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    files = course_files(root)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    hashes = []
    archive_path = args.output.with_suffix(".zip.part")
    with zipfile.ZipFile(archive_path, "w", zipfile.ZIP_DEFLATED) as archive:
        for source in files:
            rel = source.relative_to(root).as_posix()
            contents = source.read_bytes()
            archive.writestr("DDCorr.jl/" + rel, contents)
            hashes.append(hashlib.sha256(contents).hexdigest() + "  " + rel)
        archive.writestr("DDCorr.jl/PACKAGE_CONTENTS.sha256", "\n".join(hashes) + "\n")
    archive_path.replace(args.output)
    print(f"Created {args.output.resolve()} with {len(files)} student files.")


if __name__ == "__main__":
    main()
