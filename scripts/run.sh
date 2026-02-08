#!/usr/bin/env bash
set -euo pipefail

# schema-infer: infer JSON Schema from sample JSON documents

FILES=()
MARK_REQUIRED=false
TITLE=""
PRETTY=false

usage() {
  cat <<'EOF'
Usage: schema-infer [OPTIONS] <file.json> [file2.json ...]

Infer a JSON Schema from sample JSON data.

Options:
  --required       Mark fields present in all samples as required
  --title <text>   Schema title
  --pretty         Pretty-print output
  --help           Show this help message

Arguments:
  <file.json>      One or more JSON files to analyze
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --required) MARK_REQUIRED=true; shift ;;
    --title)    TITLE="$2"; shift 2 ;;
    --pretty)   PRETTY=true; shift ;;
    --help)     usage; exit 0 ;;
    -*)         echo "Error: unknown option '$1'" >&2; exit 1 ;;
    *)          FILES+=("$1"); shift ;;
  esac
done

if [ ${#FILES[@]} -eq 0 ]; then
  echo "Error: no input files provided" >&2
  usage >&2
  exit 1
fi

for f in "${FILES[@]}"; do
  if [ ! -f "$f" ]; then
    echo "Error: file '$f' does not exist" >&2
    exit 1
  fi
done

# Pass files as arguments to Python
ARGS=("${FILES[@]}")
python3 - "$MARK_REQUIRED" "$TITLE" "$PRETTY" "${ARGS[@]}" << 'PYEOF'
import json
import sys

mark_required = sys.argv[1] == "true"
title = sys.argv[2]
pretty = sys.argv[3] == "true"
files = sys.argv[4:]

def infer_type(value):
    if value is None:
        return {"type": "null"}
    if isinstance(value, bool):
        return {"type": "boolean"}
    if isinstance(value, int):
        return {"type": "integer"}
    if isinstance(value, float):
        return {"type": "number"}
    if isinstance(value, str):
        return {"type": "string"}
    if isinstance(value, list):
        if not value:
            return {"type": "array", "items": {}}
        item_schemas = [infer_type(item) for item in value]
        merged = merge_schemas(item_schemas)
        return {"type": "array", "items": merged}
    if isinstance(value, dict):
        return infer_object(value)
    return {}

def infer_object(obj):
    schema = {"type": "object", "properties": {}}
    for key, value in obj.items():
        schema["properties"][key] = infer_type(value)
    return schema

def merge_schemas(schemas):
    if not schemas:
        return {}
    if len(schemas) == 1:
        return schemas[0]

    types = set()
    all_properties = {}
    property_counts = {}
    items_schemas = []

    for s in schemas:
        t = s.get("type")
        if t:
            types.add(t)
        if t == "object":
            for prop, prop_schema in s.get("properties", {}).items():
                if prop not in all_properties:
                    all_properties[prop] = []
                    property_counts[prop] = 0
                all_properties[prop].append(prop_schema)
                property_counts[prop] += 1
        if t == "array" and "items" in s:
            items_schemas.append(s["items"])

    if len(types) == 1:
        t = types.pop()
        if t == "object":
            merged_props = {}
            for prop, prop_schemas in all_properties.items():
                merged_props[prop] = merge_schemas(prop_schemas)
            result = {"type": "object", "properties": merged_props}
            if mark_required:
                required = [p for p, c in property_counts.items() if c == len(schemas)]
                if required:
                    result["required"] = sorted(required)
            return result
        if t == "array" and items_schemas:
            return {"type": "array", "items": merge_schemas(items_schemas)}
        return {"type": t}
    else:
        return {"type": sorted(list(types))}

# Load all documents
documents = []
for f in files:
    with open(f) as fh:
        data = json.load(fh)
        if isinstance(data, list):
            documents.extend(data)
        else:
            documents.append(data)

# Infer schema from each document
schemas = [infer_type(doc) for doc in documents]

# Merge all schemas
if len(schemas) == 1:
    result = schemas[0]
else:
    result = merge_schemas(schemas)

# Add schema metadata
result["$schema"] = "http://json-schema.org/draft-07/schema#"
if title:
    result["title"] = title

indent = 2 if pretty else None
print(json.dumps(result, indent=indent))
PYEOF
