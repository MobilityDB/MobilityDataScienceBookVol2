package book.examples;

import java.time.Duration;
import java.util.ArrayList;
import java.util.List;

import book.examples.utils.BerlinmodTripRecord;
import book.examples.utils.CSVRecords;
import book.examples.utils.TripsInSpeedTimeTile;

// Exercise: speed-time tiles with an 8-hour temporal granularity
public class JMEOS08b {

	public static void main(String[] args) throws Exception {
		CSVRecords.setSkipHeaderLines(1);
		ArrayList<BerlinmodTripRecord> dataTrips =
				CSVRecords.readRecords(args.length > 0 ? args[0] : "/data/berlinmod_trips.csv",
				List.of(0,1,2,3,4),
				BerlinmodTripRecord::builder);
		ArrayList<TripsInSpeedTimeTile> tiles =
				SpeedTimeTiling.tiles(dataTrips, Duration.ofHours(8));
		for (TripsInSpeedTimeTile tile : tiles) {
			String tboxStr = tile.getTile().out(0);
			if (tile.getCount() > 0)
				System.out.printf("Tile: %d, %s, Count: %d, Duration: %s%n",
						tile.getId(), tboxStr, tile.getCount(), tile.getDurationAsString());
			else
				System.out.printf("Tile: %d, %s, Count: 0%n", tile.getId(), tboxStr);
		}
	}
}
