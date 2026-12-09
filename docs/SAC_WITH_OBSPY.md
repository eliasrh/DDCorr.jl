# Prepare event SAC files with ObsPy

A MiniSEED file supplies waveform samples and recording times. DDCorr additionally needs the earthquake origin and coordinates, station coordinates, component orientation and phase markers. These usually come from an event catalogue, station metadata and a pick file.

## Install ObsPy

From inside DDCorr.jl, create a Python environment and install the listed packages. Use the commands for your system.

**Windows PowerShell**

```powershell
py -3 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements-download.txt
.\.venv\Scripts\python.exe -c "import obspy; print(obspy.__version__)"
```

**macOS or Linux**

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements-download.txt
.venv/bin/python -c "import obspy; print(obspy.__version__)"
```

Use that environment's Python for the examples below. On Windows substitute `.\.venv\Scripts\python.exe` for `.venv/bin/python`.

## Download a small real example

The repository includes event coordinates and station lists for Bárðarbunga. This command fetches five events at three stations and creates their SAC cuts.

```sh
.venv/bin/python scripts/download_example.py
```

The output is **work/iceland_small/sac/EVENT_ID/*.sac**. The downloader records its sources and missing channels in **manifest.json** and reuses verified exact requests from **`work/download_cache`**. Change the event count, station count, output folder and download budget with `--help`.

This example computes approximate P and S window centres using constant velocities. KA and KT0 label them **`P_pred`** and **`S_pred`**. To inspect one result, run

```sh
julia --project=. bin/sac_info.jl work/iceland_small/sac
```

For repeatable timing comparisons through the entire course, use the supplied Iceland100 archive. New FDSN requests can have different availability from the original download.

The supplied downloader makes public HTTP requests. EarthScope is moving to authenticated access: if a request returns 401 or 403, follow its [current access instructions](https://docs.earthscope.org/user-limits/) to retrieve MiniSEED and StationXML, then use the local-file conversion described below. Iceland100 can be used offline.

## Supply measured picks for your own dataset

Create **events.csv** with these columns. Depth is kilometres below the reference surface used by your catalogue.

```csv
event_id,origin_utc,latitude,longitude,depth_km
event001,2024-01-01T12:00:00Z,-19.4,-44.2,5.0
```

Create **picks.csv** containing UTC arrivals and the source of each pick.

```csv
event_id,network,station,location,phase,arrival_utc,provenance
event001,BL,EXAMPLE,,P,2024-01-01T12:00:08Z,manual
event001,BL,EXAMPLE,,S,2024-01-01T12:00:14Z,manual
```

These rows illustrate the format. Replace them with your event, station and pick information. Check the exact column names with `scripts/download_sac.py --help` and the [input manual](INPUTS_OUTPUTS.md).

For a chosen network and station list, run the downloader. Replace the example network and station with those in your tables.

```sh
.venv/bin/python scripts/download_sac.py --events events.csv --network BL --stations EXAMPLE --channels "HH?" --location=-- --pick-mode observed --picks picks.csv --output work/my_events
```

Its help lists the waveform service, time margins, channels, memory/download limits and cache options. The script writes A and T0 relative to each SAC reference time and carries the event and station metadata into every component.

Already have MiniSEED and StationXML? Supply `--waveform-dir PATH --stationxml PATH` along with the event and pick tables. The same conversion code uses the local recordings. Missing P picks are reported because the default noise estimate uses a window before P.

## What the SAC-writing step does

This short example shows the core operations for one already-cut ObsPy Trace. In an actual study, take the numbers and times from your catalogue, pick file and time-matched StationXML. `trace` is one evenly sampled component with complete data over the required cut.

```python
from pathlib import Path
from obspy import UTCDateTime, read, read_inventory
from obspy.io.sac import SACTrace

trace = read("event.mseed")[0]
metadata = read_inventory("stations.xml")
selected = metadata.select(network=trace.stats.network, station=trace.stats.station,
                           location=trace.stats.location, channel=trace.stats.channel,
                           time=trace.stats.starttime)
channel = selected[0][0][0]
origin = UTCDateTime("2024-01-01T12:00:00Z")
p_arrival = UTCDateTime("2024-01-01T12:00:08Z")
s_arrival = UTCDateTime("2024-01-01T12:00:14Z")

sac = SACTrace.from_obspy_trace(trace, keep_sac_header=False)
reference = sac.reftime
sac.o = origin - reference
sac.a = p_arrival - reference
sac.ka = "P_obs"
sac.t0 = s_arrival - reference
sac.kt0 = "S_obs"
sac.evla, sac.evlo, sac.evdp = -19.4, -44.2, 5.0
sac.stla, sac.stlo, sac.stel = channel.latitude, channel.longitude, channel.elevation
sac.cmpaz = channel.azimuth
sac.cmpinc = channel.dip + 90.0
sac.knetwk = trace.stats.network
sac.kstnm = trace.stats.station
sac.khole = trace.stats.location
sac.kcmpnm = trace.stats.channel
sac.kevnm = "event001"

folder = Path("my_data/sac/event001")
folder.mkdir(parents=True, exist_ok=True)
sac.write(str(folder / (trace.id + ".sac")), byteorder="little")
```

The conversion retains the recording start time through the SAC reference and B header. Every arrival offset uses that same reference. CMPINC is measured from vertical, whereas StationXML dip is measured from horizontal. A vertical upward channel has dip −90° and CMPINC 0°.

If S is unavailable, leave T0 undefined. If only P is needed, set `[S] enabled = false` in DDCorr. Missing header values use SAC's undefined convention. A value of zero is a defined time.

Finish by inspecting the new files with **`sac_info.jl`**, then run DDCorr with **--inspect**. Correct the stated metadata or recording-coverage problems before interpreting correlations.

[ObsPy SAC conversion documentation](https://docs.obspy.org/packages/autogen/obspy.io.sac.sactrace.SACTrace.from_obspy_trace.html) · [SAC file format](https://ds.iris.edu/files/sac-manual/manual/file_format.html)
