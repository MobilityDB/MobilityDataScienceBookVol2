/*****************************************************************************
 *
 * This MobilityDB code is provided under The PostgreSQL License.
 * Copyright (c) 2025-2026, Université libre de Bruxelles and MobilityDB
 * contributors
 *
 * Permission to use, copy, modify, and distribute this software and its
 * documentation for any purpose, without fee, and without a written
 * agreement is hereby granted, provided that the above copyright notice and
 * this paragraph and the following two paragraphs appear in all copies.
 *
 * IN NO EVENT SHALL UNIVERSITE LIBRE DE BRUXELLES BE LIABLE TO ANY PARTY FOR
 * DIRECT, INDIRECT, SPECIAL, INCIDENTAL, OR CONSEQUENTIAL DAMAGES, INCLUDING
 * LOST PROFITS, ARISING OUT OF THE USE OF THIS SOFTWARE AND ITS DOCUMENTATION,
 * EVEN IF UNIVERSITE LIBRE DE BRUXELLES HAS BEEN ADVISED OF THE POSSIBILITY
 * OF SUCH DAMAGE.
 *
 * UNIVERSITE LIBRE DE BRUXELLES SPECIFICALLY DISCLAIMS ANY WARRANTIES,
 * INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY
 * AND FITNESS FOR A PARTICULAR PURPOSE. THE SOFTWARE PROVIDED HEREUNDER IS ON
 * AN "AS IS" BASIS, AND UNIVERSITE LIBRE DE BRUXELLES HAS NO OBLIGATIONS TO
 * PROVIDE MAINTENANCE, SUPPORT, UPDATES, ENHANCEMENTS, OR MODIFICATIONS.
 *
 *****************************************************************************/

-- SPDX-License-Identifier: PostgreSQL
-------------------------------------------------------------------------------
-- Mobility Data Science: From Edge to Cloud Processing
-- Chapter 4: Temporal Poses and Temporal Rigid Geometries
--
-- The worked examples of the type sections, in the order of the chapter
--
-- Needs no dataset. The comment under each statement is the answer it
-- produced, which is the result the book prints under it.
--
-- Last run against PostgreSQL 18.6, PostGIS 3.6.4, MobilityDB 1.4.
-------------------------------------------------------------------------------

SET TimeZone = 'UTC';
-- the example of Comparisons and Spatial Functions creates the table Ship
DROP TABLE IF EXISTS Ship;


-------------------------------------------------------------------------------
-- Rigid Moving Objects
-------------------------------------------------------------------------------

SELECT asText(pose 'Pose(Point(10 20),0)');
-- Pose(POINT(10 20),0)

SELECT asText(pose(ST_Point(10,20), pi() / 2), 6);
-- Pose(POINT(10 20),1.570796)

SELECT asText(pose 'Pose(Point(10 20 5),1,0,0,0)');
-- Pose(POINT Z (10 20 5),1,0,0,0)

SELECT asText(pose 'Pose(Point(10 20 5),0.7071,0,0,0.7071)');
-- Pose(POINT Z (10 20 5),0.707106781186548,0,0,0.707106781186548)


-------------------------------------------------------------------------------
-- Reference Frames
-------------------------------------------------------------------------------

SELECT ST_AsText(applyPose(ST_Point(1,0), pose(ST_Point(10,20), pi() / 2)));
-- POINT(10 21)

SELECT ST_AsText(applyPose(ST_MakePoint(1,0,0),
  pose(ST_MakePoint(10,20,30), sqrt(0.5), 0, 0, sqrt(0.5))));
-- POINT Z (10 21 30)


-------------------------------------------------------------------------------
-- Composition and Inversion of Poses
-------------------------------------------------------------------------------

SELECT asText(applyPose(pose(ST_Point(2,0), pi() / 2),
  pose(ST_Point(100,50), 0)), 6);
-- Pose(POINT(102 50),1.570796)

SELECT asText(applyPose(pose(ST_Point(2,0), pi() / 2),
  pose(ST_Point(100,50), pi() / 2)), 6);
