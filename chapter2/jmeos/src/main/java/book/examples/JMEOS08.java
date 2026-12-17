package book.examples;

import static functions.GeneratedFunctions.date_to_timestamptz;
import static functions.GeneratedFunctions.timestamptz_to_date;

import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;

import book.examples.utils.BerlinmodTripRecord;
import book.examples.utils.CSVRecords;
import book.examples.utils.TripsInSpeedTimeTile;
import types.FloatSpan;
import types.STBox;
import types.TBox;
import types.TFloat;
import types.TGeomPoint;
import types.TNumber;
import types.TsTzSpan;
import types.Temporal;

// The speed-time tiling of chapter 2 (Sect. Speed-time tiles), with the listings in order
public class JMEOS08 {

	public static void main(String[] args) throws Exception {
		CSVRecords.setSkipHeaderLines(1);
		ArrayList<BerlinmodTripRecord> dataTrips =
				CSVRecords.readRecords(args.length > 0 ? args[0] : "/data/berlinmod_trips.csv",
						List.of(0,1,2,3,4), BerlinmodTripRecord::builder);

		List<TGeomPoint> trips = new ArrayList<>();
		double maxSpeed = 0;
		for (BerlinmodTripRecord tripRec : dataTrips) {
			trips.add(tripRec.getTrip());
			// Compute max speed
			double currentSpeed = ((TFloat) tripRec.getTrip().speed(true)).maxValue();
			if (maxSpeed < currentSpeed)
				maxSpeed = currentSpeed;
		}
		// Build the speed-time TBox from the speed span, from 0 to the max speed,
		// and the temporal extent of the trips
		STBox extent = TGeomPoint.extent(trips);
		TsTzSpan temporalExtent = (TsTzSpan) extent.toTstzspan();
		TBox speedTimeExtent = TBox.make(FloatSpan.make(0.0, maxSpeed, true, true),
				temporalExtent);
		System.out.println(speedTimeExtent.out(6));

		// bin sizes
		double speedBinSize = 10.0;
		Duration temporalBinSize = Duration.ofDays(1);
		// origins
		double speedOrigin = 0.0;
		OffsetDateTime temporalOrigin =
				date_to_timestamptz(timestamptz_to_date(temporalExtent.lower()));

		List<TBox> speedTimeTiles = speedTimeExtent.valueTimeTilesFloat(speedBinSize,
				temporalBinSize, speedOrigin, temporalOrigin, true);
		ArrayList<TripsInSpeedTimeTile> tiles = new ArrayList<>();
		for (int i = 0; i < speedTimeTiles.size(); i++)
			tiles.add(new TripsInSpeedTimeTile(i, speedTimeTiles.get(i)));
		for (TripsInSpeedTimeTile tile : tiles)
			System.out.printf("Tile %2d: %s%n", tile.getId(), tile.getTile().out(0));

		System.out.printf("Created %d Speed Time tiles.%n", tiles.size());
		System.out.println("Processing records");
		for (TripsInSpeedTimeTile tile : tiles) {
			System.out.printf("Tile %d <- Trips ", tile.getId());
			for (BerlinmodTripRecord tripRec : dataTrips) {
				TNumber speed = (TNumber) tripRec.getTrip().speed(true);
				Temporal split = speed.atTbox(tile.getTile());
				if (split != null) {
					System.out.printf("%d ", tripRec.getId());
					tile.incrementCount();
					tile.addDuration(split.duration(false));
				}
			}
			System.out.println();
		}
		System.out.println("-----------------------------------");
		System.out.println("Speed-time tiles summarization");
		System.out.println("-----------------------------------");
		for (TripsInSpeedTimeTile tile : tiles) {
			String tboxStr = tile.getTile().out(0);
			if (tile.getCount() > 0)
				System.out.printf("Tile: %d, Box: %s, Count: %d, Duration: %s%n",
						tile.getId(), tboxStr, tile.getCount(), tile.getDurationAsString());
			else
				System.out.printf("Tile: %d, Box: %s, Count: %d%n",
						tile.getId(), tboxStr, tile.getCount());
		}
	}
}
