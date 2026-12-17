#!/bin/bash
#
# This MobilityDB code is provided under The PostgreSQL License.
# Copyright (c) 2025-2026, Université libre de Bruxelles and MobilityDB
# contributors
#
# Permission to use, copy, modify, and distribute this software and its
# documentation for any purpose, without fee, and without a written
# agreement is hereby granted, provided that the above copyright notice and
# this paragraph and the following two paragraphs appear in all copies.
#
# IN NO EVENT SHALL UNIVERSITE LIBRE DE BRUXELLES BE LIABLE TO ANY PARTY FOR
# DIRECT, INDIRECT, SPECIAL, INCIDENTAL, OR CONSEQUENTIAL DAMAGES, INCLUDING
# LOST PROFITS, ARISING OUT OF THE USE OF THIS SOFTWARE AND ITS DOCUMENTATION,
# EVEN IF UNIVERSITE LIBRE DE BRUXELLES HAS BEEN ADVISED OF THE POSSIBILITY
# OF SUCH DAMAGE.
#
# UNIVERSITE LIBRE DE BRUXELLES SPECIFICALLY DISCLAIMS ANY WARRANTIES,
# INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY
# AND FITNESS FOR A PARTICULAR PURPOSE. THE SOFTWARE PROVIDED HEREUNDER IS ON
# AN "AS IS" BASIS, AND UNIVERSITE LIBRE DE BRUXELLES HAS NO OBLIGATIONS TO
# PROVIDE MAINTENANCE, SUPPORT, UPDATES, ENHANCEMENTS, OR MODIFICATIONS.
#

# Render the QGIS jobs that the map scripts of this chapter write into $OUT with hybrid_pdf.py of
# chapter3/figures, the renderer of the maps of the book, each into the PDF its job names, and
# simplify each with pdf_simplify.py of chapter7/figures below half a pixel of the width at which
# the book prints it (print_width_mm of the job), with the Python of PIKEPDF_PY (pikepdf and
# shapely).
# Usage: render.sh <out> [<job>.json ...]      (default: every job of <out>)
# QGIS_PY is the Python of QGIS, for instance python3 on a Linux installation of QGIS; by default
# it is the QGIS 3.40 installation of Windows called from WSL, which needs <out> on a Windows
# drive (/mnt/c/...).
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$(cd "$1" && pwd)
shift
cd "$OUT"
cp "$HERE/../../chapter3/figures/hybrid_pdf.py" "$HERE/../../chapter5/figures/render_map.py" .
JOBS=${*:-$(ls *.json)}
for job in $JOBS; do
  job=$(basename "$job")
  read -r out mm < <(python3 -c "import json,sys; j=json.load(open(sys.argv[1]))
print(j['output'], j['print_width_mm'])" "$job")
  if [ -n "$QGIS_PY" ]; then
    timeout 900 $QGIS_PY hybrid_pdf.py "$job" "$out"
  else
    timeout 900 cmd.exe /c "C:\\Program Files\\QGIS 3.40.15\\bin\\python-qgis-ltr.bat" \
      hybrid_pdf.py "$job" "$out"
  fi 2>&1 | grep -E 'wrote|Error|Traceback|invalid' || true
  "${PIKEPDF_PY:-python3}" "$HERE/../../chapter7/figures/pdf_simplify.py" "$out" "$out" "$mm"
done
