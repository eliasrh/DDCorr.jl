"""Write the Saturday sensitivity table and summary from two completed GraphSplit runs."""
import argparse
import csv
import json
import math
from pathlib import Path
from statistics import median, quantiles
import tomllib


def read_run(folder):
    def ids(catalogue):
        return {int(row.split()[-1]) for row in (folder / catalogue).read_text().splitlines()
                if row.strip() and not row.startswith("#")}

    pre = ids("catalog_preloc_filt.txt")
    dd = ids("catalog_dd_filt.txt")
    shifts = {}
    for line in (folder / "catalog_dd_dxdydzt0.txt").read_text().splitlines():
        if line.strip() and not line.startswith("#"):
            east, north, depth, origin, event = line.split()
            shifts[int(event)] = tuple(map(float, (east, north, depth, origin)))
    with (folder / "catalog_dd_graphmeta.csv").open() as stream:
        pairs = sum(int(row["dd_pair_degree"]) for row in csv.DictReader(stream)) // 2
    with (folder / "run_summary.toml").open("rb") as stream:
        run = tomllib.load(stream)
    local, first = run["relocation"], run["prelocation"]
    summary = {
        "prelocation_events": len(pre), "dd_events": len(dd), "both_stages": len(pre & dd),
        "dd_only": sorted(dd - pre), "geometry_edges": local["graph_edges"],
        "geometry_components": local["graph_components"], "used_pairs": pairs,
        "dd_observations": local["observations"], "dd_rms_ms": 1000 * local["final_robust_rms_s"],
        "dd_outer_iters": local["iterations"], "preloc_rms_ms": 1000 * first["final_robust_rms_s"],
        "preloc_iters": first["iterations"],
    }
    return dd, shifts, summary


def distances(values):
    return {"median": median(values), "p90": quantiles(values, n=10, method="inclusive")[8],
            "maximum": max(values)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("mutual_true", "mutual_false", "output"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    same_pre = ((args.mutual_true / "catalog_preloc_filt.txt").read_bytes()
                == (args.mutual_false / "catalog_preloc_filt.txt").read_bytes())
    if not same_pre:
        parser.error("The two runs need identical prelocations to isolate the effect of mutual.")
    first, xyz1, summary1 = read_run(args.mutual_true)
    second, xyz2, summary2 = read_run(args.mutual_false)
    common = sorted(first & second)
    if len(common) < 2:
        parser.error("At least two common DD locations are needed for the distance statistics.")
    rows = []
    for event in common:
        x, y, z, t = (b - a for a, b in zip(xyz1[event], xyz2[event]))
        rows.append((event, x, y, z, t, math.hypot(x, y, z)))
    args.output.mkdir(parents=True, exist_ok=True)
    with (args.output / "sensitivity_common.csv").open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(("event_id", "delta_east_m", "delta_north_m", "delta_depth_m",
                         "delta_origin_s", "delta_3d_m"))
        for event, *offsets in rows:
            writer.writerow([event, *(f"{v:.6f}" for v in offsets)])
    summary = {
        "mutual": summary1, "either": summary2, "common_dd_ids": len(common),
        "additional_ids": sorted(second - first), "lost_ids": sorted(first - second),
        "horizontal_difference_m": distances([math.hypot(r[1], r[2]) for r in rows]),
        "abs_depth_difference_m": distances([abs(r[3]) for r in rows]),
        "spatial_difference_m": distances([r[5] for r in rows]), "preloc_files_identical": same_pre,
    }
    (args.output / "sensitivity.json").write_text(json.dumps(summary, indent=2) + "\n")


if __name__ == "__main__":
    main()
