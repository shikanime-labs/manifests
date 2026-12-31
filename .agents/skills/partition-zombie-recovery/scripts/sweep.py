#!/usr/bin/env python3
"""Partition blast-radius sweep: stranded Longhorn engines, zombie pods,
starved share-managers. Read-only; runs from an agent box with SSH access
to a control-plane node.

Covers the surface proposed in manifests#3664 (audit-gap series).
"""

import argparse
import json
import subprocess
import sys
from datetime import datetime, timedelta, timezone


def kubectl_json(args, ssh_host, kubectl):
    cmd = [
        "ssh",
        "-o",
        "BatchMode=yes",
        "-o",
        "ConnectTimeout=15",
        ssh_host,
        f"export KUBECONFIG=/etc/rancher/rke2/rke2.yaml; {kubectl} {args}",
    ]
    out = subprocess.run(cmd, capture_output=True, text=True, timeout=180)
    if out.returncode != 0:
        sys.exit(f"kubectl failed: {out.stderr.strip()[:300]}")
    return json.loads(out.stdout)


def since_text(when, now):
    if not when:
        return "since=unknown"
    delta = now - datetime.fromisoformat(when.replace("Z", "+00:00"))
    hours = delta.total_seconds() / 3600
    return (
        f"stuck={hours:.1f}h"
        if hours >= 1
        else f"stuck={delta.total_seconds() / 60:.0f}m"
    )


def engine_stuck_since(engine):
    """Best-effort stuck-since from condition transition times."""
    stamps = [
        c.get("lastTransitionTime")
        for c in engine.get("status", {}).get("conditions", [])
        if c.get("lastTransitionTime")
    ]
    return max(stamps) if stamps else None


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument(
        "--ssh-host",
        default="root@ashira.taila659a.ts.net",
        help="control-plane node to reach kubectl on",
    )
    ap.add_argument("--kubectl", default="/var/lib/rancher/rke2/bin/kubectl")
    ap.add_argument("--pod-stuck-minutes", type=int, default=15)
    ap.add_argument("--engine-stuck-minutes", type=int, default=15)
    args = ap.parse_args()
    now = datetime.now(timezone.utc)
    findings, observations = [], []

    volumes = {
        v["metadata"]["name"]: v
        for v in kubectl_json(
            "get volumes.longhorn.io -A -o json", args.ssh_host, args.kubectl
        )["items"]
    }

    # 1. engines not running, with their volume's state (AC: full list).
    # Fleet baseline: share-managed (RWX) engines read state=unknown while
    # healthy; detached volumes idle their engines too. The wedge
    # signature (manifests#3658) is a non-running engine on a volume
    # still attaching/detaching, or a stopped engine on an attached one.
    WEDGE_VOLUME_STATES = {"attaching", "attaching-error", "detaching"}
    engines = kubectl_json(
        "get engines.longhorn.io -A -o json", args.ssh_host, args.kubectl
    )["items"]
    for e in engines:
        state = e.get("status", {}).get("state", "unknown")
        if state == "running":
            continue
        vol_name = e["metadata"]["name"].rsplit("-e-", 1)[0]
        vol = volumes.get(vol_name)
        vol_state = vol.get("status", {}).get("state", "missing") if vol else "missing"
        since = engine_stuck_since(e)
        line = (
            f"[engine] {e['metadata']['namespace']}/{e['metadata']['name']}"
            f" state={state} volume={vol_name}({vol_state})"
            f" {since_text(since, now)}"
        )
        if vol_state in WEDGE_VOLUME_STATES:
            findings.append(
                line + "  <-- FINDING (volume mid-attach, engine not running)"
            )
        elif state == "stopped" and vol_state == "attached":
            findings.append(line + "  <-- FINDING (controller lost a live engine)")
        elif vol_state == "detached":
            observations.append(line + "  (detached volume: engine idle, normal)")
        else:
            observations.append(line + "  (fleet baseline for share-managed engine)")

    # 2. pods deleting longer than the threshold (AC: zombie detector)
    pods = kubectl_json("get pods -A -o json", args.ssh_host, args.kubectl)["items"]
    for p in pods:
        del_ts = p["metadata"].get("deletionTimestamp")
        if not del_ts:
            continue
        age_min = (
            now - datetime.fromisoformat(del_ts.replace("Z", "+00:00"))
        ).total_seconds() / 60
        if age_min < args.pod_stuck_minutes:
            continue
        statuses = p.get("status", {}).get("containerStatuses") or []
        runtime = (
            "no-runtime-container" if not statuses else "containerStatuses-present"
        )
        findings.append(
            f"[pod] {p['metadata']['namespace']}/{p['metadata']['name']}"
            f" node={p['spec'].get('nodeName', '?')} deleting-for={age_min:.1f}m"
            f" runtime={runtime}  <-- FINDING"
        )

    # 3. share-managers not ready while their volume is not attached
    for p in pods:
        name = p["metadata"]["name"]
        if (
            not name.startswith("share-manager-")
            or p["metadata"]["namespace"] != "longhorn-system"
        ):
            continue
        ready = any(
            c.get("ready") for c in p.get("status", {}).get("containerStatuses", [])
        )
        if ready:
            continue
        vol_name = name.removeprefix("share-manager-")
        vol = volumes.get(vol_name)
        vol_state = vol.get("status", {}).get("state", "missing") if vol else "missing"
        line = f"[share] {name} ready=0/1 volume={vol_name}({vol_state})"
        if vol_state != "attached":
            findings.append(line + "  <-- FINDING")
        else:
            observations.append(line + "  (volume attached: starting)")

    stamp = now.strftime("%Y-%m-%dT%H:%MZ")
    print(f"PARTITION BLAST-RADIUS SWEEP {stamp}")
    for line in observations + findings:
        print(line)
    print(f"RESULT: {len(findings)} findings, {len(observations)} observations")
    sys.exit(1 if findings else 0)


if __name__ == "__main__":
    main()
