"""Synchronize local-network debug entries in built Runner Info.plist."""

import os
import plistlib
from pathlib import Path

BONJOUR_KEY = "_dartVmService._tcp"
USAGE_TEXT = (
    "Allow Flutter development tools on your computer to connect to this app "
    "over the local network for debugging."
)


def patch_vm_service_keys(payload: dict) -> None:
    cfg = os.environ.get(
        "FLUTTER_BUILD_MODE", os.environ.get("CONFIGURATION", "")
    ).lower()
    enable_debug_net = (
        "release" not in cfg
        and ("debug" in cfg or "profile" in cfg)
        and os.environ.get("DISABLE_PORT_PUBLICATION") != "YES"
    )
    current = list(payload.get("NSBonjourServices", []))
    if enable_debug_net or BONJOUR_KEY in current:
        pruned = [svc for svc in current if svc != BONJOUR_KEY]
        if enable_debug_net or pruned:
            payload["NSBonjourServices"] = pruned
        else:
            payload.pop("NSBonjourServices", None)
    if enable_debug_net:
        payload.setdefault("NSLocalNetworkUsageDescription", USAGE_TEXT)
    elif payload.get("NSLocalNetworkUsageDescription") == USAGE_TEXT:
        payload.pop("NSLocalNetworkUsageDescription", None)


def execute() -> None:
    plist_file = Path(os.environ["BUILT_PRODUCTS_DIR"]) / os.environ["INFOPLIST_PATH"]
    if not plist_file.is_file():
        return
    original_bytes = plist_file.read_bytes()
    loaded = plistlib.loads(original_bytes)
    updated = dict(loaded)
    patch_vm_service_keys(updated)
    if updated != loaded:
        out_fmt = (
            plistlib.FMT_BINARY
            if original_bytes.startswith(b"bplist")
            else plistlib.FMT_XML
        )
        plist_file.write_bytes(plistlib.dumps(updated, fmt=out_fmt, sort_keys=False))


if __name__ == "__main__":
    execute()
