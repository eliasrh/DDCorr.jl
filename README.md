# DDCorr.jl

DDCorr measures waveform similarity and relative timing between earthquakes recorded at the same station. It reads event SAC files and writes differential travel times, a numbered catalogue, station coordinates, correlation matrices and an HTML report.

**New for large catalogues.** DDCorr writes `catalog.txt` and `stations.txt` after checking the SAC headers, even with `--inspect`. The default remains one combined `dt.cc`. To start DDSync as each station and phase finishes, set `dtcc_layout = "station_phase"` under `[output]` in [src/advanced.toml](src/advanced.toml). For example, P measurements for Z7.DYSA appear in `correlations/Z7.DYSA/P/dt.cc`. Choose `"both"` to keep the combined file too.

Use `--no-plots` to process results in batches on disk and reduce memory use. See the [settings and memory guide](docs/INPUTS_OUTPUTS.md) and [DDSync instructions](docs/RELOCATION.md).

**Upgrading an older run?** If your TOML points to a separate settings file under `[advanced]`, [move its settings into the run TOML](docs/INPUTS_OUTPUTS.md#upgrading-an-older-run) before starting. DDCorr now stops on that reference. Existing single-file runs need no changes.

**[Start the walkthrough](docs/START_HERE.md).** Follow the complete path from event files to correlations, synchronized times and earthquake relocation with DDSync and GraphSplit. In a downloaded copy, open `docs/START_HERE.html`.

[![Earthquake Relocation Step by Step — DDCorr, DDSync and GraphSplit](docs/assets/video_walkthrough_thumbnail.png)](https://www.youtube.com/watch?v=kZSN2JyA7ao)

**[Watch the narrated walkthrough on YouTube](https://www.youtube.com/watch?v=kZSN2JyA7ao)** (16 minutes 46 seconds). Elías Rafn Heimisson walks through SAC inputs, correlation settings and diagnostics, DDSync, and GraphSplit. The video includes English captions, chapters, method references and data credits.

The course uses 100 Bárðarbunga earthquakes as a small, reproducible example. DDCorr is intended for systematic correlation of event archives across stations. The example demonstrates the file formats, processing and diagnostics. Scientific applications need appropriate picks, windows, frequency bands, station coverage and a velocity model for their region.

- [Preparing SAC files with ObsPy](docs/SAC_WITH_OBSPY.md)
- [Waveform timing and graph-based relocation](docs/METHODS.md)
- [Complete settings and output reference](docs/INPUTS_OUTPUTS.md)
- [Reading the Iceland report](docs/REPORT_GUIDE.txt)
- [DDSync and GraphSplit walkthrough](docs/RELOCATION.md)
- [Video narration and screen sequence](docs/VIDEO_SCRIPT.md)
- [Iceland100 waveform download](https://github.com/eliasrh/DDCorr.jl/releases/download/usp-workshop-2026.12/Iceland100.zip)

## DDSync and GraphSplit: papers and software

**DDSync** fits consistent relative arrival times from differential-time graphs. Please cite the method paper when using it:

Heimisson, E. R., and Yu, Y. (2026). *DDSync: Graph-Based Denoising of Differential Travel-Time Observations with Applications to Pick Reconstruction and Path-Difference Tomography.* **Seismological Research Letters**. <https://doi.org/10.1785/0220260086>

Software and instructions: **[github.com/eliasrh/DDSync](https://github.com/eliasrh/DDSync)**.

**GraphSplit** uses synchronized times for prelocation and sparse double-difference relocation. Please cite the preprint when using it:

Heimisson, E. R. (2026). *GraphSplit: Sparse Double-Difference Earthquake Relocation From Synchronized Differential-Time Graphs.* **ESS Open Archive**, preprint, version 1. <https://doi.org/10.22541/essoar.15009811/v1>

Software and instructions: **[github.com/eliasrh/GraphSplit.jl](https://github.com/eliasrh/GraphSplit.jl)**.

Record the software versions used in your analysis as well as citing the papers. The [relocation walkthrough](docs/RELOCATION.md) runs these programs directly from their own repositories.

## Funding acknowledgment

This course was developed with support from the **São Paulo Research Foundation (FAPESP), Visiting Researcher grant 2026/04804-7**, which supports Elías Rafn Heimisson's stay at the **Institute of Energy and Environment (IEE), University of São Paulo**. The [GraphSplit preprint](https://doi.org/10.22541/essoar.15009811/v1) acknowledges the same grant and host institution.

## Credit for the Iceland100 data

Please cite **both the original catalogue paper and the waveform network** when using this example:

- **Catalogue:** Ágústsdóttir, T., Winder, T., Woods, J., White, R. S., Greenfield, T., and Brandsdóttir, B. (2019). *Intense seismicity during the 2014–2015 Bárðarbunga–Holuhraun rifting event, Iceland, reveals the nature of dike-induced earthquakes and caldera collapse mechanisms.* Journal of Geophysical Research: Solid Earth, 124, 8331–8357. <https://doi.org/10.1029/2018JB016010>. The starting event information is a 100-event subset of **Data Set S1**.
- **Waveforms:** University of Cambridge, **Northern Volcanic Zone network (Z7, 2010–2015)**. <https://doi.org/10.7914/SN/Z7_2010>. Recordings were retrieved through **EarthScope/IRIS FDSN services**.

DDCorr's teaching package supplies SAC cuts of those recordings and predicted P/S markers. Credit for collecting the recordings and producing the original catalogue belongs to the network operators and paper authors. [Data sources, processing and reuse information](docs/DATA_SOURCES.md) are also included inside Iceland100.zip.

## Software and archived workshop

DDCorr accepts Julia 1.10 or later within the 1.x series. Keep an existing working installation. The worked course was tested with Julia 1.12.3; that exact version is not required. Python and ObsPy are used when preparing or downloading waveforms. DDSync and GraphSplit are run directly from their own repositories.

For P-only processing, set `enabled = false` under `[S]` in your run TOML. Both phases are enabled by default. Run settings override the matching package defaults. Set the file layout only in `src/advanced.toml`.

The original USP course, editable slide decks and offline software bundle are preserved on [usp-workshop-2026](https://github.com/eliasrh/DDCorr.jl/tree/usp-workshop-2026). Its [versioned archive](https://github.com/eliasrh/DDCorr.jl/releases/tag/usp-workshop-2026.12) includes citation metadata for reporting.
