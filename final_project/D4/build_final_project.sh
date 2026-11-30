#!/usr/bin/env bash
# Salus D4 - Final Builder
#
# @author Ana Paula Tavares 68081
# @author Laura Silva 68469
# @author Xiaoji Wu 59800
#
# Creates final_project/ without changing the original D1, D2, D3, or D4
# files. The generated D3 migration outputs are deliberately excluded.

set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: bash D4/build_final_project.sh /path/to/D1-report.pdf" >&2
    exit 1
fi

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
D1_REPORT="$1"
FINAL_DIR="$PROJECT_ROOT/final_project"

if [[ ! -f "$D1_REPORT" ]]; then
    echo "D1 report not found: $D1_REPORT" >&2
    exit 1
fi

if [[ -e "$FINAL_DIR" ]]; then
    echo "final_project already exists. Rename or remove it after checking its contents, then run again." >&2
    exit 1
fi

mkdir -p "$FINAL_DIR/D1" "$FINAL_DIR/D2" "$FINAL_DIR/D3" "$FINAL_DIR/D4"

# D1: original report and its editable diagram.
cp "$D1_REPORT" "$FINAL_DIR/D1/$(basename "$D1_REPORT")"
# Include the original editable D1 diagram when it is next to the D1 report.
D1_DRAWIO="$(dirname "$D1_REPORT")/IBD2627_D1_Group11.drawio"
if [[ -f "$D1_DRAWIO" ]]; then
    cp "$D1_DRAWIO" "$FINAL_DIR/D1/"
fi

# D2: relational implementation and its demonstration assets.
cp "$PROJECT_ROOT/schema.sql" "$FINAL_DIR/D2/"
cp "$PROJECT_ROOT/data.sql" "$FINAL_DIR/D2/"
cp "$PROJECT_ROOT/procedures.sql" "$FINAL_DIR/D2/"
cp "$PROJECT_ROOT/queries.sql" "$FINAL_DIR/D2/"
cp "$PROJECT_ROOT/test.sql" "$FINAL_DIR/D2/"
cp "$PROJECT_ROOT/negative_tests.sql" "$FINAL_DIR/D2/"
cp "$PROJECT_ROOT/README.md" "$FINAL_DIR/D2/"
cp "$PROJECT_ROOT/IBD2627_D2_Group11.drawio" "$FINAL_DIR/D2/"

if [[ -f "$PROJECT_ROOT/IBD2627_D2_Group11_Demo.mp4" ]]; then
    cp "$PROJECT_ROOT/IBD2627_D2_Group11_Demo.mp4" "$FINAL_DIR/D2/"
fi

# D3 and D4: retain source scripts and reports, but never include local export
# files created by a migration or previous benchmark terminal outputs.
rsync -a \
    --exclude 'generated/' \
    --exclude '*_output.txt' \
    --exclude '.DS_Store' \
    "$PROJECT_ROOT/D3/" "$FINAL_DIR/D3/"

rsync -a \
    --exclude '*_output.txt' \
    --exclude 'README.local.md' \
    --exclude 'README_Xiaoji_draft_*.md' \
    --exclude 'local_experiments_small/' \
    --exclude 'D4_benchmarks_folha_de_trabalho_v1.xlsx' \
    --exclude 'dump-salus_d4-202611262259.sql' \
    --exclude '.DS_Store' \
    "$PROJECT_ROOT/D4/" "$FINAL_DIR/D4/"

cat > "$FINAL_DIR/README.md" <<'EOF'
# Salus Group Database Project - Final Submission

This directory contains the final material for all four deliverables:

- `D1/` - requirements analysis and conceptual-model report;
- `D2/` - PostgreSQL relational implementation;
- `D3/` - MongoDB migration, document model, queries, and analysis;
- `D4/` - performance profiling, indexes, optimization, benchmark data, and report.

See the README file inside each deliverable folder for its execution steps.
EOF

echo "Created: $FINAL_DIR"
