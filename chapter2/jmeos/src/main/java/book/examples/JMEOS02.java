package book.examples;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import book.examples.utils.AISReadRecords;
import book.examples.utils.AISRecord;
import book.examples.utils.ShipRecord;

// The AIS example of chapter 2: the trip and the SOG of each ship, and its simplified trip
public class JMEOS02 {

	public static void main(String[] args) throws Exception {
		// Read the CSV file.
		// The records are in chronological order, not sorted by MMSI.
		// A HashMap associates each MMSI with all its AIS records.
		HashMap<Long, ArrayList<AISRecord>> data =
				AISReadRecords.readRecords(args.length > 0 ? args[0] : "/data/aisinput.csv",
				List.of(0,1,2,3,4));

		// Once all the AIS records are read, compute the temporal
		// attributes trip and SOG of each MMSI
		ArrayList<ShipRecord> tripRecords = new ArrayList<>();
		for (Map.Entry<Long, ArrayList<AISRecord>> aisRecMMSI : data.entrySet()) {
			System.out.println("key= " + aisRecMMSI.getKey());
			tripRecords.add(ShipRecord.builder(aisRecMMSI.getKey(), aisRecMMSI.getValue()));
		}
		for (ShipRecord trip : tripRecords) {
			System.out.printf("Trip %d-> Number of instants: %d, Distance travelled %f%n",
					trip.getMMSI(), trip.getTrip().numInstants(), trip.getTrip().length(true));
			System.out.printf(" Simplified Trip by Douglas-Peucker %d-> Number of instants: %d, Distance travelled %f%n%n",
					trip.getMMSI(), trip.getSimplifiedTrip().numInstants(),
					trip.getSimplifiedTrip().length(true));
		}
	}
}
