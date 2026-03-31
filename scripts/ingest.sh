#!/usr/bin/env bash
# ingest.sh — Validate and normalize volunteer applications from CSV to JSON
# Usage: bash scripts/ingest.sh
# Input:  data/applications.csv
# Output: data/validated-applications.json

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
INPUT_CSV="${PROJECT_ROOT}/data/applications.csv"
OUTPUT_JSON="${PROJECT_ROOT}/data/validated-applications.json"

if [[ ! -f "$INPUT_CSV" ]]; then
  echo "ERROR: Input file not found: $INPUT_CSV" >&2
  exit 1
fi

echo "Ingesting volunteer applications from: $INPUT_CSV"

# Count rows (excluding header)
TOTAL=$(awk 'NR>1 && NF>0' "$INPUT_CSV" | wc -l | tr -d ' ')
echo "Found $TOTAL application rows"

# Use Python for robust CSV parsing and JSON generation
PROJECT_ROOT_FOR_PY="$PROJECT_ROOT" python3 - <<'PYEOF'
import csv
import json
import re
import sys
import os
from datetime import datetime, timezone

project_root = os.environ["PROJECT_ROOT_FOR_PY"]
input_path = os.path.join(project_root, "data", "applications.csv")
output_path = os.path.join(project_root, "data", "validated-applications.json")

REQUIRED_FIELDS = [
    "id", "name", "email", "phone", "skills", "availability",
    "interests", "max_hours_per_week", "commitment_months",
    "background_check_consent", "emergency_contact_name", "emergency_contact_phone"
]

def is_valid_email(email):
    return bool(re.match(r'^[^@]+@[^@]+\.[^@]+$', email.strip()))

def parse_skills(skills_str):
    if not skills_str or not skills_str.strip():
        return []
    return [s.strip().lower() for s in skills_str.split(",") if s.strip()]

def parse_bool(val):
    return str(val).strip().lower() in ("true", "yes", "1")

def parse_int(val, default=0):
    try:
        return int(str(val).strip())
    except (ValueError, TypeError):
        return default

applications = []
validation_errors = []

with open(input_path, newline="", encoding="utf-8") as f:
    reader = csv.DictReader(f)
    for i, row in enumerate(reader, start=2):  # start=2 because row 1 is header
        app_id = row.get("id", "").strip()
        if not app_id:
            continue

        errors = []
        name = row.get("name", "").strip()
        email = row.get("email", "").strip()
        phone = row.get("phone", "").strip()
        skills_raw = row.get("skills", "").strip()
        availability = row.get("availability", "").strip()
        interests = row.get("interests", "").strip()
        max_hours = parse_int(row.get("max_hours_per_week", "0"))
        commitment = parse_int(row.get("commitment_months", "0"))
        bg_consent = parse_bool(row.get("background_check_consent", "false"))
        ec_name = row.get("emergency_contact_name", "").strip()
        ec_phone = row.get("emergency_contact_phone", "").strip()
        notes = row.get("notes", "").strip()

        if not name:
            errors.append("missing name")
        if not email or not is_valid_email(email):
            errors.append("missing or invalid email")
        if not availability:
            errors.append("missing availability")
        if not interests:
            errors.append("missing interests")
        if not ec_name:
            errors.append("missing emergency contact name")

        skills = parse_skills(skills_raw)

        app = {
            "id": app_id,
            "name": name,
            "email": email,
            "phone": phone,
            "skills": skills,
            "availability_raw": availability,
            "interests": [i.strip().lower() for i in interests.split(",") if i.strip()],
            "max_hours_per_week": max_hours,
            "commitment_months": commitment,
            "background_check_consent": bg_consent,
            "emergency_contact": {
                "name": ec_name,
                "phone": ec_phone
            },
            "notes": notes,
            "validation_errors": errors,
            "is_complete": len(errors) == 0
        }
        applications.append(app)

        if errors:
            validation_errors.append({"id": app_id, "name": name, "errors": errors})

complete = [a for a in applications if a["is_complete"]]
incomplete = [a for a in applications if not a["is_complete"]]

output = {
    "ingested_at": datetime.now(timezone.utc).isoformat(),
    "source_file": "data/applications.csv",
    "total_rows": len(applications),
    "complete": len(complete),
    "incomplete_flagged": len(incomplete),
    "applications": applications
}

with open(output_path, "w", encoding="utf-8") as f:
    json.dump(output, f, indent=2)

print(f"Ingestion complete:")
print(f"  Total applications: {len(applications)}")
print(f"  Complete (all required fields): {len(complete)}")
print(f"  Incomplete (flagged): {len(incomplete)}")
if validation_errors:
    print(f"\nFlagged applications:")
    for ve in validation_errors:
        print(f"  {ve['id']} ({ve['name']}): {', '.join(ve['errors'])}")
print(f"\nOutput written to: {output_path}")
PYEOF

echo "Ingest complete."
