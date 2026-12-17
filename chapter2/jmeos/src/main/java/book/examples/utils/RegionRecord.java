package book.examples.utils;

import java.util.List;

import types.Geo;
import types.Geometry;

// The region of Brussels, the line of brussels_region.csv
public class RegionRecord {
	private String name;
	private Geo geom;
	private String geomAsString;

	private RegionRecord() {
	}

	public static RegionRecord builder(String aLine[], List<Integer> colPositions) {
		RegionRecord auxi = new RegionRecord();
		// Order of strings: name geom
		try {
			auxi.name = aLine[colPositions.get(0)];
			auxi.geom = Geometry.in(aLine[colPositions.get(1)], -1);
			auxi.geomAsString = aLine[colPositions.get(1)];
			if (auxi.geom == null) {
				System.out.println("Failed to parse geometry for region " + auxi.name);
				return null;
			}
			return auxi;
		}
		catch (Exception e) {
			System.err.println("Invalid Record ignored " + String.join(", ", aLine) + e);
			return null;
		}
	}

	public String getName() {
		return name;
	}

	public Geo getGeom() {
		return geom;
	}

	@Override
	public String toString() {
		return String.format("%s %s", name, geomAsString);
	}
}
