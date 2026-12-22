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

-- Data of the maps of the BerlinMOD-Hanoi section of Chapter 7, in the Hanoi database of DuckDB
-- that load/hanoi_duckdb.sql builds, from the listings of the chapter, with their columns named
-- as the listings name them. The geometries are in longitude and latitude for Folium (the
-- clipped trajectories of tripdistricts stay in EPSG:3857). The trajectories drawn at city scale
-- are simplified with a tolerance of 1 m (ST_Simplify), far below a pixel of these maps; the
-- meeting stretches of closetraj are drawn as computed.
LOAD spatial;
LOAD '${MOBILITYDUCK_EXTENSION}';
SET TimeZone = 'UTC';
SET threads = 1;
SET memory_limit = '7000MB';
CREATE TEMP MACRO lonlat(g) AS ST_AsText(ST_Transform(g, 'EPSG:3857', 'EPSG:4326', true));
COPY (
SELECT TripId, VehicleId, lonlat(ST_Simplify(Trajectory, 1.0)) AS Traj
FROM Trips
ORDER BY TripId
) TO 'data/hanoi/trips.csv' (HEADER);
COPY (
SELECT MunicipalityId, MunicipalityName, lonlat(MunicipalityGeo) AS Geo,
  ST_AsText(MunicipalityGeo) AS Geo3857
FROM Municipalities
ORDER BY MunicipalityId
) TO 'data/hanoi/municipalities.csv' (HEADER);
COPY (
WITH TripInt AS (
  SELECT VehicleId, TripId,
    COUNT(DISTINCT m.MunicipalityId) AS IntersectCount
  FROM Trips t, Municipalities m
  WHERE eIntersects(Trip, MunicipalityGeo)
  GROUP BY VehicleId, TripId )
SELECT t1.*, lonlat(ST_Simplify(t.Trajectory, 1.0)) AS Trajectory
FROM Trips t JOIN TripInt t1 ON (t.TripId = t1.TripId AND t.VehicleId = t1.VehicleId)
ORDER BY IntersectCount DESC, t1.TripId
LIMIT 5
) TO 'data/hanoi/maxtripmuni.csv' (HEADER);
COPY (
SELECT MunicipalityId, MunicipalityName, COUNT(*) AS IntersectCount
FROM Trips t, Municipalities m
WHERE eIntersects(t.Trip, m.MunicipalityGeo)
GROUP BY MunicipalityId, MunicipalityName
ORDER BY 3 DESC, MunicipalityId
) TO 'data/hanoi/districtcount.csv' (HEADER);
COPY (
WITH Top6 AS (
  SELECT m.MunicipalityId, COUNT(*) AS C
  FROM Trips t, Municipalities m
  WHERE eIntersects(t.Trip, m.MunicipalityGeo)
  GROUP BY m.MunicipalityId
  ORDER BY C DESC, m.MunicipalityId
  LIMIT 6 )
SELECT m.MunicipalityName, t.TripId,
  ST_AsText(ST_Simplify(trajectory(atGeometry(t.Trip, m.MunicipalityGeo)), 1.0)) AS TrajClip
FROM Trips t, Municipalities m, Top6 x
WHERE m.MunicipalityId = x.MunicipalityId AND eIntersects(t.Trip, m.MunicipalityGeo)
ORDER BY m.MunicipalityName, t.TripId
) TO 'data/hanoi/districttrips.csv' (HEADER);
COPY (
SELECT m.MunicipalityName,
  round((SUM(length(atGeometry(t.Trip, m.MunicipalityGeo))) / 1000)::numeric, 3) AS TotalKm
FROM Trips t, Municipalities m
WHERE eIntersects(t.Trip, m.MunicipalityGeo)
GROUP BY m.MunicipalityName
ORDER BY 1
) TO 'data/hanoi/totaldist.csv' (HEADER);
COPY (
SELECT DISTINCT t1.VehicleId AS VehicleId1, t1.TripId AS TripId1,
  lonlat(ST_Simplify(t1.Trajectory, 1.0)) AS Traj1, t2.VehicleId AS VehicleId2,
  t2.TripId AS TripId2, lonlat(ST_Simplify(t2.Trajectory, 1.0)) AS Traj2
FROM (SELECT * FROM Trips ORDER BY TripId LIMIT 1000) t1,
  (SELECT * FROM Trips ORDER BY TripId LIMIT 1000) t2
WHERE t1.VehicleId < t2.VehicleId AND eDwithin(t1.Trip, t2.Trip, 10.0)
ORDER BY 1, 4, 2, 5
) TO 'data/hanoi/closepairs.csv' (HEADER);
COPY (
WITH Temp AS (
  SELECT l1.Licence AS Licence1,
    t2.VehicleId AS Car2Id, whenTrue(tDwithin(t1.Trip, t2.Trip, 3.0)) AS Periods,
    atTime(t1.Trip, whenTrue(tDwithin(t1.Trip, t2.Trip, 3.0))) AS TT1,
    atTime(t2.Trip, whenTrue(tDwithin(t1.Trip, t2.Trip, 3.0))) AS TT2
  FROM Trips t1, Licences1 l1, Trips t2, Vehicles v
  WHERE t1.VehicleId = l1.VehicleId AND
    t2.VehicleId = v.VehicleId AND
    t1.VehicleId <> t2.VehicleId AND
    t2.Trip && expandSpace(t1.Trip::STBOX, 3.0) )
SELECT Licence1, Car2Id, lonlat(trajectory(TT1)) AS Geom1,
  lonlat(trajectory(TT2)) AS Geom2, Periods::VARCHAR AS Periods
FROM Temp
WHERE Periods IS NOT NULL
ORDER BY 1, 2, 5
) TO 'data/hanoi/closetraj.csv' (HEADER);
COPY (
SELECT DISTINCT t.TripId, v.Licence, p.PointId, lonlat(p.Geom) AS Point,
  startTimestamp(atValue(t.Trip, p.Geom)) AS Instant,
  lonlat(ST_Simplify(t.Trajectory, 1.0)) AS Trajectory
FROM Trips t, Vehicles v, Points p
WHERE t.VehicleId = v.VehicleId AND v.VehicleType = 'passenger' AND
  eIntersects(t.Trip, ST_Buffer(p.Geom, 10))
) TO 'data/hanoi/tripsinstants.csv' (HEADER);
