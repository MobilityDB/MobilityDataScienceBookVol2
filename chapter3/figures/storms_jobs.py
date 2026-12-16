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

"""Write the layers and the QGIS jobs of the three maps of the Atlantic storms of 2024 of Fig.
storms of chapter 3, storms_tpoint (the tracks), storms_tgeo (the wind fields) and storms_tcbuffer
(the areas the temporal circular buffers traverse), and of the map of the wind fields of Milton
over Tampa, storms_tampa, which hybrid_pdf.py draws as vector PDFs. The basemap of each map is the
ocean, the large lakes and the national borders on land of the OpenStreetMap vector tiles, merged
into one GeoPackage by extract_base.py of chapter10/figures.

The layers are read from the tables that storms/storms.sql builds with year=2024. The three maps
share one extent in longitude and latitude (EPSG:4326), which takes in every track, wind field and
traversed area with a margin of about 2 degrees. Each map draws the tracks of the storms and their
observations; the map of the wind fields draws over them the wind radii polygons of 34, 50 and 64
knots, and the map of the temporal circular buffers the area that each one traverses, filled with
a transparent color so that each one shows through the others.
Usage: python3 storms_jobs.py <database> <out>
  The connection parameters other than the database are read from the environment variables of
  psql (PGHOST, PGPORT, PGUSER).
"""
import json
import math
import os
import subprocess
import sys

from osgeo import ogr, osr

DB, OUT = sys.argv[1], sys.argv[2]
PSQL = ["psql", "-X", "-At", "-v", "ON_ERROR_STOP=1", "-d", DB]
DPI = 300
LAND, WATER, BORDER = "#f2efe9", "#aad3df", "#a29cb4"
WIDTH = round(332.89723 / 72.27 * DPI)  # 300 dpi pixels of \textwidth, the printed width of the maps
PRINT_MM = 332.89723 / 72.27 * 25.4     # \textwidth in millimeters
EXTENT = [-105.0, 11.1186, 6.5, 60.5]
SIZE = [WIDTH, round(WIDTH * (EXTENT[3] - EXTENT[2]) / (EXTENT[1] - EXTENT[0]))]


def collection(path, query):
    """Write a GeoJSON file of the geometries of query (geometry, order), in that order."""
    sql = ("SELECT json_build_object('type', 'FeatureCollection', 'features', "
           "json_agg(json_build_object('type', 'Feature', 'properties', '{}'::json, "
           f"'geometry', ST_AsGeoJSON(g, 6)::json) ORDER BY o)) FROM ({query}) AS q(g, o)")
    with open(path, "w") as f:
        f.write(subprocess.run(PSQL + ["-c", sql], check=True, capture_output=True,
                               text=True).stdout)


collection(os.path.join(OUT, "tracks.geojson"),
           "SELECT Traj, substr(StormId, 3, 2)::integer FROM Storms2024_tpoint")
collection(os.path.join(OUT, "points.geojson"),
           "SELECT Geom, row_number() OVER (ORDER BY StormId, T) FROM StormPoints")
# The polygons and the traversed areas from the 34-knot threshold to the 64-knot one, so that the
# stronger winds are drawn over the weaker ones
collection(os.path.join(OUT, "radii.geojson"),
           "SELECT Geom, row_number() OVER (ORDER BY Radii, T, StormId) FROM StormRadii")
collection(os.path.join(OUT, "tcbuffers.geojson"),
           "SELECT ST_CollectionExtract(ST_CurveToLine(Trav, 64), 3), "
           "row_number() OVER (ORDER BY Radii, substr(StormId, 3, 2)::integer) "
           "FROM Storms2024_tcbuffer")



