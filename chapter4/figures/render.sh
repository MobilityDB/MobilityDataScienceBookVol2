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

# Render the map figures of a spec as vector PDFs in the directory $OUT (default:
# the working directory), which holds the layers and the spec written by an
# export script; the spec names its layers and its outputs relative to $OUT.
# spec_jobs.py writes a job per figure over the vector basemap of
# chapter3/figures/vector_base.py, which chapter3/figures/hybrid_pdf.py draws as
# it draws the maps of vessels of chapter 3, and pdf_simplify.py of
# chapter7/figures simplifies its lines below half a pixel of the width at which
# the book prints it, with the Python of PIKEPDF_PY (pikepdf and shapely).
# Usage: render.sh <spec.json>
# QGIS_PY is the Python of QGIS, for instance python3 on a Linux installation of
# QGIS; by default it is the QGIS 3.40 installation of Windows called from WSL,
# which needs $OUT on a Windows drive (/mnt/c/...).
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${OUT:-$PWD}
cd "$OUT"
cp "$HERE/../../chapter3/figures/hybrid_pdf.py" "$HERE/../../chapter5/figures/render_map.py" .
python3 "$HERE/spec_jobs.py" "$1" | while read -r job mm rest; do
  pdf=${job#job_}; pdf=${pdf%.json}.pdf
  if [ -n "$QGIS_PY" ]; then
    timeout 900 $QGIS_PY hybrid_pdf.py "$job" "$pdf"
  else
    QGIS=$(ls -d "/mnt/c/Program Files/QGIS 3.40"* | sort -V | tail -1)
    timeout 900 cmd.exe /c "C:\\Program Files\\$(basename "$QGIS")\\bin\\python-qgis-ltr.bat" \
      hybrid_pdf.py "$job" "$pdf" < /dev/null
  fi 2>&1 | grep -E 'wrote|Error|Traceback' || true
  "${PIKEPDF_PY:-python3}" "$HERE/../../chapter7/figures/pdf_simplify.py" "$pdf" "$pdf" "$mm"
done
