"""Verify built .app bundle contains no kernel EVC archives or dynamic sources."""

import sys
from pathlib import Path

BLOCKED_FOLDERS = {"kernel_minimal", "kernel_dynamic", "platform_app", "platform_hot"}
BLOCKED_SUFFIXES = {".evc", ".qjs"}


def verify_app_bundle(bundle_dir: Path) -> None:
    if not bundle_dir.is_dir():
        sys.exit(f"error: Missing app bundle at {bundle_dir}")

    project_root = Path(__file__).resolve().parents[2]
    tracked_sources: dict[str, list[Path]] = {}
    for name in BLOCKED_FOLDERS:
        dir_path = project_root / name
        if not dir_path.is_dir():
            continue
        for src in dir_path.rglob("*.dart"):
            tracked_sources.setdefault(src.name, []).append(src)

    for entry in bundle_dir.rglob("*"):
        if entry.suffix in BLOCKED_SUFFIXES:
            sys.exit(f"error: Forbidden EVC binary found in bundle: {entry}")
        if (
            entry.name in BLOCKED_FOLDERS
            and entry.parent.name in {bundle_dir.name, "flutter_assets"}
        ):
            sys.exit(f"error: Forbidden kernel directory found in bundle: {entry}")
        if entry.is_file() and entry.name in tracked_sources:
            data = entry.read_bytes()
            if any(ref.read_bytes() == data for ref in tracked_sources[entry.name]):
                sys.exit(f"error: Forbidden kernel source found in bundle: {entry}")


if __name__ == "__main__":
    verify_app_bundle(Path(sys.argv[1]))
