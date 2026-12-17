package book.examples;

import java.util.ArrayList;
import java.util.List;

import book.examples.utils.BerlinmodTripRecord;
import book.examples.utils.CSVRecords;
import book.examples.utils.TripsInTile;
import types.Geo;
import types.Geometry;
import types.STBox;
import types.TGeomPoint;
import types.TPoint;
import types.Temporal;

// The spatial tiling of chapter 2 (Sect. Spatial tiles), with the listings in order
public class JMEOS09 {

	public static void main(String[] args) throws Exception {
		CSVRecords.setSkipHeaderLines(1);
		ArrayList<BerlinmodTripRecord> dataTrips =
				CSVRecords.readRecords(args.length > 0 ? args[0] : "/data/berlinmod_trips.csv",
						List.of(0,1,2,3,4), BerlinmodTripRecord::builder);

		// Calculate the spatial extent of the collection of trips
		List<TGeomPoint> trips = new ArrayList<>();
		for (BerlinmodTripRecord tripRec : dataTrips)
			trips.add(tripRec.getTrip());
		STBox tripSpatialExtent = TGeomPoint.extent(trips).getSpace();
		System.out.println(tripSpatialExtent.out(6));

		// bin sizes
		double xBinSize = 5000.0;
		double yBinSize = 5000.0;
		double zBinSize = 0.0; // We do not use the z coordinate
		Geo sOrigin = Geometry.in("SRID=3857;Point(0 0)", -1);
		List<STBox> spaceTiles = tripSpatialExtent.spaceTiles(xBinSize, yBinSize, zBinSize,
				sOrigin, true);

		ArrayList<TripsInTile> tiles = new ArrayList<>();
		for (int i = 0; i < spaceTiles.size(); i++)
			tiles.add(new TripsInTile(i, spaceTiles.get(i)));
		System.out.printf("Created %d spatial tiles.%n", tiles.size());
		for (TripsInTile tile : tiles)
			System.out.printf("Tile %2d: %s%n", tile.getId(), tile.getTile().out(0));

		for (TripsInTile tile : tiles) {
			System.out.printf("Tile %d <- Trips ", tile.getId());
			for (BerlinmodTripRecord tripRec : dataTrips) {
				TGeomPoint trip = tripRec.getTrip();
				Temporal split = trip.atStbox(tile.getTile(), false);
				if (split != null) {
					System.out.printf("%d ", tripRec.getId());
					tile.incrementCount();
					tile.addDistance(((TPoint) split).length(true));
					tile.addDuration(split.duration(false));
				}
			}
			System.out.println();
		}
		for (TripsInTile tile : tiles) {
			String boxStr = tile.getTile().out(0);
			if (tile.getCount() > 0)
				System.out.printf(
						"Tile: %d, Box: %s, Count: %d, Duration: %s, Distance (Km): %.3f%n",
						tile.getId(), boxStr, tile.getCount(), tile.getDurationAsString(),
						tile.getDistance() / 1000);
			else
				System.out.printf("Tile: %d, Box: %s, Count: %d%n",
						tile.getId(), boxStr, tile.getCount());
		}
	}
}
