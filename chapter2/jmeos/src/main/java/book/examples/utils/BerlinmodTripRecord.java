package book.examples.utils;

import static functions.GeneratedFunctions.date_in;
import static functions.GeneratedFunctions.date_out;
import static functions.GeneratedFunctions.timestamptz_in;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;

import types.TGeomPoint;
import types.Temporal;

// A BerlinMOD trip, one line of berlinmod_trips.csv, with its trip as a temporal point
public class BerlinmodTripRecord extends TripRecord {
	private int tripId;
	private TGeomPoint trip; // from HexWKB

	// more information
	private int vehicleId;
	private OffsetDateTime startDate; // it is a date with no time
	private int startDateNoTime;  // no time
	private int seqNo;

	private BerlinmodTripRecord() {
	}

	public static BerlinmodTripRecord builder(String[] aLine, List<Integer> colsPositions) {
		BerlinmodTripRecord auxi = new BerlinmodTripRecord();
		try {
			auxi.tripId = Integer.valueOf(aLine[colsPositions.get(0)]);
			auxi.vehicleId = Integer.valueOf(aLine[colsPositions.get(1)]);
			auxi.startDate = timestamptz_in(aLine[colsPositions.get(2)], -1);
			auxi.startDateNoTime = date_in(aLine[colsPositions.get(2)]);
			auxi.seqNo = Integer.valueOf(aLine[colsPositions.get(3)]);
			auxi.trip = (TGeomPoint) Temporal.fromHexWKB(aLine[colsPositions.get(4)]);
			return auxi;
		}
		catch (Exception e) {
			System.err.println("Invalid Record ignored " + String.join(", ", aLine) + e);
			return null;
		}
	}

	@Override
	public String toString() {
		return String.format("%s %s %s %s %s", tripId, vehicleId, startDate, seqNo, getTripAsString());
	}

	public int getVehicleId() {
		return vehicleId;
	}

	public OffsetDateTime getDate() {
		return startDate;
	}

	public int getDateNoTime() {
		return startDateNoTime;
	}

	public String getDateNoTimeAsString() {
		return date_out(startDateNoTime);
	}

	public int getSeqNo() {
		return seqNo;
	}

	public String getTripAsString() {
		return trip.asEWKT(15);
	}

	public TGeomPoint getTrip() {
		return trip;
	}

	public long getMillisec() {
		return startDate.toInstant().toEpochMilli();
	}

	// The instants of the trip, each a point and its timestamp
	@Override
	public Set<BerlinmodInstantRecord> unnest() {
		Set<BerlinmodInstantRecord> treeSet = new TreeSet<>();
		for (Temporal instant : trip.instants()) {
			TGeomPoint point = (TGeomPoint) instant;
			treeSet.add(BerlinmodInstantRecord.builder(getId(), getVehicleId(),
				point.startTimestamptz(), getSeqNo(), point.values().get(0).asEWKT(6)));
		}
		return treeSet;
	}

	@Override
	public int getId() {
		return tripId;
	}
}
