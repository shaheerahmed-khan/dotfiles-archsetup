---
name: graphify
description: "Use for any question about a codebase, its architecture, file relationships, or project content — especially when graphify-out/ exists, where the question should be treated as a graphify query first."
origin: Graphify-Labs/graphify
---

# /graphify

Turn any folder of files into a navigable knowledge graph with community detection, an honest audit trail, and three outputs: interactive HTML, GraphRAG-ready JSON, and a plain-language GRAPH_REPORT.md.

## Usage

```
/graphify                                             # full pipeline on current directory
/graphify <path>                                      # full pipeline on specific path
/graphify https://github.com/<owner>/<repo>           # clone repo then run full pipeline
/graphify <path> --mode deep                          # thorough extraction
/graphify <path> --update                             # incremental - re-extract only new/changed files
/graphify <path> --cluster-only                       # rerun clustering on existing graph
/graphify <path> --no-viz                             # skip visualization, just report + JSON
/graphify <path> --svg                                # also export graph.svg
/graphify <path> --graphml                            # export graph.graphml (Gephi, yEd)
/graphify <path> --neo4j                              # generate cypher.txt for Neo4j
/graphify <path> --wiki                               # build agent-crawlable wiki
/graphify query "<question>"                          # BFS traversal - broad context
/graphify query "<question> --dfs"                    # DFS - trace a specific path
/graphify path "AuthModule" "Database"                # shortest path between two concepts
/graphify explain "SwinTransformer"                   # plain-language explanation of a node
```

## What graphify is for

Drop any folder of code, docs, papers, images, or video into graphify and get a queryable knowledge graph. Persistent across sessions, honest audit trail (EXTRACTED/INFERRED/AMBIGUOUS), community detection surfaces cross-document connections you wouldn't think to ask about.

## Fast path — existing graph

Before doing anything else, check whether `graphify-out/graph.json` exists relative to the current working directory. If it exists AND the user's request is a natural-language question about the codebase (e.g. "How does X work?", "What calls Y?"): **skip extraction steps and jump straight to query.** Run `graphify query "<question>"` immediately.

## Pipeline Overview

### Step 1 - Ensure graphify is installed
```bash
pip install graphifyy
# or: uv tool install --upgrade graphifyy
```

### Step 2 - Detect files
```bash
python -c "
import json
from graphify.detect import detect
from pathlib import Path
result = detect(Path('.'))
print(json.dumps(result, ensure_ascii=False))
"
```

### Step 3 - Extract entities and relationships

**Part A - Structural extraction (code files, no LLM needed):**
```bash
python -c "
import json
from graphify.extract import collect_files, extract
from pathlib import Path
# AST extraction for code files
"
```

**Part B - Semantic extraction (docs, papers, images):**
- Uses Gemini if `GEMINI_API_KEY` is set
- Otherwise falls back to the host agent (LLM)

### Step 4 - Build graph, cluster, analyze
```bash
python -c "
from graphify.build import build_from_json
from graphify.cluster import cluster, score_all
from graphify.analyze import god_nodes, surprising_connections
from graphify.report import generate
from graphify.export import to_json
"
```

### Step 5 - Label communities
Give each community a 2-5 word plain-language name.

### Step 6 - Generate outputs
- `graph.html` - interactive visualization
- `GRAPH_REPORT.md` - audit report
- `graph.json` - raw graph data

## Query Mode

When `graphify-out/graph.json` already exists:

```bash
graphify query "How does authentication work?"
graphify query "What calls the database layer?" --dfs
graphify path "UserController" "Database"
explain "UserService"
```

## Key Concepts

### God Nodes
Highly connected nodes that appear across multiple communities. These are architectural linchpins.

### Community Detection
Groups of closely related nodes. Surfaces cross-document connections.

### Audit Trail
Every node and edge is tagged:
- **EXTRACTED**: Directly from source
- **INFERRED**: Derived by graphify
- **AMBIGUOUS**: Uncertain relationship

## Integration with Other Skills

| Pair With | For |
|-----------|-----|
| `code-review` | Understand architecture before reviewing |
| `debug-methodical` | Trace data flow through codebase |
| `doc-sync` | Identify undocumented components |
| `api-design` | Map existing API surface |
