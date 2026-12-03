# Saturday lab · From differential times to earthquake locations

On Saturday you will run two Julia programs on measurements from 100 Icelandic earthquakes. **DDSync** fits a consistent set of relative times to the waveform measurements. **GraphSplit** uses those times, the station positions and a velocity model to relocate the earthquakes. The workshop supplies the differential times in `inputs/dt.cc`. You need Julia to run the programs and a browser to view the results.

Before the workshop, complete the required laptop check for both days. [Laptop check for Friday and Saturday](https://github.com/eliasrh/DDCorr.jl/blob/main/docs/START_HERE.md#before-class)

## Open the workshop folder

Extract the download into a folder where you can save files. On Windows choose **Extract All**, on a Mac double-click the ZIP, and on Linux choose **Extract Here**. From the full DDCorr GitHub download, open `teaching/saturday`. From the separate Saturday ZIP, open `Saturday`. In either case you should see `START_HERE.html`, `Catalogues.html`, `sync.toml` and `DD.toml` together. Keep this guide open while you work. [Saturday slides](Saturday_DDSync_GraphSplit.pptx)

| Open this file or folder | What it contains |
|---|---|
| **inputs** | Friday’s differential times in **dt.cc**, starting earthquake origins and locations in **catalog.txt**, station coordinates in **stations.txt**, and the original event names in `event_id_map.csv`. |
| [sync.toml](sync.toml) | The settings DDSync reads. Its **[io]** section names the input measurements, catalogue and output folders. |
| [DD.toml](DD.toml) | The settings GraphSplit reads. They point to the same event catalogue, the stations, DDSync’s fitted times and the velocity model **config/vm.txt**. |
| **software** | Copies of the Julia code from the DDSync and GraphSplit repositories. |
| **reference** | A completed Iceland run. You can already open its results in the [catalogue viewer](Catalogues.html). |

## The DDSync and GraphSplit repositories

Each command in this lab calls the Julia script from the corresponding project. The workshop folder already contains both scripts and their source files, so the lab also works offline.

| Project on GitHub | Script inside that repository | Settings file for the Iceland run |
|---|---|---|
| [DDSync](https://github.com/eliasrh/DDSync) | `DDSyncJulia/run_ddsync.jl` | `sync.toml` |
| [GraphSplit.jl](https://github.com/eliasrh/GraphSplit.jl) | `run_graphsplit.jl` | `DD.toml` |

**Starting a new run directly from GitHub**

1. Make a run folder containing `inputs`, `config/vm.txt`, `sync.toml` and `DD.toml`. Create an empty `software` folder inside it.
2. Download and extract the two project ZIPs. These are the revisions used for the Iceland example. [DDSync source ZIP](https://github.com/eliasrh/DDSync/archive/3c38abb490d69c91f6fd90d7f6f445c2ffb98840.zip) · [GraphSplit source ZIP](https://github.com/eliasrh/GraphSplit.jl/archive/541f518d89bc0a2d650c7a3d0aa16485e2a6a101.zip)
3. Move each extracted project folder into `software`. Name the first one `DDSync` and the second `GraphSplit.jl`. Check that `software/DDSync/DDSyncJulia/run_ddsync.jl` and `software/GraphSplit.jl/run_graphsplit.jl` both exist. The two commands below now work from your new run folder.

## Open a terminal here

Run both commands from the folder containing `sync.toml` and `DD.toml`. DDSync resolves relative data paths from the terminal’s current folder. GraphSplit resolves paths in `DD.toml` from the folder containing that file. If you keep the repositories elsewhere, use the path to your copy of each Julia script.

- **Windows.** Open this folder in File Explorer. Click the address bar, type `powershell` and press **Enter**.
- **macOS.** Open Terminal. Type `cd` followed by a space, drag this folder from Finder into the terminal, and press **Return**.
- **Linux.** Right-click inside this folder and choose **Open in Terminal**, or use `cd` in a terminal.

Run `julia --version`. The workshop uses Julia 1.12.3. If your computer does not recognise the command, install Julia and reopen the terminal. [Julia downloads](https://julialang.org/downloads/)

## Before lunch · Fit the times with DDSync

Open `inputs/dt.cc` in a text editor. A line beginning with **#** gives two event IDs. Each following row gives a station, the first event’s travel time minus the second’s in seconds, its weight and the phase. In `sync.toml` find `infile_dt = "inputs/dt.cc"`. Start DDSync by passing that settings file to its Julia script.

```sh
julia --threads=2 software/DDSync/DDSyncJulia/run_ddsync.jl sync.toml
```

DDSync processes each station and phase separately. When it prints **Done.**, open `results/theta/theta_Z7.DYSA_P.txt`. Its three columns are the event ID, its fitted timing offset in seconds, and the reference event ID. For P waves at DYSA, events 5 and 6 use reference 25. Their offsets are about −0.01609 s and −0.04295 s. Subtracting the second from the first gives +0.02686 s for event 5 minus event 6.

**results/thetastd** contains the timing uncertainties and link counts. **results/sync_metrics.txt** summarises the fit for each station and phase. GraphSplit reads both **theta** and **thetastd**. If Julia cannot find a script or an input file, check that the terminal is in the folder containing the two TOMLs and **inputs**.

The DDSync repository documents the settings, the input format and the columns in each timing file. [DDSync Julia guide](https://github.com/eliasrh/DDSync/blob/3c38abb490d69c91f6fd90d7f6f445c2ffb98840/DDSyncJulia/README.md)

## After lunch · Relocate with GraphSplit

Open `DD.toml`. Under `[io]`, `theta_dir` and `thetastd_dir` point to the two folders DDSync just wrote. Under `[travel_time]`, `velocity_model_file` names the model. Leave these settings as supplied for the Iceland example. Start GraphSplit in the same terminal by passing it `DD.toml`.

```sh
julia --threads=2 software/GraphSplit.jl/run_graphsplit.jl DD.toml
```

GraphSplit builds or reads the travel-time lookup table and runs two location fits. Both fits adjust earthquake positions and origin times.

1. **Prelocation.** At each station and phase, compare an event with the reference earthquake for its DDSync group. Fit those time differences across the network to get the first relocated catalogue.
2. **Local double difference (DD).** Use the prelocated positions to find nearby earthquakes. Fit the timing differences between nearby pairs that share enough station and phase measurements. The result is a second catalogue with refined relative locations.

When the terminal prints **GraphSplit complete**, open **results → graphsplit_output**. The two files ending in **_filt.txt** contain the events that contributed to their respective fits. The supplied baseline has 65 events in the prelocation file and 57 in the local DD file. To inspect an event present in only one file, find its ID in `catalog_dd_graphmeta.csv`.

The GraphSplit repository includes a worked run and explains how to set up a new region. [GraphSplit manual](https://github.com/eliasrh/GraphSplit.jl/blob/541f518d89bc0a2d650c7a3d0aa16485e2a6a101/docs/MANUAL.md)

If you already ran these two commands during the required laptop check, you can open the resulting catalogues now. To repeat the complete calculation during class, rename the existing `results` folder to an unused name before running DDSync and GraphSplit again. To compare GraphSplit settings using the same DDSync output, follow the clinic example below.

## Open your results on the map

Double-click [Catalogues.html](Catalogues.html). It opens with the completed Iceland reference run. To see the run you just calculated, expand **Open files from a different run**, choose these files, then click **Display selected files**.

| Viewer label | File to select from your Saturday folder |
|---|---|
| Input | `inputs/catalog.txt` |
| Prelocation | `results/graphsplit_output/catalog_preloc_filt.txt` |
| Local DD | `results/graphsplit_output/catalog_dd_filt.txt` |

Under **Events**, choose **Present in every loaded catalogue** to compare the same IDs at all three stages. Select an earthquake in the map, the east–west depth section or the north–south depth section to follow its locations in all three views. Return to **slide 27** with the viewer open.

## Open clinic · 16:00–18:00

**Use a Friday run or your own sequence.** Extract a fresh Saturday folder for the new dataset. Put the matching **dt.cc**, **catalog.txt**, **stations.txt** and `event_id_map.csv` from one DDCorr run into its **inputs** folder. For another region, supply the appropriate **config/vm.txt** and check the distance and depth limits in **DD.toml**. Open a terminal in this new folder and run the two commands above. A catalogue, station list and measurement file must use matching IDs and station names. The ID map lets you trace the results back to your original names. [GraphSplit file formats](software/GraphSplit.jl/docs/FILE_FORMATS.md)

**Compare mutual = true and mutual = false.** In the Iceland folder, copy **DD.toml** to `DD_mutual_false.toml`. In the copy, set `mutual = false` under **[graph]**. Under **[io]**, set `output_dir = "results/graphsplit_mutual_false"` so that you can compare both runs. The two runs use the same DDSync results and travel-time table. Run GraphSplit with the new settings.

```sh
julia --threads=2 software/GraphSplit.jl/run_graphsplit.jl DD_mutual_false.toml
```

With `neighbors = 20` and `mutual = true`, each earthquake must be among the other’s 20 nearest. With `mutual = false`, at least one must be among the other’s 20 nearest. Both runs require at least six shared station–phase timings per pair. Open the two filtered catalogues from `results/graphsplit_mutual_false` to see the effect.

The supplied results use the four files from Friday’s Iceland100 run. Its 7,037 P and S measurements carry the squared correlation coefficient measured at the fitted lag. Running the lab from the supplied files reproduces the catalogue shown in the viewer. [Sources and data notes](SOURCES.txt)
