# Event waveforms to earthquake relocation

This walkthrough takes you through event SAC files, DDCorr correlations, DDSync timing estimates and GraphSplit locations. Work through each step at your own pace. The linked report and catalogue viewer let you inspect a completed example before running anything.

Our example contains 100 Bárðarbunga earthquakes from 23 August 2014, with real recordings at eleven stations. It is a small demonstration of the workflow. Its P and S markers were predicted using constant speeds of 6.0 and 3.5 km/s. These markers centre the windows. The starting catalogue and waveforms are credited in the [data notes](../examples/relocation/iceland100/SOURCES.txt). For your own application, choose suitable picks and processing parameters and inspect the resulting measurements.

**Data credit.** The starting catalogue is a subset of **Ágústsdóttir et al. (2019), Data Set S1**, *Journal of Geophysical Research: Solid Earth*, 124, 8331–8357: <https://doi.org/10.1029/2018JB016010>. The waveforms come from the **University of Cambridge Northern Volcanic Zone network (Z7, 2010–2015)**, accessed through EarthScope/IRIS: <https://doi.org/10.7914/SN/Z7_2010>. Please cite both sources when using these data. The [full reference and processing notes](DATA_SOURCES.md) explain how the teaching subset was prepared.

## 1. Install and arrange the folders