def basemap(name, crs, extent, width, water_min_area):
    """The layers of the basemap of a map of the extent in crs printed width pixels wide: the ocean,
    the water polygons of more than water_min_area square meters and the national borders on land
    of the OSM Shortbread tiles, merged into the GeoPackage <name>.gpkg by extract_base.py of the
    figures of chapter 10, as its render_pdfs.sh draws the basemap of a map of a large extent. The
    tiles are of the coarsest zoom whose pixel is no larger than a printed pixel, and of zoom 5 at
    least, the first zoom of the water polygons."""
    src, dst = osr.SpatialReference(), osr.SpatialReference()
    src.SetFromUserInput(crs)
    dst.ImportFromEPSG(3857)
    for ref in (src, dst):
        ref.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
    x0, y0, x1, y1 = osr.CoordinateTransformation(src, dst).TransformBounds(
        extent[0], extent[2], extent[1], extent[3], 21)
    zoom = max(5, math.ceil(math.log2(2 * 20037508.342789244 / 256 / ((x1 - x0) / width))))
    path = os.path.join(OUT, f"{name}.gpkg")
    subprocess.run([sys.executable, os.path.join(CH10, "extract_base.py"), str(zoom), str(x0),
                    str(y0), str(x1), str(y1), path, f"water_polygons=way_area > {water_min_area}",
                    "boundaries=admin_level = 2 AND (maritime IS NULL OR maritime = 0)",
                    "buildings=", "pier_polygons=", "pier_lines=", "streets="],
                   check=True, stdout=subprocess.DEVNULL)
    water = {"color": WATER, "outline_color": WATER, "outline_width": "0.1"}
    layers = [("ocean", "fill", water), ("water_polygons", "fill", water),
              ("boundaries", "line", {"line_color": BORDER, "line_width": "0.2"})]
    # extract_base.py writes no layer of which the extent holds no feature
    held = {ds.GetLayer(i).GetName() for ds in [ogr.Open(path)] for i in range(ds.GetLayerCount())}
    return [{"type": "vector", "path": f"{name}.gpkg", "layer": layer, "kind": kind, "style": style}
            for layer, kind, style in layers if layer in held]


CH10 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "chapter10", "figures")
base = basemap("storms_base", "EPSG:4326", EXTENT, WIDTH, 1e9)
tracks = [
    {"type": "vector", "path": "tracks.geojson", "kind": "line",
     "style": {"line_color": "#ff0000", "line_width": "0.5", "capstyle": "round",
               "joinstyle": "round"}},
    {"type": "vector", "path": "points.geojson", "kind": "marker",
     "style": {"name": "circle", "color": "#ff0000", "outline_color": "#ff0000",
               "outline_width": "0.11", "size": "0.89"}},
]
radii = {"type": "vector", "path": "radii.geojson", "kind": "fill",
         "style": {"color": "#ffa0a0", "outline_color": "#ff0000", "outline_width": "0.12"}}
tcbuffers = {"type": "vector", "path": "tcbuffers.geojson", "kind": "fill",
             "style": {"color": "255,60,60,60", "outline_color": "255,0,0,255",
                       "outline_width": "0.15"}}
for name, layers in (("storms_tpoint", tracks), ("storms_tgeo", tracks + [radii]),
                     ("storms_tcbuffer", tracks + [tcbuffers])):
    spec = {"output": f"{name}.pdf", "crs": "EPSG:4326",
            "extent": [EXTENT[0], EXTENT[2], EXTENT[1], EXTENT[3]], "size": SIZE,
            "dpi": DPI, "land": LAND, "print_width_mm": PRINT_MM, "layers": base + layers}
    json.dump(spec, open(os.path.join(OUT, f"{name}.json"), "w"), indent=1)

# The map of Query 3.1, around Tampa in the UTM zone 17N (EPSG:32617), its layers in longitude
# and latitude as GeoJSON requires and its texts in the coordinates of the map: the wind fields of 50 and
# 64 knots of Milton at 2:30 on October 10, the values observed at 0:00, dotted the field of 64
# knots observed next, at 6:00, the track of Milton from 6:00 on October 9 to 18:00 on October 10
# with its observations, and Tampa
UTM = 32617
T = "'2024-10-10 02:30+00'"
SPAN = "tstzspan '[2024-10-09 06:00+00, 2024-10-10 18:00+00]'"
collection(os.path.join(OUT, "tampa_fields.geojson"),
           f"SELECT valueAtTimestamp(Storm, {T})::geometry, Radii "
           "FROM Storms2024_tgeo WHERE Name = 'Milton' AND Radii >= 50")
collection(os.path.join(OUT, "tampa_next.geojson"),
           "SELECT valueAtTimestamp(Storm, '2024-10-10 06:00+00')::geometry, 1 "
           "FROM Storms2024_tgeo WHERE Name = 'Milton' AND Radii = 64")
collection(os.path.join(OUT, "tampa_track.geojson"),
           f"SELECT trajectory(atTime(Storm, {SPAN})), 1 "
           "FROM Storms2024_tpoint WHERE Name = 'Milton'")
collection(os.path.join(OUT, "tampa_points.geojson"),
           "SELECT getValue(i), getTimestamp(i) "
           f"FROM Storms2024_tpoint, unnest(instants(atTime(Storm, {SPAN}))) i "
           "WHERE Name = 'Milton'")
collection(os.path.join(OUT, "tampa_city.geojson"),
           "SELECT ST_Point(-82.46, 27.95, 4326), 1")


