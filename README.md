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

DDCorr requires Julia 1.10 or later. The worked course is tested with Julia 1.12.3. Python and ObsPy are used when preparing or downloading waveforms. DDSync and GraphSplit are run directly from their own repositories.

For P-only processing, set `enabled = false` under `[S]` in your run TOML. Both phases are enabled by default. The package defaults in `src/advanced.toml` are overridden by matching entries in the run TOML.

The original USP course, editable slide decks and offline software bundle are preserved on [usp-workshop-2026](https://github.com/eliasrh/DDCorr.jl/tree/usp-workshop-2026). Its [versioned archive](https://github.com/eliasrh/DDCorr.jl/releases/tag/usp-workshop-2026.12) includes citation metadata for reporting.
