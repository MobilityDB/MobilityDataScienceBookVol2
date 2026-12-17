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

"""Draw the MapLibre basemap of a dashboard printed by capture.py as vectors.

capture.py prints the canvas on which MapLibre GL draws the basemap of a dashboard as one image,
and records its extent and zoom in <capture>_canvas.json. This script draws the vector basemap of
the book over that extent, from the tiles the canvas draws at that zoom, with the rules of the maps
of chapter 8 (job of chapter8/figures/mapjob.py: land, water, rivers, the buildings in the color of
the dashboards and the roads), and puts it in place of
the image: the image becomes a form of the basemap page drawn in the same unit square, so the data,
the labels and the panels of the page stay above it and the clip of the map still applies.

    python3 canvas_vector.py job <capture.pdf> <out>
        writes <out>/<name>_basemap.json, which chapter8/figures/render.sh renders
    python3 canvas_vector.py place <capture.pdf> <basemap.pdf> <result.pdf>
        puts the rendered basemap in place of the canvas image (Python with pikepdf)
"""
import json
import math
import os
import sys

# The buildings of the dashboards (dashboard_geofence.html and the pages of the map servers)
BUILDINGS = "#d9d0c9"


def job(capture, out):
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                                    "chapter8", "figures"))
    from mapjob import extent3857
    from mapjob import job as mapjob
    with open(capture[:-4] + "_canvas.json") as f:
        c = json.load(f)
    name = os.path.basename(capture)[:-4] + "_basemap"
    # The tiles the canvas draws: MapLibre reads a vector source at the zoom of the map rounded
    # down, up to the source's maxzoom (14 for Shortbread), so the buildings, which the tiles of
    # zoom 14 alone carry, are drawn where the dashboard draws them
    spec = mapjob(out, name, extent3857(*c["bounds"]), c["print_width_mm"] / 25.4, [],
                  buildings=BUILDINGS, zoom=min(14, math.floor(c["zoom"])))
    print("wrote", os.path.join(out, name + ".json"), spec["size"])


def place(capture, basemap, result):
    import pikepdf
    with open(capture[:-4] + "_canvas.json") as f:
        c = json.load(f)
    pdf = pikepdf.open(capture, allow_overwriting_input=True)
    page = pdf.pages[0]
    xo = page.Resources.XObject
    names = [k for k, x in xo.items() if x.get("/Subtype") == "/Image"
             and [int(x.Width), int(x.Height)] == c["pixels"]]
    if len(names) != 1:
        sys.exit(f"{capture}: {len(names)} images of {c['pixels']} pixels, one expected")
    base = pikepdf.open(basemap)
    form = pdf.copy_foreign(base.pages[0].as_form_xobject())
    x0, y0, x1, y1 = [float(v) for v in form.BBox]
    if not math.isclose((x1 - x0) / (y1 - y0), c["pixels"][0] / c["pixels"][1], rel_tol=0.01):
        sys.exit(f"{basemap}: aspect {(x1 - x0) / (y1 - y0):.4f}, the canvas has "
                 f"{c['pixels'][0] / c['pixels'][1]:.4f}")
    # The image fills the unit square of its placement; the form maps its box onto it
    form.Matrix = [1 / (x1 - x0), 0, 0, 1 / (y1 - y0), -x0 / (x1 - x0), -y0 / (y1 - y0)]
    xo[names[0]] = form
    pdf.remove_unreferenced_resources()
    pdf.save(result)
    print("wrote", result)


if __name__ == "__main__":
    {"job": job, "place": place}[sys.argv[1]](*sys.argv[2:])
