# DDCorr.jl

DDCorr measures waveform similarity and relative timing between earthquakes recorded at the same station. It reads event SAC files and writes differential travel times, a numbered catalogue, station coordinates, correlation matrices and an HTML report.

**[Start the walkthrough](docs/START_HERE.md).** Follow the complete path from event files to correlations, synchronized times and earthquake relocation with DDSync and GraphSplit. In a downloaded copy, open `docs/START_HERE.html`.

The course uses 100 Bárðarbunga earthquakes as a small, reproducible example. DDCorr is intended for systematic correlation of event archives across stations. The example demonstrates the file formats, processing and diagnostics. Scientific applications need appropriate picks, windows, frequency bands, station coverage and a velocity model for their region.

- [Preparing SAC files with ObsPy](docs/SAC_WITH_OBSPY.md)
- [Waveform timing and graph-based relocation](docs/METHODS.md)
- [Complete settings and output reference](docs/INPUTS_OUTPUTS.md)
- [Reading the Iceland report](docs/REPORT_GUIDE.txt)
- [DDSync and GraphSplit walkthrough](docs/RELOCATION.md)
- [Ten-minute video narration and screen sequence](docs/VIDEO_SCRIPT.md)
- [Iceland100 waveform download](https://github.com/eliasrh/DDCorr.jl/releases/download/usp-workshop-2026.12/Iceland100.zip)

## Credit for the Iceland100 data

Please cite **both the original catalogue paper and the waveform network** when using this example:

- **Catalogue:** Ágústsdóttir, T., Winder, T., Woods, J., White, R. S., Greenfield, T., and Brandsdóttir, B. (2019). *Intense seismicity during the 2014–2015 Bárðarbunga–Holuhraun rifting event, Iceland, reveals the nature of dike-induced earthquakes and caldera collapse mechanisms.* Journal of Geophysical Research: Solid Earth, 124, 8331–8357. <https://doi.org/10.1029/2018JB016010>. The starting event information is a 100-event subset of **Data Set S1**.
- **Waveforms:** University of Cambridge, **Northern Volcanic Zone network (Z7, 2010–2015)**. <https://doi.org/10.7914/SN/Z7_2010>. Recordings were retrieved through **EarthScope/IRIS FDSN services**.

DDCorr's teaching package supplies SAC cuts of those recordings and predicted P/S markers. Credit for collecting the recordings and producing the original catalogue belongs to the network operators and paper authors. [Data sources, processing and reuse information](docs/DATA_SOURCES.md) are also included inside Iceland100.zip.

## Software and archived workshop

DDCorr accepts Julia 1.10 or later within the 1.x series. Keep an existing working installation. The worked course was tested with Julia 1.12.3; that exact version is not required. Python and ObsPy are used when preparing or downloading waveforms. DDSync and GraphSplit are run directly from their own repositories.

For P-only processing, set `enabled = false` under `[S]` in your run TOML. Both phases are enabled by default. The package defaults in `src/advanced.toml` are overridden by matching entries in the run TOML.

The original USP course, editable slide decks and offline software bundle are preserved on [usp-workshop-2026](https://github.com/eliasrh/DDCorr.jl/tree/usp-workshop-2026). Its [versioned archive](https://github.com/eliasrh/DDCorr.jl/releases/tag/usp-workshop-2026.12) includes citation metadata for reporting.
