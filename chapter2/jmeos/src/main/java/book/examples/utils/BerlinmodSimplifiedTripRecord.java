package book.examples.utils;

import static functions.GeneratedFunctions.date_in;
import static functions.GeneratedFunctions.date_out;
import static functions.GeneratedFunctions.timestamptz_in;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;

import types.TGeomPoint;
import types.Temporal;

// A BerlinMOD trip with its two simplifications, Douglas-Peucker and synchronized Euclidean distance
public class BerlinmodSimplifiedTripRecord extends TripRecord {
	static final double DELTA_DISTANCE = 20;

	private int tripId;
	private TGeomPoint trip; // from HexWKB

	// more information
	private int vehicleId;
	private OffsetDateTime startDate; // it is a date with no time
	private int startDateNoTime;  // no time
	private int seqNo;

	private TGeomPoint simplifiedTripDP;
	private TGeomPoint simplifiedTripSed;

	private BerlinmodSimplifiedTripRecord() {
	}

	public static BerlinmodSimplifiedTripRecord builder(String[] aLine, List<Integer> colsPositions) {
		BerlinmodSimplifiedTripRecord auxi = new BerlinmodSimplifiedTripRecord();
		try {
			auxi.tripId = Integer.valueOf(aLine[colsPositions.get(0)]);
			auxi.vehicleId = Integer.valueOf(aLine[colsPositions.get(1)]);
			auxi.startDate = timestamptz_in(aLine[colsPositions.get(2)], -1);
			auxi.startDateNoTime = date_in(aLine[colsPositions.get(2)]);
			auxi.seqNo = Integer.valueOf(aLine[colsPositions.get(3)]);
			auxi.trip = (TGeomPoint) Temporal.fromHexWKB(aLine[colsPositions.get(4)]);
			// Douglas-Peucker simplification
			auxi.simplifiedTripDP = (TGeomPoint) auxi.trip.douglasPeuckerSimplify(DELTA_DISTANCE, false);
			// Synchronized Euclidean distance simplification (synchronize = true)
			auxi.simplifiedTripSed = (TGeomPoint) auxi.trip.douglasPeuckerSimplify(DELTA_DISTANCE, true);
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

	@Override
	public int getId() {
		return tripId;
	}

	public TGeomPoint getSimplifiedTripDP() {
		return simplifiedTripDP;
	}

	public TGeomPoint getSimplifiedTripSed() {
		return simplifiedTripSed;
	}

	@Override
	Set<? extends InstantRecord> unnest() {
		throw new UnsupportedOperationException("A simplified trip is not written as instants");
	}

	@Override
	public long getMillisec() {
		return startDate.toEpochSecond();
	}
}
