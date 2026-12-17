package book.examples.utils;

import static functions.GeneratedFunctions.interval_from_parts;
import static functions.GeneratedFunctions.interval_out;

import java.time.Duration;
import java.util.Set;
import java.util.TreeSet;

import types.TBox;

// The TripsInSpeedTimeTile class printed in chapter 2 (Sect. Speed-time tiles)
public class TripsInSpeedTimeTile {
	// tile information
	private int tileID;
	private TBox tile;

	// aggregated information of partial trips in the tile
	private int count = 0;
	private Duration duration = Duration.ZERO;
	private Set<Integer> tripIds = new TreeSet<>();  // trips in the tile

	public TripsInSpeedTimeTile(int newTileID, TBox newTile) {
		tileID = newTileID;
		tile = newTile;
	}

	public void incrementCount() {
		count++;
	}

	public void addDuration(Duration newDuration) {
		duration = duration.plus(newDuration);
	}

	public void addTripId(int tripId) {
		tripIds.add(tripId);
	}

	public int getId() {
		return tileID;
	}

	public TBox getTile() {
		return tile;
	}

	public int getCount() {
		return count;
	}

	// The duration as MEOS writes an interval of hours, minutes and seconds
	public String getDurationAsString() {
		return interval_out(interval_from_parts(0, 0, duration.toNanos() / 1000));
	}

	public Set<Integer> getTripIds() {
		return tripIds;
	}
}
