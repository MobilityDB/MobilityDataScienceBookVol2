package book.examples;

import java.util.ArrayList;
import java.util.List;

import book.examples.utils.BerlinmodTripRecord;
import book.examples.utils.CSVRecords;
import book.examples.utils.CommuneRecord;
import book.examples.utils.RegionRecord;
import types.TPoint;
import types.Temporal;

// The distance traveled by the trips inside each commune of Brussels and outside the region
public class JMEOS05 {

	public static void main(String[] args) throws Exception {
		CSVRecords.setSkipHeaderLines(1);  // skip header
		// Read the CSV file into a collection.
		// First parameter absolute path of the CSV file
		// Second parameter indicate the positional columns to use when
		// populating a CommuneRecord.
		// Last parameter the name of the fn to build a CommuneRecord.
		ArrayList<CommuneRecord> communes =
				CSVRecords.readRecords(args.length > 0 ? args[0] : "/data/brussels_communes.csv",
				List.of(0,1,2,3), // id, name, population, geom
				CommuneRecord::builder);
		// The only region in the CSV file is Brussels
		ArrayList<RegionRecord> regions =
				CSVRecords.readRecords(args.length > 1 ? args[1] : "/data/brussels_region.csv",
				List.of(0,1), // name, geom
				RegionRecord::builder);
		RegionRecord brusselsRegion = regions.get(0);
		ArrayList<BerlinmodTripRecord> dataTrips =
				CSVRecords.readRecords(args.length > 2 ? args[2] : "/data/berlinmod_trips.csv",
				List.of(0,1,2,3,4),
				BerlinmodTripRecord::builder);

		double totalInside = 0;
		for (CommuneRecord cc : communes) {
			double d = 0;
			for (BerlinmodTripRecord tripRec : dataTrips) {
				// Clip the trip to the commune geometry
				Temporal atGeom = tripRec.getTrip().atGeom(cc.getGeom());
				if (atGeom != null)
					// Length of the trip within the commune
					d += ((TPoint) atGeom).length(true) / 1000.0;
			}
			System.out.printf("Total length inside %s: %g km%n", cc.getName(), d);
			totalInside += d;
		}
		// Length of the trips outside the Brussels region
		double totalOutside = 0;
		for (BerlinmodTripRecord tripRec : dataTrips) {
			Temporal minusGeom = tripRec.getTrip().minusGeom(brusselsRegion.getGeom());
			if (minusGeom != null)
				totalOutside += ((TPoint) minusGeom).length(true) / 1000.0;
		}
		System.out.printf("Total length inside %s: %g km%n", brusselsRegion.getName(), totalInside);
		System.out.printf("Total length outside %s: %g km%n", brusselsRegion.getName(), totalOutside);
	}
}
