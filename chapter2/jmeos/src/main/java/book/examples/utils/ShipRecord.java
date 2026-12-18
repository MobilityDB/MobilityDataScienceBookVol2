package book.examples.utils;

import static functions.GeneratedFunctions.geogpoint_make2d;

import java.util.ArrayList;
import java.util.List;

import functions.interpType;
import types.Geography;
import types.TFloatInst;
import types.TGeogPoint;
import types.TGeogPointInst;
import types.TGeomPoint;
import types.TFloat;
import types.TSequence;
import types.Temporal;

// A ship: its MMSI, its trip and SOG built from its AIS records, and its simplified trip
public class ShipRecord {

	/* Epsilon distance used for simplification (meters) */
	static final double DELTA_DISTANCE = 20;
	/* Planar coordinate system of the simplification, ETRS89 / UTM zone 32N */
	static final int PLANAR_SRID = 25832;

	private long MMSI;            /* Identifier of the trip */
	private TGeogPoint trip;      /* Trip constructed from the input instants */
	private TFloat SOG;           /* SOG constructed from the input instants */
	private TGeomPoint simplifiedTrip;

	public static ShipRecord builder(Long ID, ArrayList<AISRecord> aisRecs) {
		System.out.println("Number of records after the filter was applied: " + aisRecs.size());
		ShipRecord auxi = new ShipRecord();
		List<Temporal> tripInstants = new ArrayList<>(aisRecs.size());
		List<Temporal> sogInstants = new ArrayList<>(aisRecs.size());
		for (AISRecord aisRecord : aisRecs) {
			Geography geo = new Geography(geogpoint_make2d(4326,
				aisRecord.getLongitude(), aisRecord.getLatitude()));
			tripInstants.add(TGeogPointInst.make(geo, aisRecord.getT()));
			sogInstants.add(TFloatInst.make(aisRecord.getSOG(), aisRecord.getT()));
		}
		auxi.MMSI = ID;
		// Create the trip and the SOG sequences
		auxi.trip = (TGeogPoint) TSequence.make(tripInstants, true, true,
			interpType.LINEAR.getValue(), true);
		auxi.SOG = (TFloat) TSequence.make(sogInstants, true, true,
			interpType.LINEAR.getValue(), true);
		// Douglas-Peucker simplification synchronized in time (synchronize = true),
		// on the trip transformed to planar coordinates in meters
		TGeomPoint planar = (TGeomPoint) ((TGeomPoint) auxi.trip.toTgeompoint())
			.transform(PLANAR_SRID);
		auxi.simplifiedTrip = (TGeomPoint) planar.douglasPeuckerSimplify(DELTA_DISTANCE, true);
		return auxi;
	}

	public TGeogPoint getTrip() {
		return trip;
	}

	public String getTripAsString() {
		return trip.asEWKT(15);
	}

	public TGeomPoint getSimplifiedTrip() {
		return simplifiedTrip;
	}

	public TFloat getSOG() {
		return SOG;
	}

	public String getSOGAsString() {
		return SOG.out(15);
	}

	public long getMMSI() {
		return MMSI;
	}
}
