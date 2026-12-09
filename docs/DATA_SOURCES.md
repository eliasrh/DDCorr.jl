# Iceland100: original data, paper and reuse

Iceland100 is a teaching subset prepared from published earthquake information and publicly archived waveform recordings. **Please cite both the catalogue paper and the waveform-network DOI**, and acknowledge EarthScope/IRIS for data access.

## Original catalogue and paper

Ágústsdóttir, T., Winder, T., Woods, J., White, R. S., Greenfield, T., and Brandsdóttir, B. (2019). *Intense seismicity during the 2014–2015 Bárðarbunga–Holuhraun rifting event, Iceland, reveals the nature of dike-induced earthquakes and caldera collapse mechanisms.* **Journal of Geophysical Research: Solid Earth, 124**, 8331–8357.

<https://doi.org/10.1029/2018JB016010>

The starting origins, coordinates, depths and magnitudes are from the paper's **Data Set S1**, supplied with its supporting information. The subset contains the first 100 listed events after noon on 23 August 2014, spanning **12:00:29.86–13:48:56.81 UTC**. In the ZIP, **provenance/events.csv** identifies the source line for every event; the event-folder names preserve those S1 line numbers. DDCorr's **`event_id_map.csv`** connects those names to the consecutive IDs in its outputs.

## Original waveform recordings

**University of Cambridge — Northern Volcanic Zone network (Z7, 2010–2015).**

<https://doi.org/10.7914/SN/Z7_2010>

The waveform recordings were retrieved through **EarthScope/IRIS FDSN web services**. The network DOI resolves to the FDSN record identifying the network operator and deployment. The example contains 3,300 SAC component files for 100 events at eleven stations. **provenance/stations.csv** and the acquisition receipts record the station selection and data access.

## What was prepared for this course

The teaching preparation cut the archived recordings into event windows and wrote them as SAC files with catalogue and station metadata. **A and T0 are predicted P and S markers**, calculated with constant speeds of 6.0 and 3.5 km/s. They are not the original authors' manual arrival picks.

DDCorr computes new correlations and differential times from these cuts. DDSync and GraphSplit then produce the example timing estimates and relocations. The package demonstrates the workflow on a small dataset. Its processing choices and resulting locations are separate from the analysis and catalogue published by Ágústsdóttir et al. See the [relocation provenance](../examples/relocation/iceland100/SOURCES.txt) for the example settings and velocity model.

## Attribution and reuse

When using or redistributing the example, retain the catalogue-paper and network citations above, the EarthScope/IRIS acknowledgment, and the processing notes. Cite DDSync and GraphSplit separately when using their methods; their software citations do not replace the original data citations.

The archive includes a public StationXML receipt with unrestricted access status. EarthScope's [data-licensing policy](https://www.unavco.org/data/policies_forms/data-policy/data-license.html), effective 12 June 2025, applies [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) to data without a more restrictive provider licence. This statement concerns the archived recordings; the paper and its supporting information have their own publisher terms.

The ZIP contains these credits in **README.txt** and **DATA_SOURCES.txt** so they remain available without GitHub or an internet connection. **CONTENTS.sha256** checks the archive contents, and **provenance/SAC_SHA256.txt** records waveform-file checksums.
