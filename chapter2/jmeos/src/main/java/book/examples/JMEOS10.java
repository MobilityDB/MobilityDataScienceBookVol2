package book.examples;

import static functions.GeneratedFunctions.timestamptz_in;

import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.TreeMap;

import book.examples.utils.BerlinmodTripRecord;
import book.examples.utils.CSVRecords;
import types.Geo;
import types.Geometry;
import types.STBox;
import types.TGeomPoint;
import types.TPoint;
import types.Temporal;

// Exercise: spatiotemporal tiles of 5 km x 5 km x 1 day, and for each day
// the tile in which the trips traveled the longest distance
public class JMEOS10 {

	public static void main(String[] args) throws Exception {
		CSVRecords.setSkipHeaderLines(1);
		ArrayList<BerlinmodTripRecord> dataTrips =
				CSVRecords.readRecords(args.length > 0 ? args[0] : "/data/berlinmod_trips.csv",
				List.of(0,1,2,3,4),
				BerlinmodTripRecord::builder);

		// Spatiotemporal extent of the trips and the bounding box of each trip
		List<TGeomPoint> trips = new ArrayList<>();
		ArrayList<STBox> tripBoxes = new ArrayList<>();
		for (BerlinmodTripRecord tripRec : dataTrips) {
			trips.add(tripRec.getTrip());
			tripBoxes.add(tripRec.getTrip().toStbox());
		}
		STBox extent = TGeomPoint.extent(trips);
		Geo sOrigin = Geometry.in("SRID=3857;Point(0 0)", -1);
		List<STBox> tiles = extent.spaceTimeTiles(5000.0, 5000.0, 0.0, Duration.ofDays(1),
				sOrigin, timestamptz_in("2020-06-01", -1), true);
		System.out.printf("Created %d spatiotemporal tiles%n", tiles.size());

		// For each day, the tile with the longest distance and that distance
		TreeMap<String, String> bestTile = new TreeMap<>();
		TreeMap<String, Double> bestKm = new TreeMap<>();
		for (STBox tile : tiles) {
			double km = 0;
			for (int j = 0; j < dataTrips.size(); j++) {
				// Skip the trips whose bounding box does not overlap the tile
				if (! tile.overlaps(tripBoxes.get(j)))
					continue;
				Temporal split = dataTrips.get(j).getTrip().atStbox(tile, false);
				if (split != null)
					km += ((TPoint) split).length(true) / 1000.0;
			}
			String tileStr = tile.out(0);
			String day = tileStr.replaceAll(".*\\[(\\d{4}-\\d{2}-\\d{2}).*", "$1");
			if (km > bestKm.getOrDefault(day, 0.0)) {
				bestKm.put(day, km);
				bestTile.put(day, tileStr);
			}
		}
		for (String day : bestKm.keySet())
			System.out.printf("%s: %.1f km in %s%n", day, bestKm.get(day), bestTile.get(day));
	}
}
