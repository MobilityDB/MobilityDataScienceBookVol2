package book.examples;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import book.examples.utils.AISReadRecords;
import book.examples.utils.AISRecord;
import book.examples.utils.PGDBStore;
import book.examples.utils.ShipRecord;
import functions.GeneratedFunctions;

// The AIS example of chapter 2 on the DMA data: filtered records, the ships, stored in MobilityDB
public class JMEOS03 {

	public static void main(String[] args) throws Exception {
		GeneratedFunctions.meos_set_datestyle("ISO, DMY", null);  // day/month/year
		AISReadRecords.setSkipHeaderLines(1);  // header
		// Read the CSV file.
		// The records are in chronological order, not sorted by MMSI.
		// A HashMap associates each MMSI with all its AIS records.
		// The second parameter gives the columns that populate an AISRecord
		// and the last one is a lambda that filters the records.
		HashMap<Long, ArrayList<AISRecord>> data =
				AISReadRecords.readRecords(args.length > 0 ? args[0] : "/data/aisclean-2026-01-20.csv",
				List.of(0,2,3,4,7),
				aRec -> aRec.getLatitude() >= 40.18 && aRec.getLatitude() <= 84.17 &&
						aRec.getLongitude() >= -16.1 && aRec.getLongitude() <= 32.88 &&
						aRec.getSOG() >= 0 && aRec.getSOG() <= 1022);

		// Once all the AIS records are read, compute the temporal
		// attributes trip and SOG of each MMSI, kept as ShipRecords
		ArrayList<ShipRecord> shipRecords = new ArrayList<>();
		for (Map.Entry<Long, ArrayList<AISRecord>> aisRecsMMSI : data.entrySet()) {
			System.out.println("Processing trip and SOG for MMSI " + aisRecsMMSI.getKey());
			shipRecords.add(ShipRecord.builder(aisRecsMMSI.getKey(), aisRecsMMSI.getValue()));
		}
		for (ShipRecord trip : shipRecords) {
			System.out.printf("  Trip %d-> Number of instants: %d, Distance travelled %f%n",
					trip.getMMSI(), trip.getTrip().numInstants(), trip.getTrip().length(true));
			System.out.printf(" Simplified Trip by Douglas-Peucker %d-> Number of instants: %d, Distance travelled %f%n",
					trip.getMMSI(), trip.getSimplifiedTrip().numInstants(),
					trip.getSimplifiedTrip().length(true));
		}

		// Store the ships in the AIS database of the book
		PGDBStore db = new PGDBStore();
		db.connectToDatabase("ais");
		db.createShipsTable();
		db.populateShipsTable(shipRecords);
	}
}
