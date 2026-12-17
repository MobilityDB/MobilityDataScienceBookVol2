package book.examples;

import static functions.GeneratedFunctions.timestamptz_in;

import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;

import book.examples.utils.BerlinmodTripRecord;
import book.examples.utils.CSVRecords;
import types.STBox;
import types.SpanSet;
import types.TGeomPoint;
import types.Temporal;
import types.TsTzSpanSet;

// The temporal aggregation of chapter 2: the extent of the trips and their temporal count by hour
public class JMEOS07 {

	public static void main(String[] args) throws Exception {
		CSVRecords.setSkipHeaderLines(1);  // skip header
		// Read the CSV file into a collection.
		// First parameter absolute path of the CSV file
		// Second parameter indicate the positional columns to use when
		// populating a BerlinmodTripRecord.
		// Last parameter the name of the fn to build a BerlinmodTripRecord.
		ArrayList<BerlinmodTripRecord> dataTrips =
				CSVRecords.readRecords(args.length > 0 ? args[0] : "/data/berlinmod_trips.csv",
				List.of(0,1,2,3,4),
				BerlinmodTripRecord::builder);

		// Use this starting time and an hour granularity
		OffsetDateTime origin = timestamptz_in("2020-06-01", -1);
		Duration interval = Duration.ofHours(1);
		List<TGeomPoint> trips = new ArrayList<>();
		List<SpanSet> times = new ArrayList<>();
		for (BerlinmodTripRecord tripRec : dataTrips) {
			trips.add(tripRec.getTrip());
			// The time of the trip, with an hour precision
			times.add(((TsTzSpanSet) tripRec.getTrip().time()).tprecision(interval, origin));
		}
		// The two aggregates: the spatiotemporal extent and the temporal count
		STBox extent = TGeomPoint.extent(trips);
		Temporal tcount = SpanSet.tCount(times);

		System.out.printf("%n%d trip records read%n%n", dataTrips.size());
		// Print extent
		System.out.println("Extent");
		System.out.println("------");
		System.out.println();
		if (extent != null) {
			System.out.println(extent.out(6));
			System.out.println();
		}
		// Print temporal count
		System.out.println("Temporal count");
		System.out.println("--------------");
		System.out.println();
		if (tcount != null)
			for (Temporal seq : tcount.sequences())
				System.out.println(seq.out(0));
	}
}
