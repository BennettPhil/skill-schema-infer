---
name: schema-infer
description: Infers a JSON Schema from one or more sample JSON documents
version: 0.1.0
license: Apache-2.0
---

# schema-infer

Infers a JSON Schema (draft-07) from sample JSON data. Give it one or more JSON documents and it produces a schema that describes their structure, types, and constraints.

## Instructions

When a user needs to generate a JSON Schema from existing data:

1. Run `./scripts/run.sh <file.json>` with one or more JSON files
2. The tool analyzes the structure and types of all documents
3. If multiple documents are provided, the schema merges them (union of all fields)
4. Use `--required` to mark fields present in all documents as required
5. Output is a JSON Schema to stdout

## Input Contract

| Input | Type | Required | Description |
|-------|------|----------|-------------|
| `<files...>` | positional | yes | One or more JSON files |
| `--required` | flag | no | Mark fields present in all samples as required |
| `--title <text>` | string | no | Schema title |
| `--pretty` | flag | no | Pretty-print output |
| `--help` | flag | no | Show usage |

## Output Contract

A JSON Schema (draft-07) object to stdout. Exit code 0 on success, 1 on error.
