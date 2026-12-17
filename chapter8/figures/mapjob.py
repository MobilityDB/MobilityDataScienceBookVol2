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

"""Write the data layers and the QGIS job of a map figure of chapter 8, which hybrid_pdf.py of
chapter3/figures renders.

A job states the extent of the map in EPSG:3857, its size in pixels of 300 dpi of its printed
width and that width, the vector basemap of chapter3/figures/vector_base.py (land #f2efe9, water
#aad3df, the lakes of at least a printed pixel, the rivers, and the roads, the buildings and the
boundaries on land when asked), merged into base_<map>.gpkg, and the
data layers, GeoJSON files in longitude and latitude, from bottom to top, as the jobs of
chapter5/figures (job_*.json) state theirs. A layer marked "image", a dense layer (more than some
30,000 marks) or a density surface, is drawn as an image of the printed pixels.
"""
import json
import os
import sys

from pyproj import Transformer

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                                "chapter3", "figures"))
from vector_base import basemap

TO3857 = Transformer.from_crs(4326, 3857, always_xy=True)
DPI = 300
LAND, WATER = "#f2efe9", "#aad3df"


def extent3857(lon0, lon1, lat0, lat1):
    x0, y0 = TO3857.transform(lon0, lat0)
    x1, y1 = TO3857.transform(lon1, lat1)
    return x0, x1, y0, y1


def padded(xs, ys, pad):
    """The extent of the points xs, ys of EPSG:3857 with a margin of pad meters."""
    return min(xs) - pad, max(xs) + pad, min(ys) - pad, max(ys) + pad


# The streets drawn: the roads of the Shortbread streets, without the footways, paths, steps,
# cycleways, service roads, tracks, railways and runways, which at the scale of these maps fill
# the blocks with white
ROADS = ("kind IN ('motorway', 'trunk', 'primary', 'secondary', 'tertiary', 'unclassified', "
         "'residential', 'living_street', 'busway')")


# The boundaries drawn: those on land, of every admin level the tiles hold
ON_LAND = "maritime IS NULL OR maritime = 0"


def size(extent, width_in):
    """The pixels of 300 dpi of a map of the extent printed width_in inches wide."""
    x0, x1, y0, y1 = extent
    w = round(width_in * DPI)
    return w, round(w * (y1 - y0) / (x1 - x0))


def rgba(c):
    """The color [r, g, b] or [r, g, b, a] (0-255) as QGIS reads it from a field."""
    return ",".join(str(int(v)) for v in (list(c) + [255])[:4])


def points(path, lons, lats, colors=None):
    """A GeoJSON file of points, with their color in the field color when given."""
    feats = []
    for i, (lon, lat) in enumerate(zip(lons, lats)):
        props = {"color": colors[i]} if colors is not None else {}
        feats.append({"type": "Feature", "properties": props,
                      "geometry": {"type": "Point", "coordinates": [float(lon), float(lat)]}})
    with open(path, "w") as f:
        json.dump({"type": "FeatureCollection", "features": feats}, f)


def geometry(path, geom):
    """A GeoJSON file of one geometry (a GeoJSON geometry dictionary)."""
    with open(path, "w") as f:
        json.dump({"type": "FeatureCollection", "features": [
            {"type": "Feature", "properties": {}, "geometry": geom}]}, f)


def job(out, name, extent, width_in, layers, streets="#ffffff", buildings=None, border=None,
        zoom=None):
    """Write <out>/<name>.json, the job of the map <name>.pdf printed width_in inches wide, its
    basemap of the tiles of zoom when given (vector_base.basemap)."""
    x0, x1, y0, y1 = extent
    # The rivers always, the roads, and every boundary on land dashed, as the maps of this
    # chapter draw them; a lake smaller than a printed pixel, in the square meters of EPSG:3857 in which
    # Shortbread states its way_area, is left out, as no printer could draw it
    pixel = (x1 - x0) / (width_in * DPI)
    base = basemap(out, f"base_{name}", "EPSG:3857", list(extent), width_in * 25.4, WATER, LAND,
                   water_min_area=pixel * pixel, rivers=True, buildings=buildings,
                   streets=streets, streets_filter=ROADS, border=border, border_width=0.15,
                   border_style="dash", border_filter=ON_LAND, zoom=zoom)
    spec = {"output": f"{name}.pdf", "crs": "EPSG:3857", "extent": [x0, y0, x1, y1],
            "size": list(size(extent, width_in)), "dpi": DPI, "land": LAND,
            "print_width_mm": width_in * 25.4, "layers": base + layers}
    with open(os.path.join(out, f"{name}.json"), "w") as f:
        json.dump(spec, f, indent=1)
    return spec
