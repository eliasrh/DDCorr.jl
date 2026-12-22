# Relocate the correlated events

DDCorr supplies differential times. DDSync fits a consistent timing value for each event within a connected station/phase graph. GraphSplit combines these timing differences with a velocity model and station coordinates to adjust event locations and origin times.

**Example data credit:** the starting events are from **Ágústsdóttir et al. (2019), Data Set S1**, <https://doi.org/10.1029/2018JB016010>. The correlated waveforms are from the **University of Cambridge Northern Volcanic Zone network, Z7 (2010–2015)**, <https://doi.org/10.7914/SN/Z7_2010>, accessed through EarthScope/IRIS. Please cite both original sources even if you begin here with the supplied dt.cc. [Full references and preparation notes](DATA_SOURCES.md).

## Make a run folder

Reuse the **DDSync** and **GraphSplit.jl** repositories downloaded in [Start Here](START_HERE.md). Beside those software folders, create **`my_run`**. From **DDCorr.jl/examples/relocation/iceland100**, copy **sync.toml**, **DD.toml**, the **inputs** folder and the **config** folder into my_run.

```text
earthquake_course/
    DDCorr.jl/
    DDSync/
    GraphSplit.jl/
    Iceland100/
    my_run/
        sync.toml
        DD.toml
        inputs/
            dt.cc
            catalog.txt
            stations.txt
            event_id_map.csv
        config/
            vm.txt
```

The supplied inputs allow you to start here. To use your own completed DDCorr run with the default combined file, copy its four matching files into **`my_run/inputs`**, replacing the reference files. For separate files, see “Run DDSync one station and phase at a time” below. The model in config/vm.txt is specific to the Iceland example.

Open a terminal in **`my_run`**. Use your file manager's Open in Terminal, or type `cd ` and the path to my_run. Check with `pwd`. The commands below assume this layout.

## Fit the relative times with DDSync

Open **sync.toml**. Its input paths identify the measurements and catalogue. Its output paths put fitted times and uncertainties in **results/theta** and **results/thetastd**. The input weight is already r², so `base_mode = "cc"` reads it directly.

```sh
julia --threads=2 ../DDSync/DDSyncJulia/run_ddsync.jl sync.toml
```

The command calls DDSync's own runner. Its Julia implementation uses standard libraries. Relative paths in its TOML resolve from the terminal's current folder, which is why you opened the terminal in my_run.

When DDSync prints **Done**, open **`results/theta/theta_Z7.DYSA_P.txt`**. The columns are event ID, fitted time in seconds and reference event ID. For each connected component, the reference time is fixed at zero. Subtract two fitted times in the same component to obtain their synchronized difference. Separate components have separate references.

Open **`results/thetastd/std_theta_Z7.DYSA_P.txt`**. Column 2 gives the estimated timing standard deviation in seconds. Missing fitted times have missing uncertainties. The **`std_quality`** companion records the numerical method. `exact NaN` means that the inverse-diagonal calculation was direct, so no Monte Carlo sampling diagnostic was needed.