Use **Julia 1.10 or later within the 1.x series**. If you already have a working installation, keep it. This walkthrough was tested with Julia 1.12.3; **that exact version is not required**. If you need to install Julia, use the [Julia downloads page](https://julialang.org/downloads/). Open a new terminal after installation and type `julia --version` to check your version.

Download the [DDCorr main ZIP](https://github.com/eliasrh/DDCorr.jl/archive/refs/heads/main.zip). Extract it and rename the resulting folder to **DDCorr.jl**. On Windows use **Extract All**. On macOS double-click the ZIP. On Linux use your archive manager. Work with the extracted folder.

Download [Iceland100.zip](https://github.com/eliasrh/DDCorr.jl/releases/download/usp-workshop-2026.12/Iceland100.zip) and extract it beside DDCorr.jl. The extracted Iceland100 folder must directly contain **sac** and **DDCorr.toml**.

The ZIP includes **README.txt** and **DATA_SOURCES.txt** with the original catalogue-paper and waveform-network citations. Keep these credit files with the data when sharing the example. The source paper is <https://doi.org/10.1029/2018JB016010> and the network DOI is <https://doi.org/10.7914/SN/Z7_2010>.

Download the two relocation programs from their own repositories. The linked revisions reproduce this example. Extract and rename them **DDSync** and **GraphSplit.jl**, alongside DDCorr.jl. You can use the same software folders for subsequent datasets.

- [DDSync source ZIP](https://github.com/eliasrh/DDSync/archive/e457a89ba5f41bce092c7edf2823af61bf39ff57.zip) and [repository](https://github.com/eliasrh/DDSync).
- [GraphSplit source ZIP](https://github.com/eliasrh/GraphSplit.jl/archive/541f518d89bc0a2d650c7a3d0aa16485e2a6a101.zip) and [repository](https://github.com/eliasrh/GraphSplit.jl).

Your folders should look like this.

```text
earthquake_course/
    DDCorr.jl/
        Project.toml
        bin/
        docs/
    DDSync/
        DDSyncJulia/run_ddsync.jl
    GraphSplit.jl/
        Project.toml
        run_graphsplit.jl
    Iceland100/
        DDCorr.toml
        sac/
            S1_009900/
            S1_009901/
            ...
```

Open a terminal **inside DDCorr.jl**. On Windows open that folder in File Explorer, type `powershell` in its address bar and press Enter. On macOS open Terminal, type `cd ` with a space, drag the DDCorr.jl folder into the terminal and press Return. On Linux choose **Open in Terminal** in the file manager. Typing `pwd` shows your current folder.

Run these commands one at a time.

```sh
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. -e 'using DDCorr; println("DDCorr is ready")'
```

The first command installs Julia packages and can take several minutes. Later runs reuse them. `--project=.` selects the Project.toml in your current DDCorr.jl folder. The second command should print **DDCorr is ready**.

Python 3.11 or later is needed for the data-preparation examples. Use `python3 --version` on macOS/Linux or `py -3 --version` on Windows. The included Iceland SAC files can be processed directly with Julia. The [ObsPy guide](SAC_WITH_OBSPY.md) includes the separate Python installation step.

## 2. Inspect a SAC event

Open **Iceland100 → sac → S1_009900** in your file manager. Each file is one station component for that event. Event folder names can also be descriptive IDs. DDCorr assigns consecutive numerical IDs and writes their correspondence to `event_id_map.csv`.

From the terminal inside DDCorr.jl, run the header reader on event 1.

```sh
julia --project=. bin/sac_info.jl ../Iceland100/sac/S1_009900
```

A directory selects its first SAC file. You can pass the full path to another file to inspect it.

Read the printed station/channel, reference UTC time, **B**, **O**, **A**, **T0**, **CMPINC** and **CMPAZ**. B is the recording start relative to the SAC reference time. O is the origin offset. A and T0 are the P and S markers used by this example. The strings KA and KT0 describe them. A marker's absolute UTC time is the reference time plus its offset.

SAC contains waveform samples and header metadata. DDCorr needs event origin and coordinates, station coordinates, channel identification and the selected phase markers. Missing picks are recorded. The [ObsPy guide](SAC_WITH_OBSPY.md) shows how to supply those fields from waveforms, event information and station metadata.

## 3. Check the run TOML

Open **Iceland100/DDCorr.toml** in a plain-text editor. Times are seconds and filter frequencies are Hz. This file sets `sac_dir = "sac"`, so its input is the sac folder beside it. DDCorr resolves data paths relative to this TOML.

For this run, both P and S use 2–14 Hz. P compares −0.5 to +2 s around its marker. S compares −0.5 to +3 s. The lag search allows a correction of ±0.5 s. A sampled correlation peak must reach 0.70 and satisfy the other quality checks.

The run TOML overrides the processing defaults in **DDCorr.jl/src/advanced.toml**. For example, adding `filter_order = 3` under the existing `[P]` heading changes P filtering for that run. Each output includes `effective_config.toml`, with every resolved setting. If an older run TOML points to a separate file under `[advanced]`, follow the [migration steps](INPUTS_OUTPUTS.md) before starting.

To process only P, add this to the existing S table.

```toml
[S]
enabled = false
```

Use `[P] enabled = false` for S-only processing. S still uses the configured P marker for its pre-P noise window. To correlate a longer vertical waveform for repeater analysis, disable S and lengthen `[P] window_s`, for example to `[-0.5, 20.0]`. A long-window lag aligns whichever waveform features dominate that window. These measurements should be interpreted as waveform similarity and alignment when the window includes several phases.

Run a header and window inspection.

```sh
julia --project=. bin/ddcorr.jl ../Iceland100/DDCorr.toml --inspect
```

Open `phase_readiness.csv` in the printed inspection folder. **ready** means the required markers and time coverage are present. Correlation and signal-to-noise checks happen in the next step. A disabled phase contributes no readiness rows.

Check `catalog.txt`, `stations.txt` and `event_id_map.csv` now. Inspection stops before waveform processing, so there is no `dt.cc`. The correlation run writes its own copies of these three files after checking the headers.

## 4. Calculate the correlations

Run from the same DDCorr.jl terminal.

```sh
julia --project=. --threads=2 bin/ddcorr.jl ../Iceland100/DDCorr.toml
```

The terminal prints one station and phase at a time, followed by the output directory. In **Iceland100/results**, open that exact `correlate_...` folder and double-click **report.html**. Each run has its own timestamped directory.

The supplied settings give **100 events, 2,412 P observations and 4,625 S observations**. An observation is one event pair measured at one station for one phase. If your counts differ, compare `effective_config.toml`, `input_issues.csv`, `phase_readiness.csv` and `preprocessing_issues.csv` with the recorded settings and input coverage.

You can also open the [completed Iceland report](../examples/download/iceland100/reference/report.html) included with the code.

## 5. Read the report and the exported files

Start with the station/phase matrices. Each cell represents an event pair. Grey means a missing or rejected measurement. Open one P waveform example. Compare the pick-aligned traces, the shifted traces and the correlation function. The peak selects the time correction. A positive lag means the matching feature in event j lies later within its pick-centred window.

Open an S example and expand its component table. DDCorr averages the correlation curves of the shared horizontal components and applies the threshold to that mean curve. Each component must pass its signal-to-noise checks. The component table shows whether their preferred lags agree.

Read the summary plots. The coefficient distribution shows similarity. The lag distribution shows corrections to the starting markers. Station counts show coverage. Graph degree counts how many distinct events connect to each event. An isolated event has no accepted pair. The [report guide](REPORT_GUIDE.txt) explains the additional figures and gives specific Iceland examples, including events 85/86.

Open **correlations.csv**. It contains signed coefficient, lag, differential time, signal-to-noise and channel details. **dt.cc** is the relocation export. A row has a station, travel-time difference, weight and phase.

```text
# 85 86 0.0
Z7.FLUR      0.4612 0.995830 S
```

Here the weight is the squared coefficient at the fitted lag. The differential time combines the pick-minus-origin difference with the measured waveform correction. The [methods guide](METHODS.md) explains the sign and equations.

Keep **dt.cc**, **catalog.txt**, **stations.txt** and **`event_id_map.csv`** from the same correlation run together. This walkthrough uses the default combined file. For a larger archive you can [write each station and phase separately and reduce memory use](INPUTS_OUTPUTS.md).

## 6. Run DDSync and GraphSplit

Continue to the [relocation walkthrough](RELOCATION.md). It shows exactly how to copy the four files into a run folder and launch each program from its own repository. You can also use the supplied differential times to begin at that stage.

## 7. Use your own event files

Create a separate dataset folder with one subfolder per event under **sac**, and a copy of DDCorr.toml beside sac. Set its input path, pick slots, event-depth unit, filters and windows. Inspect several SAC files with `bin/sac_info.jl`, then run the inspection command before correlation.

For recording components called 1, 2 and 3, populate CMPINC correctly. DDCorr uses the inclination to select vertical traces for P and horizontal traces for S. At a shared station, both events need matching channel IDs and compatible orientations.

Your traces need recorded data beyond the comparison windows for filtering and the lag search. The default pre-P noise window is −8 to −2 s, with another 5 s of filter padding. See [all settings and input requirements](INPUTS_OUTPUTS.md).

For every new study, use its own configuration and output paths. Reuse the installed DDCorr, DDSync and GraphSplit folders.
