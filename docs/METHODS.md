# How the measurements lead to locations

## Waveform cross-correlation

Nearby earthquakes recorded at the same station often share much of their propagation path. Their waveforms can resemble each other closely enough that shifting one recording aligns many samples at once. This alignment can resolve a relative arrival time more precisely than selecting each onset independently.

For two sampled windows, a normalized correlation at trial lag k is

```text
r(k) = Σ [x(n) − mean(x)] [y(n+k) − mean(y_k)]
       / sqrt(Σ [x(n) − mean(x)]² × Σ [y(n+k) − mean(y_k)]²)
```

The sums cover the comparison window. Each shifted window uses its own mean and energy. A coefficient near +1 indicates very similar shape and polarity. Near −1 indicates reversed polarity. DDCorr uses signed positive correlation by default.

DDCorr calculates the normalized curve in both event orders and averages the corresponding curves. It searches a finite range around the starting marker difference. A parabola fitted to the largest sampled peak and its immediate neighbours estimates a sub-sample lag. That fit is most reliable when the peak is well resolved. Narrow frequency bands can produce several similar peaks separated by approximately a wave period.

The windows begin at each event's phase marker plus the configured offset. If event j's matching feature falls later in its window, the measured lag is positive. DDCorr exports

```text
dt(i,j) = (pick_i − origin_i) − (pick_j − origin_j) − lag
```

This is travel time for event i minus travel time for event j. For the course settings, the export weight is r² evaluated at the fitted lag. Acceptance uses the sampled peak and the configured ambiguity, boundary and signal-to-noise checks.

## Filtering, sampling and components

The bandpass suppresses frequencies outside the selected band. Forward and reverse filtering removes the filter's phase shift and squares its amplitude response. The waveform needs real data outside the comparison window so edge effects can decay.

Resampling to a lower rate includes an anti-alias filter. Without it, frequencies above the new Nyquist frequency could appear as spurious lower frequencies. The resampled grid controls sampled-lag spacing. Sub-sample interpolation refines the estimated peak within that grid.

P uses vertical recordings. S averages the normalized curves of usable shared horizontal channels. Both events must have adequate signal-to-noise on every component that contributes. The threshold applies to the averaged S curve. The report shows the individual curves and preferred lags.

A high coefficient establishes waveform similarity. For repeater work, examine multiple stations, window choices and repeated arrivals. Overlapping cuts of the same earthquake can also correlate almost perfectly.

## DDSync and graph consistency

For one station and phase, events are graph nodes and measured differences are edges. DDSync estimates one value theta_i per event so that theta_i − theta_j fits each retained edge.

```text
minimize over theta    Σ w_ij [theta_i − theta_j − dt_ij]²
```

Adding the same constant to every theta in a component changes none of its edge differences. Fixing a reference theta to zero removes this ambiguity. Robust reweighting and pruning reduce the influence of inconsistent edges.

For three events, consistent differences satisfy dt_ij + dt_jk = dt_ik. Redundant paths through the graph let many measurements constrain the same relative times. DDSync can therefore denoise the observed differences and identify disagreement without a velocity model.

Tree edges have no independent cycle check. Shared errors tied to individual events can also remain perfectly consistent. Connectivity and small closure errors need interpretation alongside waveform evidence.

## GraphSplit prelocation and local DD

Travel times connect the synchronized observations to source position and origin-time corrections. Linearization gives contributions from the spatial travel-time gradient and the origin-time change.

```text
change in arrival time ≈ gradient(T) · change in position + change in origin time
```

Prelocation fits the differences to each DDSync reference across the station network. It provides initial relocated positions. Local DD then constructs nearby event pairs from those positions, using pairs with enough shared station/phase measurements.

For nearby sources recorded at the same station, much of the ray path is shared. Subtracting their arrival equations reduces common path errors. Relative locations can sharpen even when the absolute cluster position remains sensitive to the velocity model and network geometry.

GraphSplit controls the local graph with the neighbour count and mutual selection. Its linear systems solve for spatial and origin-time changes together. Damping and gauge constraints control poorly resolved motion and the common shift of connected groups.

## Papers and source code

Poupinet, G., Ellsworth, W. L., and Fréchet, J. (1984). Monitoring velocity variations in the crust using earthquake doublets. Journal of Geophysical Research, 89, 5719–5731. https://doi.org/10.1029/JB089iB07p05719

Waldhauser, F., and Ellsworth, W. L. (2000). A double-difference earthquake location algorithm. Bulletin of the Seismological Society of America, 90, 1353–1368. https://doi.org/10.1785/0120000006

Trugman, D. T., and Shearer, P. M. (2017). GrowClust: A hierarchical clustering algorithm for relative earthquake relocation, with application to the Spanish Springs and Sheldon, Nevada, earthquake sequences. Seismological Research Letters, 88, 379–391. https://doi.org/10.1785/0220160188

Heimisson, E. R., and Yu, Y. (2026). DDSync: Graph-based denoising of differential travel-time observations with applications to pick reconstruction and path-difference tomography. Seismological Research Letters. https://doi.org/10.1785/0220260086

Heimisson, E. R. (2026). GraphSplit: Sparse double-difference earthquake relocation from synchronized differential-time graphs. ESS Open Archive, version 1. https://doi.org/10.22541/essoar.15009811/v1

Implementations are available in the [DDCorr](https://github.com/eliasrh/DDCorr.jl), [DDSync](https://github.com/eliasrh/DDSync) and [GraphSplit](https://github.com/eliasrh/GraphSplit.jl) repositories.
