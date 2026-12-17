/*****************************************************************************
 *
 * This MobilityDB code is provided under The PostgreSQL License.
 * Copyright (c) 2025-2026, Université libre de Bruxelles and MobilityDB
 * contributors
 *
 * Permission to use, copy, modify, and distribute this software and its
 * documentation for any purpose, without fee, and without a written
 * agreement is hereby granted, provided that the above copyright notice and
 * this paragraph and the following two paragraphs appear in all copies.
 *
 * IN NO EVENT SHALL UNIVERSITE LIBRE DE BRUXELLES BE LIABLE TO ANY PARTY FOR
 * DIRECT, INDIRECT, SPECIAL, INCIDENTAL, OR CONSEQUENTIAL DAMAGES, INCLUDING
 * LOST PROFITS, ARISING OUT OF THE USE OF THIS SOFTWARE AND ITS DOCUMENTATION,
 * EVEN IF UNIVERSITE LIBRE DE BRUXELLES HAS BEEN ADVISED OF THE POSSIBILITY
 * OF SUCH DAMAGE.
 *
 * UNIVERSITE LIBRE DE BRUXELLES SPECIFICALLY DISCLAIMS ANY WARRANTIES,
 * INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY
 * AND FITNESS FOR A PARTICULAR PURPOSE. THE SOFTWARE PROVIDED HEREUNDER IS ON
 * AN "AS IS" BASIS, AND UNIVERSITE LIBRE DE BRUXELLES HAS NO OBLIGATIONS TO
 * PROVIDE MAINTENANCE, SUPPORT, UPDATES, ENHANCEMENTS, OR MODIFICATIONS.
 *
 *****************************************************************************/

package book.examples;

import functions.MeosException;
import functions.interpType;
import types.STBox;
import types.TGeomPoint;
import types.TPoint;
import types.TSequence;
import types.Temporal;
import java.util.ArrayList;
import java.util.List;

public class JMEOS01 {

    public static void main(String[] args) {
        List<String> wktData = List.of(
            "Point(0 0)@2018-01-01 12:00:00",
            "Point(6, 0)@2018-01-01 12:00:06",
            "Point(6 6)@2018-01-01 12:00:11",
            "Point(9 9@2018-01-01 12:00:14");

        // Read the instants, reporting those MEOS refuses
        List<Temporal> instants = new ArrayList<>();
        for (String aStr : wktData) {
            try {
                instants.add(TGeomPoint.fromText(aStr));
            } catch (MeosException e) {
                System.out.println(e + ": " + aStr);
            }
        }

        // Create the trip sequence
        TPoint trip = (TPoint) TSequence.make(instants, true, true,
            interpType.LINEAR.getValue(), true);

        // Extract some information from the trip
        STBox bounds = trip.toStbox();
        System.out.printf("Trip -> Number of instants: %d, Distance travelled %f,%nBounds: %s%n",
            trip.numInstants(), trip.length(false), bounds.asText(10));
    }
}
