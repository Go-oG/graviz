## 0.0.2

* Switched to `equatable` 2.x for compatibility with Graviz and added a `LinearScale` example for parallel coordinates.

## 0.0.1

* Cyclic color ramps wrap tiny negative inputs safely and use the first color for non-finite inputs. Gamma must be positive and finite.
* Tick rounding preserves closely spaced values at large magnitudes. Normalized band boundaries stay within the unit interval.
* Diverging scales expand both ends when nice is enabled. Sequential and diverging scales reject nonempty axis breaks. Log scales return the configured unknown value for zero and opposite-sign inputs.
* Quantile and quantize scales accept `nice` and `tickCount` updates. Quantile calculations ignore non-finite samples and use the original distribution even when nice is enabled.
* Ordinal index caches are private. Use `indexOfDomain`, `map` and `invert` for lookups.
* Continuous scales now precompute segment coefficients, clamp inverse mappings in the transformed domain, and apply rounding after custom interpolation. Axis ticks follow the visible range and interval settings.
* Scale domains and ranges are read-only snapshots. Use `update` on mutable scales. Custom subclasses can replace snapshots with `setDomain` and `setRange` when rebuilding.
* Ordinal keys use Dart equality and hashing. Band lookups respect sorted, reversed and weighted layouts. Boundary axes select the nearest boundary.
* Time intervals apply the selected time zone before rounding. `TimeScale.outPadding` reserves the specified number of time steps at each end.
* `ColorScale` compiles color stops by default. Set `lutSize` to 256 or 512 for approximate RGB sampling. Color inversion returns a closest match and can be ambiguous for repeated colors.
* Quantile, quantize and threshold scales use numeric domain semantics. Empty output ranges return the configured unknown value. Descending numeric ticks retain the requested direction.

