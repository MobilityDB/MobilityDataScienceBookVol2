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

"""The vector basemap of the maps of the book that hybrid_pdf.py draws: the OpenStreetMap
Shortbread tiles of the extent of a map, merged into one GeoPackage by extract_base.py of the
figures of chapter 10, as its render_pdfs.sh draws the basemap of a map of a large extent, and the
job layers that draw it in the colors the caller gives: the ocean, the water polygons and the
rivers in the water color, the piers and dams in the land color, the buildings, the streets and
the national borders on land. The tiles are of the coarsest zoom whose pixel is no larger than a
pixel of the map as the book prints it at 300 dpi, between zoom 5, the first zoom of the water
polygons, and zoom 14, the last zoom of the tiles.
"""
import math
import os
import pathlib
import subprocess
import sys

from osgeo import ogr, osr

# The national borders on land: a boundary of admin level 2 that is not maritime
NATIONAL_ON_LAND = "admin_level = 2 AND (maritime IS NULL OR maritime = 0)"
CH10 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "chapter10", "figures")


def basemap(out, name, crs, extent, print_mm, water, land, water_min_area=None, rivers=False,
            buildings=None, streets=None, streets_width=0.12, streets_filter="*", border=None,
            border_width=0.2,
            border_style="solid", border_filter=NATIONAL_ON_LAND, zoom=None):
    """The job layers of the basemap of a map of the extent [xmin, xmax, ymin, ymax] in crs printed
    print_mm millimeters wide, merged into the GeoPackage <out>/<name>.gpkg: the ocean and the
    water polygons of more than water_min_area square meters (all of them when None) in the color
    water, the rivers in that color when rivers is true, the piers and dams in the color land, the
    buildings in the color buildings, the streets streets_filter admits (an OGR attribute filter,
    "*" for every street) in the color streets and the borders in the
    color border when given: those border_filter admits (an OGR attribute filter, or "*" for every
    boundary), by default the national borders on land. The tiles are of zoom when given (the
    zoom at which a dashboard's MapLibre canvas, which the map replaces, draws its tiles), else of
    the coarsest zoom whose pixel is no larger than a printed pixel. A GeoPackage of <out> merged from the same
    tiles with the same arguments, which <gpkg>.extract records, is drawn instead of a new one:
    the maps of one extent share their basemap."""
    src, dst = osr.SpatialReference(), osr.SpatialReference()
    src.SetFromUserInput(crs)
    dst.ImportFromEPSG(3857)
    for ref in (src, dst):
        ref.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
    x0, y0, x1, y1 = osr.CoordinateTransformation(src, dst).TransformBounds(
        extent[0], extent[2], extent[1], extent[3], 21)
    pixel = (x1 - x0) / (print_mm / 25.4 * 300)
    if zoom is None:
        zoom = min(14, max(5, math.ceil(math.log2(2 * 20037508.342789244 / 256 / pixel))))
    path = os.path.join(out, f"{name}.gpkg")
    args = [f"water_polygons={'*' if water_min_area is None else f'way_area > {water_min_area}'}",
            f"water_lines={'*' if rivers else ''}", "pier_polygons=*", "dam_polygons=*",
            "pier_lines=", f"buildings={'*' if buildings else ''}", f"streets={streets_filter if streets else ''}",
            f"boundaries={border_filter if border else ''}"]
    key = " ".join([str(zoom), str(x0), str(y0), str(x1), str(y1)] + args)
    same = [f[:-len(".extract")] for f in sorted(os.listdir(out)) if f.endswith(".gpkg.extract")
            and os.path.exists(os.path.join(out, f[:-len(".extract")]))
            and pathlib.Path(out, f).read_text() == key]
    if same:
        path = os.path.join(out, same[0])
    else:
        subprocess.run([sys.executable, os.path.join(CH10, "extract_base.py"), str(zoom), str(x0),
                        str(y0), str(x1), str(y1), path] + args, check=True,
                       stdout=subprocess.DEVNULL)
        with open(path + ".extract", "w") as f:
            f.write(key)
    fill = {"color": water, "outline_color": water, "outline_width": "0.1"}
    layers = [("ocean", "fill", fill), ("water_polygons", "fill", fill),
              ("water_lines", "line", {"line_color": water, "line_width": "0.2"}),
              ("pier_polygons", "fill", {"color": land, "outline_style": "no"}),
              ("dam_polygons", "fill", {"color": land, "outline_style": "no"}),
              ("buildings", "fill", {"color": buildings or land, "outline_style": "no"}),
              ("streets", "line", {"line_color": streets or land, "line_width": str(streets_width)}),
              ("boundaries", "line", {"line_color": border or land, "line_width": str(border_width),
                                      "line_style": border_style})]
    # extract_base.py writes no layer of which the extent holds no feature
    ds = ogr.Open(path)
    held = {ds.GetLayer(i).GetName() for i in range(ds.GetLayerCount())}
    return [{"type": "vector", "path": os.path.basename(path), "layer": layer, "kind": kind, "style": style}
            for layer, kind, style in layers if layer in held]
