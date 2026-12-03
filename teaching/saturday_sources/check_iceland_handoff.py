"""Check the Friday-to-Saturday files distributed to workshop participants."""
from pathlib import Path
import tomllib

repo = Path(__file__).resolve().parents[2]
iceland = repo / "examples/download/iceland100"
saturday = repo / "teaching/saturday/inputs"
with (iceland / "DDCorr.toml").open("rb") as stream:
    if tomllib.load(stream)["output"]["coefficient_lag"] != "fitted":
        raise SystemExit("The Iceland100 example requires fitted-lag weights.")
for name in ("dt.cc", "catalog.txt", "stations.txt", "event_id_map.csv"):
    if (iceland / "reference" / name).read_bytes() != (saturday / name).read_bytes():
        raise SystemExit(f"Saturday's inputs/{name} differs from Friday's Iceland100 reference/{name}.")
print("Saturday's four input files match Friday's fitted-lag Iceland100 example.")
