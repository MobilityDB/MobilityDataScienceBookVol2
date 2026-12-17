package book.examples;

import java.util.ArrayList;
import java.util.List;

import book.examples.utils.BerlinmodTripRecord;
import book.examples.utils.CSVRecords;

// The BerlinMOD trips of chapter 2 disassembled into their instants, in chronological order
public class JMEOS04 {

	public static void main(String[] args) throws Exception {
		CSVRecords.setSkipHeaderLines(1);  // header
		// Read the BerlinMOD trips, one per line of the CSV file.
		// The second parameter gives the columns that populate a
		// BerlinmodTripRecord, built by the last parameter.
		ArrayList<BerlinmodTripRecord> data =
				CSVRecords.readRecords(args.length > 0 ? args[0] : "/data/berlinmod_trips.csv",
				List.of(0,1,2,3,4), BerlinmodTripRecord::builder);
		// Disassemble the trips and write their instants to another CSV file
		// in chronological order
		CSVRecords.writeInstantRecords(
				args.length > 1 ? args[1] : "/data/berlinmod_disassembled_trips.csv", data,
				BerlinmodTripRecord::unnest);
	}
}