-- Pose(POINT(100 52),3.141593)

SELECT asText(poseInverse(pose(ST_Point(100,50), pi() / 2)), 6);
-- Pose(POINT(-50 100),-1.570796)

SELECT ST_AsText(applyPose(geometry 'Point(100 60)',
  poseInverse(pose(ST_Point(100,50), pi() / 2))), 6);
-- POINT(10 0)


-------------------------------------------------------------------------------
-- Frame Graphs
-------------------------------------------------------------------------------

SELECT asText(pose(posechain(ARRAY[pose(ST_Point(100,50), 0),
  pose(ST_Point(2,0), pi() / 2)])), 6);
-- Pose(POINT(102 50),1.570796)

SELECT round(degrees(yaw(transform(
  pose 'SRID=4326;Pose(Point(12 45),0)', 32632))), 4);
-- 2.1223


-------------------------------------------------------------------------------
-- Yaw, Pitch, and Roll
-------------------------------------------------------------------------------

SELECT asText(pose(ST_MakePoint(0,0,0), pi() / 2, 0, 0), 4);
-- Pose(POINT Z (0 0 0),0.7071,0,0,0.7071)

SELECT yaw(pose 'Pose(Point(1 1),0.5)');
-- 0.5


-------------------------------------------------------------------------------
-- Unit Quaternions
-------------------------------------------------------------------------------

SELECT quaternion(pose(ST_MakePoint(0,0,0), sqrt(0.5), 0, 0, sqrt(0.5)));
-- (0.7071067811865476,0,0,0.7071067811865476)

SELECT asText(pose(ST_MakePoint(0,0,0), -sqrt(0.5), 0, 0, -sqrt(0.5)), 4);
-- Pose(POINT Z (0 0 0),0.7071,0,0,0.7071)

SELECT pose(ST_MakePoint(0,0,0), -sqrt(0.5), 0, 0, -sqrt(0.5)) =
  pose(ST_MakePoint(0,0,0), sqrt(0.5), 0, 0, sqrt(0.5));
-- t


-------------------------------------------------------------------------------
-- Interpolating Orientations
-------------------------------------------------------------------------------

