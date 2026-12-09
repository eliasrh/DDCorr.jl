"""Check that the correlation and relocation examples share the same input files."""
from pathlib import Path
import tomllib

repo = Path(__file__).resolve().parents[1]
iceland = repo / "examples/download/iceland100"
relocation = repo / "examples/relocation/iceland100/inputs"
with (iceland / "DDCorr.toml").open("rb") as stream:
    assert tomllib.load(stream)["output"]["coefficient_lag"] == "fitted"
for name in ("dt.cc", "catalog.txt", "stations.txt", "event_id_map.csv"):
    assert (iceland / "reference" / name).read_bytes() == (relocation / name).read_bytes(), name
print("The correlation and relocation examples use identical measurements and IDs.")
