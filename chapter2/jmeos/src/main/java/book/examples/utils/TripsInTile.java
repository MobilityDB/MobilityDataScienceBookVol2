package book.examples.utils;

import static functions.GeneratedFunctions.interval_from_parts;
import static functions.GeneratedFunctions.interval_out;

import java.time.Duration;

import types.STBox;

// The TripsInTile class printed in chapter 2 (Sect. Spatial tiles)
public class TripsInTile {
	private int tileID;
	private STBox tile;

	// Aggregated information for trips associated with the tile
	private int count = 0;
	private Duration duration = Duration.ZERO;
	private double distance = 0.0;

	public TripsInTile(int newTileID, STBox newTile) {
		tileID = newTileID;
		tile = newTile;
	}

	public int getId() {
		return tileID;
	}

	public void incrementCount() {
		count++;
	}

	public void addDistance(double newDistance) {
		distance += newDistance;
	}

	public void addDuration(Duration newDuration) {
		duration = duration.plus(newDuration);
	}

	public STBox getTile() {
		return tile;
	}

	public int getCount() {
		return count;
	}

	// The duration as MEOS writes an interval of hours, minutes and seconds
	public String getDurationAsString() {
		return interval_out(interval_from_parts(0, 0, duration.toNanos() / 1000));
	}

	public double getDistance() {
		return distance;
	}
}