SELECT asText(valueAtTimestamp(tpose '[Pose(Point(0 0),3.0)@2001-01-01,
  Pose(Point(0 0),-3.0)@2001-01-03]', '2001-01-02'), 6);
-- Pose(POINT(0 0),3.141593)

SELECT asText(valueAtTimestamp(tposeSeq(ARRAY[
  tpose(pose(ST_MakePoint(0,0,0), 1, 0, 0, 0), timestamptz '2001-01-01'),
  tpose(pose(ST_MakePoint(0,0,0), sqrt(0.5), 0, 0, sqrt(0.5)),
    timestamptz '2001-01-03')]), '2001-01-02'), 4);
-- Pose(POINT Z (0 0 0),0.9239,0,0,0.3827)


-------------------------------------------------------------------------------
-- Choosing a Representation
-------------------------------------------------------------------------------

SELECT asGeoPose(poseFromGeoPose('{"position":{"lat":47,"lon":8,"h":1500},
  "quaternion":{"x":0,"y":0,"z":0.7071067811865476,
  "w":0.7071067811865476}}'), 1, 6);
-- {"position":{"lat":47,"lon":8,"h":1500},"angles":{"yaw":90,"pitch":0,"roll":0}}


-------------------------------------------------------------------------------
-- Temporal Poses
-------------------------------------------------------------------------------

SELECT asText(tpose 'Pose(Point(1 1),0.5)@2001-01-01');
-- Pose(POINT(1 1),0.5)@2001-01-01 00:00:00+00

SELECT asText(tposeSeq(ARRAY[tpose 'Pose(Point(1 1),0)@2001-01-01',
  'Pose(Point(1 1),1)@2001-01-02'], 'linear', TRUE, FALSE));
-- [Pose(POINT(1 1),0)@2001-01-01 00:00:00+00, Pose(POINT(1 1),1)@2001-01-02 00:00:00+00)


-------------------------------------------------------------------------------
-- Trajectory and Temporal Pose
-------------------------------------------------------------------------------

SELECT asText(tgeompoint(tpose '[Pose(Point(1 1),0.2)@2001-01-01,
  Pose(Point(2 2),0.4)@2001-01-02]'));
-- [POINT(1 1)@2001-01-01 00:00:00+00, POINT(2 2)@2001-01-02 00:00:00+00]

SELECT asText(yaw(tpose '[Pose(Point(1 1),0.2)@2001-01-01,
  Pose(Point(2 2),0.4)@2001-01-02]'));
-- [0.2@2001-01-01 00:00:00+00, 0.4@2001-01-02 00:00:00+00]


-------------------------------------------------------------------------------
-- Exchanging Temporal Poses
-------------------------------------------------------------------------------

SELECT asGeoPose(tpose 'GeodPose(Point(8 47),0)@2026-01-01 00:00:00+00', 0, 6);
-- {"position":{"lat":47,"lon":8,"h":0},"quaternion":{"x":0,"y":0,"z":0,"w":1},"validTime":1767225600000}

SELECT asGeoPose(tpose '[GeodPose(Point(8 47),0)@2026-01-01 00:00:00+00,
  GeodPose(Point(8.1 47.1),0.5)@2026-01-01 01:00:00+00]', 0, 6);
-- {"header":{"poseCount":2,"startInstant":1767225600000,"stopInstant":1767229200000,"transitionModel":{"authority":"/geopose/1.0","id":"interpolate","parameters":"interpolation=Linear"}},"interPoseDuration":3600000,"outerFrame":{"authority":"/geopose/1.0","id":"LTP-ENU","parameters":"longitude=8&latitude=47&height=0&crs=EPSG:4979"},"innerFrameSeries":[{"authority":"/geopose/1.0","id":"RotateTranslate","parameters":"translation=[0, 0, 0]&rotation=[1, 0, 0, 0]"},{"authority":"/geopose/1.0","id":"RotateTranslate","parameters":"translation=[7591.39, 11122, -14.2197]&rotation=[0.968754, -0.000698429, 0.000792015, 0.248023]"}],"trailer":{"poseCount":2}}


-------------------------------------------------------------------------------
-- Temporal Rigid Geometries
-------------------------------------------------------------------------------

SELECT asText(trgeometry 'Polygon((0 0,1 0,1 1,0 1,0 0));
  [Pose(Point(0 0),0)@2001-01-01, Pose(Point(2 0),0)@2001-01-02]');
-- POLYGON((0 0,1 0,1 1,0 1,0 0));[Pose(POINT(0 0),0)@2001-01-01 00:00:00+00, Pose(POINT(2 0),0)@2001-01-02 00:00:00+00]


-------------------------------------------------------------------------------
-- Constructors and Accessors
-------------------------------------------------------------------------------

SELECT asText(trgeometry(geometry 'Polygon((1 1,2 2,3 1,1 1))',
  pose 'Pose(Point(1 1),0)', timestamptz '2001-01-01'));
-- POLYGON((1 1,2 2,3 1,1 1));Pose(POINT(1 1),0)@2001-01-01 00:00:00+00

SELECT asText(trgeometry(geometry 'Polygon((1 1,2 2,3 1,1 1))',
  tpose '[Pose(Point(1 1),1)@2001-01-01, Pose(Point(1 1),2)@2001-01-02)'));
-- POLYGON((1 1,2 2,3 1,1 1));[Pose(POINT(1 1),1)@2001-01-01 00:00:00+00, Pose(POINT(1 1),2)@2001-01-02 00:00:00+00)

SELECT ST_AsText(trgeometry 'Polygon((1 1,2 2,3 1,1 1));
  Pose(Point(1 1),0.5)@2001-01-01'::geometry);
-- POLYGON((1 1,2 2,3 1,1 1))

SELECT asText(tpose(trgeometry 'Polygon((1 1,2 2,3 1,1 1));
  Pose(Point(1 1),0.5)@2001-01-01'));
-- Pose(POINT(1 1),0.5)@2001-01-01 00:00:00+00

SELECT ST_AsText(valueAtTimestamp(trgeometry 'Polygon((1 1,2 2,3 1,1 1));
  Pose(Point(1 1),0.5)@2001-01-01', '2001-01-01'));
-- POLYGON((1.39815702328617 2.357008100494576,1.79631404657234 3.714016200989152,3.153322147066915 3.315859177702982,1.39815702328617 2.357008100494576))


-------------------------------------------------------------------------------
-- Bounding Box
-------------------------------------------------------------------------------

SELECT round(stbox(trgeometry(
  geometry 'Polygon((-1 -0.5,-1 0.5,1 0.5,1 -0.5,-1 -0.5))',
  tposeSeq(ARRAY[tpose(pose(ST_Point(0,0), 0), timestamptz '2001-01-01'),
    tpose(pose(ST_Point(0,0), pi()), timestamptz '2001-01-03')],
    'linear', TRUE, FALSE))), 3);
-- STBOX XT(((-1.118,-1.118),(1.118,1.118)),[2001-01-01 00:00:00+00, 2001-01-03 00:00:00+00))

SELECT round(stbox(trgeometry(
  geometry 'Polygon((-1 -0.5,-1 0.5,1 0.5,1 -0.5,-1 -0.5))',
  tposeSeq(ARRAY[tpose(pose(ST_Point(0,0), 0), timestamptz '2001-01-01'),
    tpose(pose(ST_Point(8,0), pi()), timestamptz '2001-01-03')],
    'linear', TRUE, FALSE))), 3);
-- STBOX XT(((-1.118,-1.118),(9.118,1.118)),[2001-01-01 00:00:00+00, 2001-01-03 00:00:00+00))


-------------------------------------------------------------------------------
-- Traversed Area
-------------------------------------------------------------------------------

SELECT ST_NumGeometries(traversedArea(trgeometry
    'Polygon((0 0,3 0,3 1,1 1,1 3,0 3,0 0));
     [Pose(Point(0 0),0)@2001-01-01, Pose(Point(0 0),1.5708)@2001-01-02]'))
  AS QuarterTurn,
  ST_NumGeometries(traversedArea(trgeometry
    'Polygon((0 0,3 0,3 1,1 1,1 3,0 3,0 0));
     [Pose(Point(0 0),0)@2001-01-01, Pose(Point(1.5 -0.5),0)@2001-01-02]'))
  AS Translation;
-- 33|2

WITH Body(Trip) AS (
  SELECT trgeometry 'Polygon((0 0,3 0,3 1,1 1,1 3,0 3,0 0));
    [Pose(Point(0 0),0)@2001-01-01, Pose(Point(1.5 -0.5),0)@2001-01-02]' ),
Placements(A, B) AS (
  SELECT valueAtTimestamp(Trip, '2001-01-01'), valueAtTimestamp(Trip, '2001-01-02')
  FROM Body ),
Segments(Seg) AS (
  SELECT ST_Boundary(A) FROM Placements UNION ALL
  SELECT ST_Boundary(B) FROM Placements UNION ALL
  SELECT ST_MakeLine(p.geom, q.geom)
  FROM Placements, ST_DumpPoints(ST_ExteriorRing(A)) p
    JOIN ST_DumpPoints(ST_ExteriorRing(B)) q USING (path)
  WHERE p.path[1] > 1 ),
Graph(G) AS ( SELECT ST_Node(ST_Collect(Seg)) FROM Segments ),
Faces(F) AS ( SELECT ST_Polygonize(G) FROM Graph )
SELECT ST_NumGeometries(G) AS Edges,
  (SELECT COUNT(DISTINCT d.geom) FROM ST_DumpPoints(G) d) AS Nodes,
  ST_NumGeometries(F) AS Faces,
  ST_Area(ST_MakePolygon(ST_ExteriorRing(ST_UnaryUnion(F)))) AS Area
FROM Graph, Faces;
-- 30|18|13|10.625

SELECT ST_Area(traversedArea(trgeometry 'Polygon((0 0,1 0,1 1,0 1,0 0));
  [Pose(Point(0 0),0)@2001-01-01, Pose(Point(2 0),0)@2001-01-02]', TRUE));
-- 3


-------------------------------------------------------------------------------
-- Restriction Functions
-------------------------------------------------------------------------------

SELECT getTime(atGeometry(trgeometry 'Polygon((0 0,1 0,1 1,0 1,0 0));
  [Pose(Point(0 0),0)@2001-01-01, Pose(Point(10 0),0)@2001-01-11]',
  geometry 'Polygon((5 -1,6 -1,6 2,5 2,5 -1))'));
-- {[2001-01-05 00:00:00+00, 2001-01-07 00:00:00+00]}


-------------------------------------------------------------------------------
-- Comparisons and Spatial Functions
-------------------------------------------------------------------------------

CREATE TABLE Ship(Body) AS SELECT trgeometry(
  geometry 'Polygon((-10 -3,10 -3,10 3,-10 3,-10 -3))',
  tposeSeq(ARRAY[
    tpose(pose(ST_Point(0,0), 0), timestamptz '2001-01-01 08:00'),
    tpose(pose(ST_Point(60,0), 0), timestamptz '2001-01-01 08:01'),
    tpose(pose(ST_Point(60,0), pi() / 2), timestamptz '2001-01-01 08:02')]));
-- SELECT 1

SELECT length(Body) AS Length, maxValue(speed(Body)) AS MaxSpeed,
  round(maxValue(angularSpeed(Body)), 4) AS MaxAngularSpeed
FROM Ship;
-- 60|1|0.0262

SELECT ST_AsText(valueAtTimestamp(centroid(Body), '2001-01-01 08:01:30'))
    AS Centroid,
  degrees(valueAtTimestamp(yaw(Body), '2001-01-01 08:01:30')) AS Yaw,
  ST_AsText(twCentroid(Body)) AS TWCentroid
FROM Ship;
-- POINT(60 0)|45|POINT(45 0)

SELECT ST_AsText(valueAtTimestamp(bodyPointTrajectory(Body,
    geometry 'Point(10 0)'), '2001-01-01 08:01:30'), 3) AS Bow,
  ST_AsText(valueAtTimestamp(bodyPointTrajectory(atTime(Body,
    timestamptz '2001-01-01 08:01:30'), geometry 'Point(10 0)'),
    '2001-01-01 08:01:30'), 3) AS ExactBow
FROM Ship;
-- POINT(65 5)|POINT(67.071 7.071)

SELECT round(nearestApproachDistance(Body, Buoy), 2) AS Dist,
  getTimestamp(nearestApproachInstant(Body, Buoy)) AS Time,
  ST_AsText(shortestLine(Body, Buoy), 2) AS Line,
  round(nearestApproachDistance(Body::tgeompoint, Buoy), 2)  AS CenterDist
FROM Ship, (SELECT geometry 'Point(80 30)' AS Buoy) AS B;
-- 25.62|2001-01-01 08:01:26.407125+00|LINESTRING(65.79 8.69,80 30)|36.06


-------------------------------------------------------------------------------
-- Distance
-------------------------------------------------------------------------------

SELECT trgeometry 'Polygon((0 0,2 0,2 1,0 1,0 0));
  [Pose(Point(0 0),0)@2001-01-01, Pose(Point(10 0),0)@2001-01-02]' |=|
  geometry 'Point(5 4)';
-- 3

SELECT eDwithin(trgeometry 'Polygon((0 0,2 0,2 1,0 1,0 0));
  [Pose(Point(0 0),0)@2001-01-01, Pose(Point(10 0),0)@2001-01-02]',
  geometry 'Point(5 4)', 3.5);
-- t
