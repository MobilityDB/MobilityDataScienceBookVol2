package book.examples;

import java.util.ArrayList;
import java.util.List;

import book.examples.utils.BerlinmodTripRecord;
import book.examples.utils.CSVRecords;
import types.TGeomPoint;
import types.TSpatial;

// The extent aggregation of chapter 2 (Sect. Temporal Aggregation of JMEOS), printing the
// instants and the STBox of the first two trips and the extent after each of them
public class JMEOS07Extent {

	public static void main(String[] args) throws Exception {
		CSVRecords.setSkipHeaderLines(1);
		ArrayList<BerlinmodTripRecord> dataTrips =
				CSVRecords.readRecords(args.length > 0 ? args[0] : "/data/berlinmod_trips.csv",
						List.of(0,1,2,3,4), BerlinmodTripRecord::builder);

		List<TGeomPoint> trips = new ArrayList<>();
		for (BerlinmodTripRecord tripRec : dataTrips) {
			TGeomPoint trip = tripRec.getTrip();
			trips.add(trip);
			if (trips.size() <= 2) {
				int n = trip.numInstants();
				System.out.printf("Trip %d: %d instants%n", tripRec.getId(), n);
				for (int i = 1; i <= n; i++)
					if (i <= 3 || i > n - 2)
						System.out.println(((TSpatial) trip.instantN(i)).asText(15));
				System.out.println("STBox: " + trip.toStbox().out(6));
				// the extent of the trips read so far
				System.out.println("extent= " + TGeomPoint.extent(trips).out(6));
			}
		}
		if (! trips.isEmpty())
			System.out.println("Final extent: " + TGeomPoint.extent(trips).out(6));
	}
}