Open **`results/sync_metrics.txt`** to see retained measurements and residual scatter for each station and phase. The reference example keeps 6,736 of the original 7,037 observations. [DDSync guide](https://github.com/eliasrh/DDSync/blob/main/DDSyncJulia/README.md)

## Run DDSync one station and phase at a time

For this optional route, set `dtcc_layout = "station_phase"` or `"both"` under `[output]` in DDCorr's [advanced settings](../src/advanced.toml). Each group covers all accepted event pairs for one station and one phase. DDSync can solve a complete group while DDCorr works on the next one.

1. Copy `catalog.txt`, `stations.txt` and `event_id_map.csv` from the **correlation run** into `my_run/inputs`. All groups share these IDs. Leave the catalogue intact, including events absent from the group.
2. Wait for the group's final `dt.cc` to appear. Skip empty files. For example, copy `correlations/Z7.DYSA/P/dt.cc` into `my_run/inputs/Z7.DYSA/P/dt.cc`.
3. In `my_run`, copy `sync.toml` to `sync_DYSA_P.toml`. Replace its `[io]` section with the following. Keep the other sections, including `write_dt_sync = false` for this GraphSplit workflow.

```toml
[io]
infile_dt = "inputs/Z7.DYSA/P/dt.cc"
catalog_file = "inputs/catalog.txt"
tmpdir = "results/Z7.DYSA/P/tmp"
thetadir = "results/Z7.DYSA/P/theta"
thetastd_dir = "results/Z7.DYSA/P/thetastd"
metrics_file = "results/Z7.DYSA/P/sync_metrics.txt"
```

Run the new settings file from `my_run`.

```sh
julia --threads=2 ../DDSync/DDSyncJulia/run_ddsync.jl sync_DYSA_P.toml
```

Repeat for each nonempty group with its own input file, temporary directory and results paths. Check that DDCorr reports `status = "complete"` in `run_info.toml` and that each DDSync run succeeded. Before running GraphSplit, collect the groups' theta files into one clean `results/theta` directory and their uncertainty files into `results/thetastd`. Keep the station and phase in each filename. Keep each group's metrics separately.

Use each measurement once. If you select `"both"`, choose either the combined file or the group files for a given relocation. Simply concatenating group files repeats event-pair headers. Use DDCorr's combined export when you need a single file ordered by event pair.

## Locate with GraphSplit

Open **DD.toml**. Its theta and thetastd paths point to DDSync's outputs. It also identifies the initial catalogue, station file, velocity model and travel-time table.

```sh
julia --project=../GraphSplit.jl --threads=2 ../GraphSplit.jl/run_graphsplit.jl DD.toml
```

`--project=../GraphSplit.jl` selects the Project.toml in that repository. DD.toml provides this study's data and inversion settings. GraphSplit resolves these paths relative to DD.toml. The first run builds a travel-time table. Subsequent compatible runs reuse it.

GraphSplit performs two fits.

1. **Prelocation** fits each event's time differences relative to its DDSync reference earthquakes across stations and phases. It adjusts both position and origin time.
2. **Local DD** selects nearby events using the prelocated positions, then fits their synchronized pair differences. It adjusts both position and origin time again.

The example produces **65 prelocations** and **57 local DD locations** in the filtered catalogues. Each stage requires enough usable observations. **`catalog_dd_graphmeta.csv`** explains participation in the local DD graph. [GraphSplit manual](https://github.com/eliasrh/GraphSplit.jl/blob/main/docs/MANUAL.md)

## Inspect the catalogues

Open **DDCorr.jl/tools/Catalogues.html** in your browser. It initially displays the completed reference calculation. Expand **Open files from a different run** and select these three files from my_run, then click **Display selected files**.

| Viewer label | Your file |
| --- | --- |
| Input | inputs/catalog.txt |
| Prelocation | `results/graphsplit_output/catalog_preloc_filt.txt` |
| Local DD | `results/graphsplit_output/catalog_dd_filt.txt` |

Choose **Present in every loaded catalogue** to compare identical events. Click an earthquake to follow its three positions in the map and the east–depth and north–depth views. The table below gives its coordinate changes. Relative sharpening is one diagnostic. Network coverage, residuals, model choice and sensitivity to settings are also needed to assess the locations.

The viewer is a standalone MIT-licensed HTML file. It runs locally and accepts other compatible catalogues. **Save all three plots as SVG** exports the current view.

## Change a setting or study

For a GraphSplit comparison using the same DDSync results, copy **DD.toml** to **`DD_run2.toml`**. Change `output_dir` under `[io]` to **`results/graphsplit_run2`**, then adjust the parameter you want to compare. Run the same GraphSplit command with DD_run2.toml.

For example, `mutual = true` requires both events to select one another among their nearest neighbours. With `mutual = false`, either selection admits the pair. Both retain the minimum shared-observation requirement.

For a new DDSync run, give `tmpdir`, `thetadir`, `thetastd_dir` and `metrics_file` separate paths in its TOML and point GraphSplit to those times. A new dataset needs its matching catalogue, observations and stations. A new region also needs an appropriate velocity model and lookup extent. You can keep the software in the same folders.

The [methods guide](METHODS.md) explains graph connectivity, references, prelocation and DD. The [example provenance](../examples/relocation/iceland100/SOURCES.txt) records the data and model used here.