def utm(lon, lat):
    """The coordinates in the UTM zone 17N of a point given in longitude and latitude."""
    out = subprocess.run(PSQL + ["-F", " ", "-c",
                         f"SELECT ST_X(g), ST_Y(g) FROM ST_Transform(ST_Point({lon}, {lat}, 4326), "
                         f"{UTM}) g"], check=True, capture_output=True, text=True).stdout
    return [float(v) for v in out.split()]


def observation(t):
    """The position of Milton at the observation t, in longitude and latitude."""
    out = subprocess.run(PSQL + ["-F", " ", "-c",
                         f"SELECT ST_X(g), ST_Y(g) FROM (SELECT valueAtTimestamp(Storm, '{t}') g "
                         "FROM Storms2024_tpoint WHERE Name = 'Milton') q"],
                         check=True, capture_output=True, text=True).stdout
    return [float(v) for v in out.split()]


# The texts are of 9.5 points on the map of 1243 pixels, which the book prints at 0.8\textwidth, so
# that they are of the size of the caption
TEXT = 9.5
texts = []
for label, where, anchor in (("Tampa", (-82.46, 27.95), "right"),
                             ("Oct 9, 18:00", observation("2024-10-09 18:00+00"), "right"),
                             ("Oct 10, 0:00", observation("2024-10-10 00:00+00"), "left"),
                             ("6:00", observation("2024-10-10 06:00+00"), "right"),
                             ("64 kt", (-82.45, 26.98), "above"),
                             ("50 kt", (-83.95, 27.55), "above")):
    x, y = utm(*where)
    texts.append({"text": label, "x": x, "y": y, "anchor": anchor, "gap": 3, "size": TEXT})
tampa = [
    {"type": "vector", "path": "tampa_fields.geojson", "kind": "fill",
     "style": {"color": "255,60,60,60", "outline_color": "255,0,0,255", "outline_width": "0.15"}},
    {"type": "vector", "path": "tampa_next.geojson", "kind": "fill",
     "style": {"color": "0,0,0,0", "outline_color": "255,0,0,255", "outline_width": "0.3",
               "outline_style": "dot"}},
    {"type": "vector", "path": "tampa_track.geojson", "kind": "line",
     "style": {"line_color": "#ff0000", "line_width": "0.5", "capstyle": "round",
               "joinstyle": "round"}},
    {"type": "vector", "path": "tampa_points.geojson", "kind": "marker",
     "style": {"name": "circle", "color": "#ff0000", "outline_color": "#ff0000",
               "outline_width": "0.11", "size": "1.3"}},
    {"type": "vector", "path": "tampa_city.geojson", "kind": "marker",
     "style": {"name": "circle", "color": "#000000", "outline_color": "#000000",
               "outline_width": "0.05", "size": "1.0"}},
]
# The extent holds the wind fields of the map with a margin of 15 km, and the height of the map
# follows from its width and the extent, so that the map is not distorted
MARGIN = 15000
out = subprocess.run(PSQL + ["-F", " ", "-c",
                     f"SELECT ST_XMin(e), ST_XMax(e), ST_YMin(e), ST_YMax(e) FROM ("
                     f"SELECT ST_Extent(ST_Transform(g, {UTM})) e FROM ("
                     f"SELECT valueAtTimestamp(Storm, {T})::geometry g FROM Storms2024_tgeo "
                     "WHERE Name = 'Milton' AND Radii >= 50 UNION ALL "
                     "SELECT valueAtTimestamp(Storm, '2024-10-10 06:00+00')::geometry "
                     "FROM Storms2024_tgeo WHERE Name = 'Milton' AND Radii = 64) q) x"],
                     check=True, capture_output=True, text=True).stdout
xmin, xmax, ymin, ymax = [float(v) for v in out.split()]
extent = [xmin - MARGIN, xmax + MARGIN, ymin - MARGIN, ymax + MARGIN]
tampa_size = [1243, round(1243 * (extent[3] - extent[2]) / (extent[1] - extent[0]))]
tampa_base = basemap("storms_tampa_base", f"EPSG:{UTM}", extent,
                     tampa_size[0], 2e7)
spec = {"output": "storms_tampa.pdf", "crs": f"EPSG:{UTM}",
        "extent": [extent[0], extent[2], extent[1], extent[3]], "size": tampa_size, "dpi": DPI, "land": LAND,
        "print_width_mm": 0.8 * PRINT_MM, "layers": tampa_base + tampa, "texts": texts}
json.dump(spec, open(os.path.join(OUT, "storms_tampa.json"), "w"), indent=1)
print("wrote", OUT, SIZE)
