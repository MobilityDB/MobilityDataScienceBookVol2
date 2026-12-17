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

# Writes a map figure as a vector PDF: the OSM Shortbread vector-tile basemap, the data layers, their
# labels, the colorbar and the legend are all vectors, so that the basemap, cells, tracks and outlines
# stay sharp at any zoom; only a raster data layer (a bathymetry, a slope) and a dense data layer
# marked "image" are embedded images.
# <python of QGIS> hybrid_pdf.py <job.json> <out.pdf>
# The job is a job of chapter5/figures/render_map.py (crs, extent, size, dpi, land, layers,
# optional colorbar, legend, fonts and print_width_mm, the width at which the book prints the figure,
# which makes each raster layer and each layer marked "image" an image of the printed pixels), its
# layers bottom to top. render_map.py is imported from the directory RENDER_MAP_DIR names, else
# from the directory of this script, where the scripts of the figures copy both.
import json, sys, os
sys.path.insert(0, os.environ.get('RENDER_MAP_DIR') or os.path.dirname(os.path.abspath(sys.argv[0])))
import render_map as rm
from qgis.core import (QgsApplication, QgsMapSettings, QgsMapRendererCustomPainterJob,
    QgsCoordinateReferenceSystem, QgsRectangle, QgsProject, QgsCoordinateTransform, QgsVectorTileLayer,
    QgsRasterLayer)
from qgis.PyQt.QtCore import Qt, QSize, QSizeF, QMarginsF, QRectF
from qgis.PyQt.QtGui import (QColor, QPainter, QPdfWriter, QPageSize, QFontDatabase, QImage, QFont,
                             QFontMetricsF, QPainterPath, QPen)

job = json.load(open(sys.argv[1], encoding='utf-8')); out = sys.argv[2]
app = QgsApplication([], False); app.initQgis()
for path in job.get('fonts', []):
    if QFontDatabase.addApplicationFont(path) < 0:
        raise RuntimeError('invalid font ' + path)
crs = QgsCoordinateReferenceSystem(job['crs'])
extent = QgsRectangle(*job['extent'])
if job.get('extent_crs') and job['extent_crs'] != job['crs']:
    extent = QgsCoordinateTransform(QgsCoordinateReferenceSystem(job['extent_crs']), crs,
                                    QgsProject.instance()).transformBoundingBox(extent)
w, h = job['size']; dpi = job.get('dpi', 300)
# The layers bottom to top, built as render_map.main builds them
layers = []
for spec in job['layers']:
    # A layer that states no type is a vector layer
    spec.setdefault('type', 'vector')
    if spec['type'] == 'shortbread':
        # The renderers of the book take two (water, border) or five arguments
        args = (spec.get('water', '#c6dcef'), spec.get('border'), job.get('land', '#f2efe9'),
                spec.get('streets'), spec.get('buildings'))
        n = rm.shortbread_layer.__code__.co_argcount
        layers.append(rm.shortbread_layer(*args[:n]))
    elif spec['type'] == 'raster' and 'ramp' not in spec:
        # A raster without a color ramp is an RGBA image (a PNG with its world file, such as a
        # density surface), drawn as it is in the CRS the layer states, EPSG:3857 by default
        layers.append(QgsRasterLayer(spec['path'], spec.get('name', 'image')))
        if not layers[-1].isValid():
            raise RuntimeError('invalid image ' + spec['path'])
        layers[-1].setCrs(QgsCoordinateReferenceSystem(spec.get('crs', 'EPSG:3857')))
    elif spec['type'] == 'raster':
        layers.append(rm.raster_layer(spec))
    else:
        layers.append(rm.vector_layer(spec))
        # "color_field": the color of each feature is read from that attribute ("r,g,b,a"): the
        # stroke of a line, the fill of a polygon or a marker
        if 'color_field' in spec:
            from qgis.core import QgsProperty, QgsSymbolLayer
            sl = layers[-1].renderer().symbol().symbolLayer(0)
            key = (QgsSymbolLayer.PropertyStrokeColor if spec.get('kind') == 'line'
                   else QgsSymbolLayer.PropertyFillColor)
            sl.setDataDefinedProperty(key, QgsProperty.fromField(spec['color_field']))
# The layers drawn as images of the printed pixels: the rasters, and the dense layers marked "image"
images = {id(l) for l, spec in zip(layers, job['layers'])
          if isinstance(l, QgsRasterLayer) or spec.get('image')}
for l in layers:
    QgsProject.instance().addMapLayer(l, False)
# Each tile of the basemap is clipped on its own, and a reprojected tile edge leaves a hairline of land
# between two water polygons that a vector page shows at any zoom; a water outline of at least 0.2 mm
# in the fill colour covers it. In Web Mercator, the tiles' own CRS, the edges meet exactly and the
# outline is left as the job draws it, which keeps small lakes their size
for l in layers:
    if isinstance(l, QgsVectorTileLayer) and crs.authid() != 'EPSG:3857':
        styles = l.renderer().styles()
        for st in styles:
            if st.layerName() in ('ocean', 'water_polygons'):
                sl = st.symbol().symbolLayer(0)
                sl.setStrokeWidth(max(sl.strokeWidth(), 0.2))
        l.renderer().setStyles(styles)



