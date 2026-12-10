# Ten-minute screen walkthrough

The screen recording follows the commands in Start Here. Record the narration below in one take or as separate chapters. You can send either the complete audio or the numbered chapters for editing. The screen footage can be held, shortened or replayed to fit your delivery. The first silent screen cut runs for about ten minutes. Timing can be adjusted to your narration; installation is completed before the recording starts.

The recording starts with the software and Iceland100 already downloaded and Julia dependencies installed. The opening points viewers to the written setup. The video covers the practical workflow. The methods guide supplies the longer explanations.

## 00:00–00:40 · Introduce the example

**On screen** Open Start Here, then the sibling software and data folders.

**Narration**

In this walkthrough we will start with earthquake waveform files, calculate correlations, and use those measurements to relocate the events. We will run three programs. DDCorr measures the waveform timing differences, DDSync fits consistent relative times, and GraphSplit uses those times to estimate earthquake locations.

Our small Bárðarbunga example uses the catalogue of Ágústsdóttir and colleagues, published in 2019, and recordings from the University of Cambridge Northern Volcanic Zone network, accessed through EarthScope. Please cite the paper and the network; both DOI links are in the guide and data archive. The hundred events illustrate the workflow. A scientific study needs suitable processing settings and a regional velocity model.

The written guide includes installation instructions for Windows, macOS and Linux.

## 00:40–01:30 · Inspect the event files

**On screen** Open Iceland100/sac/S1_009900. Run `julia --project=. bin/sac_info.jl ../Iceland100/sac/S1_009900`.

**Narration**

Each earthquake has its own folder. The files inside are recordings of different station components. I am opening the SAC header reader from the DDCorr directory.

The channel name identifies the network, station and component. The reference time gives the UTC time used by the header. B tells us when the recording starts relative to that reference. O is the earthquake origin. In these files A and T0 are the P and S markers.

For this example the markers are predicted arrival times. They tell the correlator where to place its windows. The waveforms themselves are real recordings. Your own SAC files also need event coordinates, station coordinates and component orientation.

## 01:30–02:20 · Read the configuration

**On screen** Open Iceland100/DDCorr.toml and point to input, P, S and output settings.

**Narration**

The run TOML contains the settings for this dataset. The sac directory is relative to this file, so this configuration reads the folder beside it.

Here both phases use a two to fourteen hertz filter. The P window starts half a second before the marker and ends two seconds after it. The S window extends to three seconds after its marker. The maximum lag is half a second, and the sampled correlation peak must reach point seven.

The package has additional defaults in advanced.toml. A matching setting in this run file overrides the default. Setting enabled to false under S gives P-only processing. For a repeater study, you could also lengthen the P window to include more of the vertical waveform.

## 02:20–03:15 · Inspect and run

**On screen** Run the inspection command, show phase_readiness.csv, then the correlation command. Shorten the wait.

**Narration**

First I run the inspection. This checks the metadata, phase markers and available recording length. Ready means the file has the information and time coverage needed for that phase. The signal-to-noise and waveform comparisons happen during correlation.

Now I run DDCorr with two threads. The project option selects the DDCorr software environment. The final argument selects the settings for this dataset.

The terminal lists the stations and phases as they are processed. At the end it gives a new output folder and the path to report.html. That is where we look first.

## 03:15–04:30 · Read the waveform comparisons

**On screen** Open the newly calculated report, a P example and an S example. Scroll from waveforms to curves and component table.

**Narration**

The report shows one hundred events, two thousand four hundred and twelve P observations, and four thousand six hundred and twenty-five S observations. An observation is one event pair at one station and one phase.

This example compares two windows around their P markers. The upper traces show their initial alignment. The shifted traces show the alignment selected by correlation. The correlation curve shows how similarity changes with the trial lag. We want a clear peak with enough room inside the allowed lag range.

For S, DDCorr uses the available shared horizontal components. It averages their correlation curves and applies the threshold to that mean curve. Each contributing component also passes its signal-to-noise check. Expanding the component table lets us see whether the individual channels prefer the same lag.

A very high coefficient indicates similar waveforms. Inspect several stations and the original timing when judging repeaters or possible duplicate event cuts.

## 04:30–05:15 · Read the exports

**On screen** Show the correlation matrix, correlations.csv, dt.cc and event_id_map.csv.

**Narration**

The matrices show which event pairs have accepted measurements. Grey cells represent missing or rejected comparisons. The summary plots show the coefficient distribution, lag corrections and support across stations.

In correlations.csv we can inspect the coefficient, lag, differential time and channels. The dt.cc file groups measurements by event pair. Each row contains the station, travel-time difference, weight and phase.

The exported differential time includes the marker-minus-origin difference and the measured waveform correction. In this example the weight is the squared coefficient evaluated at the fitted lag.

The catalogue uses consecutive event IDs. The ID map keeps the connection to the original event folders.

## 05:15–06:00 · Prepare the relocation run

**On screen** Open my_run, showing inputs, config, sync.toml and DD.toml. Copy the four fresh correlation outputs.

**Narration**

I have made a run folder beside the software directories. It contains two TOMLs, an inputs folder and the velocity model.

I copy dt.cc, catalog.txt, stations.txt and event_id_map.csv from the correlation run into inputs. These files belong together. The code repositories stay in their own folders, and I can reuse them for another dataset.

