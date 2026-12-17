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

# Draw the figures of the chapter drawn from data into $OUT (default: out/
# below the working directory):
# - the SQL scripts exposure_w, uwn_layers and uwn_noise write the GeoJSON
#   layers of three maps of the underwater-noise case study, and hull.sql the
#   layers of the hull of a ro-ro vessel from the table ShipsRigid of chapter 4,
#   all from the AIS database of the book, AIS_DB (default: ais), after
#   ships_noise.sql and tcbuffer_case_study.sql; hybrid_pdf.py draws each job
#   job_<map>.json as a vector PDF with QGIS over the OpenStreetMap vector tiles,
#   with render_map.py of chapter5/figures;
# - noise_region_job.py and encounter_sea_job.py write the layers and the jobs
#   of the noise region of the fishing vessel and of the acoustic encounter at
#   sea from the same database, over the same vector basemap as the storms, and
#   hybrid_pdf.py draws them;
# - storms_jobs.py writes the layers and the jobs of the three maps of the
#   Atlantic storms from STORMS_DB (default: storms, built by storms/storms.sql
#   with year=2024), each over a basemap of the OpenStreetMap vector tiles merged
#   by extract_base.py of chapter10/figures, and hybrid_pdf.py draws each job
#   storms_<map>.json as a vector PDF;
# - fig_dist_tcbuffer.py writes the TikZ of the two panels of the turning points
#   of the temporal distance of a temporal circular buffer, to a point and to
#   another temporal circular buffer, at the instants MobilityDB answers, which
#   the chapter holds inline; given the chapter as CHAPTER3 (its chapter3.tex),
#   it checks that the chapter holds them unchanged;
# - make_figures_soundings.sh draws the figures of the temporal point clouds and
#   of the use case on seabed surveys, from the tables of
#   ../soundings/load_soundings.sql in the same database, and the scale bars of
#   the maps of the moving regions, with scalebars.py.
# The usual libpq variables (PGHOST, PGPORT, PGUSER) select the server. QGIS_PY
# is the Python of QGIS, for instance python3 on a Linux installation of QGIS;
# by default it is the QGIS 3.40 installation of Windows called from WSL, as in
# chapter4/figures/render.sh, which needs $OUT on a Windows drive (/mnt/c/...).
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
CH5="$HERE/../../chapter5/figures"
export OUT=${OUT:-$PWD/out}
AIS_DB=${AIS_DB:-ais}
STORMS_DB=${STORMS_DB:-storms}
mkdir -p "$OUT"
for f in exposure_w uwn_layers uwn_noise; do
  psql -X -v ON_ERROR_STOP=1 -d "$AIS_DB" -v out="$OUT" -f "$HERE/$f.sql"
done
psql -X -v ON_ERROR_STOP=1 -d "$AIS_DB" -v out="$OUT" -f "$HERE/hull.sql"
python3 "$HERE/storms_jobs.py" "$STORMS_DB" "$OUT"
AIS_DB="$AIS_DB" python3 "$HERE/noise_region_job.py" "$OUT"
AIS_DB="$AIS_DB" python3 "$HERE/encounter_sea_job.py" "$OUT"
cp "$HERE/hybrid_pdf.py" "$CH5/render_map.py" \
  "$HERE"/job_*.json "$OUT/"

if [ -n "$QGIS_PY" ]; then
  RUN=($QGIS_PY)
else
  QGIS=$(ls -d "/mnt/c/Program Files/QGIS 3.40"* | sort -V | tail -1)
  RUN=(cmd.exe /c "C:\\Program Files\\$(basename "$QGIS")\\bin\\python-qgis-ltr.bat")
fi
cd "$OUT"
for m in hull:ais_hull_turn exposure_w:ais_exposure_w \
         traversed_area_uwn:traversed_area_uwn shortest_line_uwn:shortest_line_uwn; do
  timeout 900 "${RUN[@]}" hybrid_pdf.py "job_${m%%:*}.json" "${m##*:}.pdf" 2>&1 |
    grep -E 'wrote|Error|Traceback' || true
done
# The maps over the vector basemap of vector_base.py, each with the width at which
# the book prints it: \textwidth (117 mm), 0.8\textwidth for the map of Tampa,
# 0.9\textwidth for the noise region and 0.45\textwidth for the encounter at sea
for m in storms_tpoint:117 storms_tgeo:117 storms_tcbuffer:117 storms_tampa:93.6 \
         ais_noise_region:105.3 ais_encounter_sea_a:52.65 ais_encounter_sea_b:52.65; do
  timeout 900 "${RUN[@]}" hybrid_pdf.py "${m%%:*}.json" "${m%%:*}.pdf" 2>&1 |
    grep -E 'wrote|Error|Traceback' || true
  # The wind radii, the circles and the coasts, borders and streets of the basemap
  # are lines of many vertices, closer together than a pixel of the map as the book
  # prints it: pdf_simplify.py of chapter7/figures simplifies them below half a
  # printed pixel, with the Python of PIKEPDF_PY (pikepdf and shapely)
  "${PIKEPDF_PY:-python3}" "$HERE/../../chapter7/figures/pdf_simplify.py" \
    "${m%%:*}.pdf" "${m%%:*}.pdf" "${m##*:}"
done

# The circle at the turning point, the end of the shortest line, and the
# fraction of the interval at which the turning point lies, as the database
# answers them
read -r CX CY R LX LY FRAC < <(PGTZ=UTC psql -d "$AIS_DB" -XAt -F ' ' -c "
  WITH d AS (SELECT tcbuffer '[Cbuffer(Point(4 4),2)@2001-01-01,
    Cbuffer(Point(16 15),5)@2001-01-04]' AS cb, geometry 'Point(14 3)' AS q),
  c AS (SELECT getTimestamp(nearestApproachInstant(cb, q)) AS t,
    ST_StartPoint(shortestLine(cb, q)) AS l, cb FROM d),
  v AS (SELECT valueAtTimestamp(cb, t) AS c, l, t FROM c)
  SELECT ST_X(point(c)), ST_Y(point(c)), radius(c), ST_X(l), ST_Y(l),
    extract(epoch FROM t - timestamptz '2001-01-01') / (3 * 86400) FROM v")
# The fractions of the interval at which the two buffers begin and stop
# touching, the instants of their temporal distance whose value is 0
read -r FIN FOUT < <(PGTZ=UTC psql -d "$AIS_DB" -XAt -F ' ' -c "
  WITH d AS (SELECT tcbuffer '[Cbuffer(Point(4 16),2)@2001-01-01,
    Cbuffer(Point(16 4),2)@2001-01-03]' <-> tcbuffer '[Cbuffer(Point(4 4),2)@2001-01-01,
    Cbuffer(Point(16 16),2)@2001-01-03]' AS dist),
  z AS (SELECT extract(epoch FROM getTimestamp(i) - timestamptz '2001-01-01') / (2 * 86400) AS f
    FROM d, unnest(instants(dist)) i WHERE getValue(i) = 0)
  SELECT min(f), max(f) FROM z")
python3 "$HERE/fig_dist_tcbuffer.py" "$OUT" "$CX" "$CY" "$R" "$LX" "$LY" "$FRAC" \
  "$FIN" "$FOUT" ${CHAPTER3:+"$CHAPTER3"}
AIS_DB="$AIS_DB" bash "$HERE/make_figures_soundings.sh"