def draw_text(painter, t):
    """Draw the text t["text"] as vectors at the point (t["x"], t["y"]) of the map, in the CRS of the
    job, on the side t["anchor"] of the point ("above", "left" or "right") at t["gap"] points from
    it, in the font t["font"] of t["size"] points, black with a thin halo of the land color."""
    ex = ms.extent()
    px = (t["x"] - ex.xMinimum()) / ex.width() * w
    py = (ex.yMaximum() - t["y"]) / ex.height() * h
    font = QFont(t.get("font", "Arial"))
    # A path takes the font in device pixels, so the size in points is converted at the dpi
    font.setPixelSize(round(t.get("size", 10) / 72 * dpi))
    fm = QFontMetricsF(font, pdf)
    tw, asc, desc = fm.horizontalAdvance(t["text"]), fm.ascent(), fm.descent()
    gap = t.get("gap", 2) / 72 * dpi
    anchor = t.get("anchor", "above")
    if anchor == "above":
        bx, by = px - tw / 2, py - gap - desc
    elif anchor == "left":
        bx, by = px - gap - tw, py + (asc - desc) / 2
    else:
        bx, by = px + gap, py + (asc - desc) / 2
    path = QPainterPath()
    path.addText(bx, by, font, t["text"])
    painter.setRenderHint(QPainter.Antialiasing, True)
    painter.strokePath(path, QPen(QColor(job.get('land', '#f2efe9')), 0.8 / 72 * dpi, Qt.SolidLine,
                                  Qt.RoundCap, Qt.RoundJoin))
    painter.fillPath(path, QColor(t.get("color", "#000000")))


# The map: every layer in one job, the land as its background, at the figure's nominal dpi
ms = QgsMapSettings(); ms.setLayers(list(reversed(layers))); ms.setDestinationCrs(crs)
ms.setTransformContext(QgsProject.instance().transformContext())
ms.setExtent(extent); ms.setOutputSize(QSize(w, h)); ms.setOutputDpi(dpi)
ms.setBackgroundColor(QColor(job.get('land', '#f2efe9')))
# Markers and vector tiles are otherwise cached as images; this keeps every symbol a vector
ms.setFlag(QgsMapSettings.ForceVectorOutput, True)
# Qt's PDF engine writes a raster layer as JPEG unless the painter asks for lossless images; this flag
# has the map job ask for it, so the raster data are written Flate-compressed in full colour
ms.setFlag(QgsMapSettings.LosslessImageRendering, True)
# The frame of the page, from which the tile edges of the basemap are found
tiles = [l for l in layers if isinstance(l, QgsVectorTileLayer)]
print('frame', crs.authid(), ms.extent().xMinimum(), ms.extent().yMinimum(), ms.extent().xMaximum(),
      ms.extent().yMaximum(), w, h, 'scale', ms.scale(),
      'zoom', tiles[0].tileMatrixSet().scaleToZoomLevel(ms.scale()) if tiles else None)

# The page: the figure's physical size at its nominal dpi
pdf = QPdfWriter(out); pdf.setResolution(dpi)
pdf.setPageSize(QPageSize(QSizeF(w / dpi * 25.4, h / dpi * 25.4), QPageSize.Millimeter))
pdf.setPageMargins(QMarginsF(0, 0, 0, 0))
p = QPainter(pdf)
if 'print_width_mm' not in job:
    QgsMapRendererCustomPainterJob(ms, p).renderSynchronously()
else:
    # The job names the width at which the book prints the figure: each raster layer and each layer
    # marked "image" is then one image of the pixels of the printed figure at the job's dpi, so that
    # a viewer or a printer draws it without resampling, and the layers between them are drawn as
    # vectors above and below
    iw = round(job['print_width_mm'] / 25.4 * dpi); ih = round(iw * h / w)
    runs = []
    for l in layers:
        if runs and (id(l) in images) == (id(runs[-1][0]) in images):
            runs[-1].append(l)
        else:
            runs.append([l])
    for i, run in enumerate(runs):
        s = QgsMapSettings(ms); s.setLayers(list(reversed(run)))
        if i > 0:
            s.setBackgroundColor(QColor(0, 0, 0, 0))
        if id(run[0]) in images:
            s.setOutputSize(QSize(iw, ih)); s.setOutputDpi(dpi * iw / w)
            img = QImage(iw, ih, QImage.Format_ARGB32); img.fill(s.backgroundColor())
            ip = QPainter(img)
            QgsMapRendererCustomPainterJob(s, ip).renderSynchronously()
            ip.end()
            p.save(); p.setRenderHint(QPainter.LosslessImageRendering)
            p.drawImage(QRectF(0, 0, w, h), img)
            p.restore()
        else:
            QgsMapRendererCustomPainterJob(s, p).renderSynchronously()
p.setRenderHint(QPainter.Antialiasing)
for t in job.get('texts', []):
    draw_text(p, t)
if 'colorbar' in job:
    rm.draw_colorbar(p, job['colorbar'], w, h)
if 'legend' in job:
    rm.draw_legend(p, job['legend'], w, h)
p.end()
print('wrote', out, os.path.getsize(out))
app.exitQgis()
