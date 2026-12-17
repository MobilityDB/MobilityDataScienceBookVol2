package book.examples;

import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;

import book.examples.utils.BerlinmodTripRecord;
import book.examples.utils.CSVRecords;
import book.examples.utils.TripsInSpeedTimeTile;
import types.TBox;
import types.TNumber;

// Exercise: trips with speed in [23, 33] during a day, from the tile summaries only
public class JMEOS08a {

	public static void main(String[] args) throws Exception {
		CSVRecords.setSkipHeaderLines(1);
		ArrayList<BerlinmodTripRecord> dataTrips =
				CSVRecords.readRecords(args.length > 0 ? args[0] : "/data/berlinmod_trips.csv",
				List.of(0,1,2,3,4),
				BerlinmodTripRecord::builder);
		ArrayList<TripsInSpeedTimeTile> tiles =
				SpeedTimeTiling.tiles(dataTrips, Duration.ofDays(1));

		// Query box: speed in [23, 33] during June 3 and 4, 2020
		TBox query = TBox.in("TBOXFLOAT XT([23, 33],[2020-06-03, 2020-06-05))");
		Set<Integer> candidates = new TreeSet<>();
		for (TripsInSpeedTimeTile tile : tiles) {
			if (tile.getCount() > 0 && tile.getTile().overlaps(query)) {
				System.out.printf("Tile %d: %s, %d trips%n", tile.getId(),
						tile.getTile().out(0), tile.getTripIds().size());
				candidates.addAll(tile.getTripIds());
			}
		}
		System.out.printf("%d candidate trips: %s%n", candidates.size(), candidates);

		// Candidates whose speed actually enters the query box
		int exact = 0;
		for (BerlinmodTripRecord tripRec : dataTrips)
			if (candidates.contains(tripRec.getId()) &&
					((TNumber) tripRec.getTrip().speed(true)).atTbox(query) != null)
				exact++;
		System.out.printf("%d of them satisfy the query exactly%n", exact);
	}
}
