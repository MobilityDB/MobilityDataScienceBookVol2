package book.examples;

import static functions.GeneratedFunctions.date_to_timestamptz;
import static functions.GeneratedFunctions.timestamptz_to_date;

import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;

import book.examples.utils.BerlinmodTripRecord;
import book.examples.utils.TripsInSpeedTimeTile;
import types.FloatSpan;
import types.STBox;
import types.TBox;
import types.TFloat;
import types.TGeomPoint;
import types.TNumber;
import types.TsTzSpan;
import types.Temporal;

// The speed-time tiling of JMEOS08, with the temporal bin size as a parameter
public class SpeedTimeTiling {

	public static ArrayList<TripsInSpeedTimeTile> tiles(
			ArrayList<BerlinmodTripRecord> dataTrips, Duration binSize) {
		List<TGeomPoint> trips = new ArrayList<>();
		double maxSpeed = 0;
		for (BerlinmodTripRecord tripRec : dataTrips) {
			trips.add(tripRec.getTrip());
			double currentSpeed = ((TFloat) tripRec.getTrip().speed(true)).maxValue();
			if (maxSpeed < currentSpeed)
				maxSpeed = currentSpeed;
		}
		STBox extent = TGeomPoint.extent(trips);
		TsTzSpan temporalExtent = (TsTzSpan) extent.toTstzspan();
		TBox speedTimeExtent = TBox.make(FloatSpan.make(0.0, maxSpeed, true, true),
				temporalExtent);
		System.out.println(speedTimeExtent.out(6));

		double speedBinSize = 10.0;
		double speedOrigin = 0.0;
		OffsetDateTime temporalOrigin =
				date_to_timestamptz(timestamptz_to_date(temporalExtent.lower()));
		List<TBox> speedTimeTiles = speedTimeExtent.valueTimeTilesFloat(speedBinSize,
				binSize, speedOrigin, temporalOrigin, true);
		System.out.printf("Created %d Speed Time tiles.%n", speedTimeTiles.size());

		ArrayList<TripsInSpeedTimeTile> tiles = new ArrayList<>();
		for (int i = 0; i < speedTimeTiles.size(); i++)
			tiles.add(new TripsInSpeedTimeTile(i, speedTimeTiles.get(i)));

		for (TripsInSpeedTimeTile tile : tiles) {
			for (BerlinmodTripRecord tripRec : dataTrips) {
				TNumber speed = (TNumber) tripRec.getTrip().speed(true);
				Temporal split = speed.atTbox(tile.getTile());
				// in JMEOS08, when a trip has a portion in the tile
				if (split != null) {
					tile.incrementCount();
					tile.addDuration(split.duration(false));
					tile.addTripId(tripRec.getId());
				}
			}
		}
		return tiles;
	}
}
