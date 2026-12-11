#!/usr/bin/env bash
# Dry-run the tag compliance policies and write one combined CSV.
#
# Usage: scripts/tag-report.sh <aws-profile> [region]
#   region defaults to ap-southeast-2
#
# Output: output/tags/<policy>/resources.json (Custodian)
#         output/tags/tag-compliance.csv       (combined, one row per resource)
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <aws-profile> [region]" >&2
  exit 1
fi

PROFILE="$1"
REGION="${2:-ap-southeast-2}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
POLICY="$ROOT/policies/aws/tag-compliance.yml"
OUT="$ROOT/output/tags"

if command -v custodian >/dev/null 2>&1; then
  CUSTODIAN=(custodian)
elif command -v uv >/dev/null 2>&1; then
  CUSTODIAN=(uv tool run --from c7n custodian)
else
  echo "custodian not found: install c7n, or install uv to run it on demand" >&2
  exit 1
fi

"${CUSTODIAN[@]}" validate "$POLICY"
"${CUSTODIAN[@]}" run --dryrun --profile "$PROFILE" --region "$REGION" -s "$OUT" "$POLICY"

python3 -I - "$OUT" "$REGION" <<'PY'
import csv, json, pathlib, re, sys

out, region = pathlib.Path(sys.argv[1]), sys.argv[2]
cc_keys = ["costcentre", "CostCentre"]  # either spelling is accepted
required = ["technical-owner", "business-owner", "data-classification"]
tags = cc_keys + required
id_keys = [
    "InstanceId", "VolumeId", "DBInstanceIdentifier", "DBClusterIdentifier",
    "serviceArn", "FunctionName", "TableName", "FileSystemId",
    "LoadBalancerArn", "LoadBalancerName", "VpcId", "KeyId", "ARN",
    "QueueUrl", "TopicArn", "Name",
]

rows, counts = [], {}
for f in sorted(out.glob("*/resources.json")):
    policy = f.parent.name
    resources = json.loads(f.read_text())
    counts[policy] = len(resources)
    for r in resources:
        rid = next((r[k] for k in id_keys if r.get(k)), "?")
        rtags = {t.get("Key"): t.get("Value") for t in r.get("Tags") or []}
        problems = []
        present = [k for k in cc_keys if k in rtags]
        if not any(re.fullmatch(r"[0-9]+", rtags[k] or "") for k in present):
            if not present:
                problems.append("costcentre missing")
            for k in present:
                v = rtags[k]
                problems.append(f"{k} not an integer ({v})" if v else f"{k} empty")
        for t in required:
            if not rtags.get(t):
                problems.append(f"{t} {'empty' if t in rtags else 'missing'}")
        dc = rtags.get("data-classification")
        if dc and dc not in ("public", "internal", "confidential", "restricted"):
            problems.append(f"data-classification invalid ({dc})")
        rows.append([policy, region, rid] + [rtags.get(t, "") for t in tags] + ["; ".join(problems)])

csv_path = out / "tag-compliance.csv"
with csv_path.open("w", newline="") as fh:
    w = csv.writer(fh)
    w.writerow(["policy", "region", "resource"] + tags + ["problems"])
    w.writerows(rows)

print()
for policy, n in counts.items():
    print(f"{n:5d}  {policy}")
print(f"{len(rows):5d}  total non-compliant -> {csv_path}")
PY