The course supplies the same four files if you want to begin directly with relocation. For a different region, replace the Iceland velocity model and review the travel-time coverage and inversion settings.

Now I open a terminal in my_run.

## 06:00–06:55 · Run DDSync

**On screen** Run the native DDSync command. Open theta_Z7.DYSA_P.txt and std_theta_Z7.DYSA_P.txt.

**Narration**

This command calls the runner in the DDSync repository and passes sync.toml. The configuration names the observations, catalogue and output paths.

DDSync builds a separate graph for each station and phase. Events are nodes, and the measured differences are edges. It fits one relative timing value per event so the differences between those values explain the observed edges.

In this timing file, each row gives an event ID, its fitted time and its reference event. Events sharing a reference can be compared by subtracting their fitted values.

The standard-deviation file gives timing uncertainty in seconds. The quality companion records how that uncertainty was computed. An exact calculation has no Monte Carlo sampling diagnostic, so that diagnostic can be NaN while the timing uncertainty is finite.

## 06:55–07:55 · Run GraphSplit

**On screen** Open DD.toml, point to theta, stations and model, then run the native GraphSplit command.

**Narration**

GraphSplit reads the synchronized times, their uncertainties, the station coordinates and the starting catalogue. It also needs a velocity model to calculate travel times.

The project option selects the GraphSplit repository. DD.toml contains the choices for this run. The first calculation builds a travel-time table, and compatible later runs can reuse it.

GraphSplit first performs prelocation. It fits event-to-reference time differences across the network, adjusting positions and origin times. It then builds nearby event pairs and performs local double-difference relocation.

Nearby events recorded at the same station share much of their ray path. Comparing their arrival times can reduce common path errors and improve relative positions. The final result still depends on the network, measurements and model.

## 07:55–09:05 · Compare the three catalogues

**On screen** Open Catalogues.html. Load the new input, prelocation and local DD catalogues. Select common events and click an event.

**Narration**

The catalogue viewer opens with a completed reference example. I select the files from the run we just calculated and display them.

The map compares the input, prelocation and local DD solutions. There are also east–depth and north–depth sections. Selecting one earthquake follows that same event through all three stages.

The filtered catalogues contain sixty-five prelocations and fifty-seven local DD locations. Some events lack enough observations for a particular fit. To compare the movement of the same earthquakes, choose events present in every loaded catalogue.

Look at the relative structure and the size and direction of the changes. The table gives coordinate shifts. These shifts describe the differences between solutions. They are not estimates of location uncertainty.

## 09:05–09:50 · Change one setting

**On screen** Show DD_run2.toml with mutual=false and a separate output_dir. Show the GraphSplit command for that TOML.

**Narration**

To compare settings, I copy the TOML and give the new run a different output directory.

Here I change mutual from true to false. With mutual true, both earthquakes must choose one another among their nearest neighbours. With mutual false, a choice in either direction admits the pair. The minimum shared-observation requirement still applies.

The second run can reuse the same synchronized timings and travel-time table. I can then load its catalogue in the viewer and compare the result. Changing the dataset or the velocity model requires checking the other settings too.

## 09:50–10:15 · Continue with your data

**On screen** Open the ObsPy guide, then the links to settings and methods.

**Narration**

For your own data, the guide shows how to create event SAC files with ObsPy and how to inspect their headers. Begin with a manageable selection, verify the picks and windows, and read the correlation report before relocation.

The repository includes the full settings reference, explanations of the methods and links to the DDSync and GraphSplit papers and software. You can follow the same sequence with your own event archive.

## Data credits for the video description

Catalogue and Data Set S1: Ágústsdóttir, T., Winder, T., Woods, J., White, R. S., Greenfield, T., and Brandsdóttir, B. (2019). Intense seismicity during the 2014–2015 Bárðarbunga–Holuhraun rifting event, Iceland, reveals the nature of dike-induced earthquakes and caldera collapse mechanisms. Journal of Geophysical Research: Solid Earth, 124, 8331–8357. <https://doi.org/10.1029/2018JB016010>

Waveforms: University of Cambridge, Northern Volcanic Zone network (Z7, 2010–2015). <https://doi.org/10.7914/SN/Z7_2010>. Accessed through EarthScope/IRIS FDSN services.

The course uses 100 selected events and adds predicted P/S markers to the SAC cuts. Please retain these original data credits when sharing the video or example.

## Method references and support for the video description

DDSync: Heimisson, E. R., and Yu, Y. (2026). *DDSync: Graph-Based Denoising of Differential Travel-Time Observations with Applications to Pick Reconstruction and Path-Difference Tomography.* Seismological Research Letters. <https://doi.org/10.1785/0220260086>. Software: <https://github.com/eliasrh/DDSync>.

GraphSplit: Heimisson, E. R. (2026). *GraphSplit: Sparse Double-Difference Earthquake Relocation From Synchronized Differential-Time Graphs.* ESS Open Archive, preprint, version 1. <https://doi.org/10.22541/essoar.15009811/v1>. Software: <https://github.com/eliasrh/GraphSplit.jl>.

This course was developed with support from the São Paulo Research Foundation (FAPESP), Visiting Researcher grant **2026/04804-7**, which supports Elías Rafn Heimisson's stay at the Institute of Energy and Environment (IEE), University of São Paulo. Include this acknowledgment in the closing credits and video description; it does not require an additional spoken recording.
