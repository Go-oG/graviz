"""Build isolated Release apps, run measurements serially and retain raw samples."""
import argparse
import csv
import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
PACKAGE = HERE.parent
WORKSPACE = PACKAGE.parent.parent


def run(*args, cwd):
    subprocess.run(args, check=True, cwd=cwd)


def prepare(root, revision):
    app = root / "app"
    run("flutter", "create", "--no-pub", "--platforms=macos", "--project-name", "tree_perf", app, cwd=root)
    shutil.copyfile(WORKSPACE / "pubspec.lock", app / "pubspec.lock")
    for package in ["graviz", "graviz_op", "graviz_scale", "current", "before"]:
        dest = root / package
        dest.mkdir()
        if package == "before":
            archive = subprocess.check_output(["git", "archive", revision, "--", "lib", "pubspec.yaml"], cwd=PACKAGE)
            subprocess.run(["tar", "-xf", "-"], input=archive, cwd=dest, check=True)
        else:
            source = PACKAGE if package == "current" else PACKAGE.parent / package
            shutil.copytree(source / "lib", dest / "lib")
            shutil.copyfile(source / "pubspec.yaml", dest / "pubspec.yaml")
        spec = dest / "pubspec.yaml"
        spec.write_text(spec.read_text().replace("resolution: workspace\n", ""))
    return app


def build(app, version):
    # Match the workspace lock file and its equatable override.
    (app / "pubspec.yaml").write_text(f"""name: tree_perf
publish_to: none
environment:
  sdk: '>=3.11.0 <4.0.0'
dependencies:
  flutter:
    sdk: flutter
  graviz:
    path: ../graviz
  graviz_tree:
    path: ../{version}
dependency_overrides:
  graviz_scale:
    path: ../graviz_scale
  graviz_op:
    path: ../graviz_op
  graviz:
    path: ../graviz
  equatable: 2.1.0
""")
    entry = "tree_benchmark.dart" if version == "before" else "visible_entry.dart"
    shutil.copyfile(HERE / "tree_benchmark.dart", app / "lib/tree_benchmark.dart")
    shutil.copyfile(HERE / entry, app / "lib/main.dart")
    run("flutter", "pub", "get", "--offline", cwd=app)
    run("flutter", "build", "macos", "--release", "--no-pub", cwd=app)
    bundle = app.parent / "bin" / version / "tree_perf.app"
    bundle.parent.mkdir(parents=True, exist_ok=True)
    run("ditto", app / "build/macos/Build/Products/Release/tree_perf.app", bundle, cwd=app)
    return bundle / "Contents/MacOS/tree_perf"


def read_log(log):
    data = {}
    for line in log.read_text().splitlines():
        if line.startswith("BENCH "):
            row = json.loads(line[6:])
            data[row.pop("phase")] = row
    if "done" not in data:
        raise ValueError(f"Incomplete run in {log}")
    return data


def metrics(d):
    return {
        "nodes": d["start"]["n"],
        "materialized": d["ready"]["materialized"],
        "visible": d["ready"]["visible"],
        "idle_MiB": d["start"]["rss"],
        "warm_ms": statistics.median(d["done"]["warmUs"]) / 1000,
        "zoom_max_build_ms": max(d["zoom"]["buildUs"]) / 1000,
        "layout_ms": d["ready"]["layoutUs"] / 1000,
        "ready_ms": d["ready"]["readyUs"] / 1000,
        "ready_MiB": d["ready"]["rss"],
        "peak_MiB": d["done"]["peak"],
        **{f"{phase}_fps": d[phase]["fps"] for phase in ("zoom", "hover", "fold")},
        "fold_ms": statistics.median(d["fold"]["gapUs"]) / 1000,
        "fold_raster_fps": d["fold"]["rasterFps"],
        "collapse_ms": statistics.median(d["fold"]["gapUs"][::2]) / 1000,
        "expand_ms": statistics.median(d["fold"]["gapUs"][1::2]) / 1000,
        "fold_layout_ms": statistics.median(d["foldLayout"]["layoutUs"]) / 1000,
        **{f"{phase}_max_ms": max(d[phase]["gapUs"]) / 1000 for phase in ("zoom", "hover", "fold")},
    }


def sample(app, path, n, capped, visible):
    env = dict(os.environ, TREE_N=str(n), TREE_DEPTH="5" if capped else "-1",
               TREE_VISIBLE="1" if visible else "0", TREE_FRAMES="72",
               TREE_FOLDS="32" if capped else "8", TREE_LOD="32")
    with path.open("x") as log:
        subprocess.run([app], env=env, stdout=log, stderr=subprocess.STDOUT, timeout=60, check=True)
    data = read_log(path)
    expected = 1365 if capped else n
    if data["ready"]["visible"] != expected or data["ready"]["materialized"] != (expected if visible else n):
        raise ValueError(f"Unexpected workload in {path}")
    return metrics(data)


def save_results(groups, output):
    summary = {key: {col: statistics.median(r[col] for r in rows) for col in rows[0]} for key, rows in groups.items()}
    with (output / "runs.csv").open("w", newline="") as file:
        keys = list(next(iter(summary.values())))
        writer = csv.writer(file, lineterminator="\n")
        writer.writerow(["case", "run", *keys])
        for key, rows in sorted(groups.items()):
            for idx, row in enumerate(rows, start=1):
                writer.writerow([key, idx, *[round(row[k], 3) for k in keys]])
    (output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before", default="744fca6")
    parser.add_argument("--runs", type=int, default=3)
    parser.add_argument("--output", type=Path, required=True, help="A new directory for per-run logs and summary.json")
    args = parser.parse_args()
    if args.runs < 1:
        parser.error("--runs must be positive")
    args.output.mkdir(parents=True)
    groups = {}
    with tempfile.TemporaryDirectory(prefix="graviz-perf-") as tmp:
        app = prepare(Path(tmp), args.before)
        binaries = {v: build(app, v) for v in ("before", "current")}
        for i in range(args.runs):
            for mode in ("full", "cap"):
                for n in (10000, 100000):
                    for version in (list(binaries) if i % 2 == 0 else list(reversed(binaries))):
                        key = f"{version}{n}.{mode}"
                        path = args.output / f"{key}{i+1}.log"
                        print("Measuring", key, i+1, flush=True)
                        try:
                            row = sample(binaries[version], path, n, mode == "cap", mode == "cap" and version == "current")
                        except subprocess.TimeoutExpired:
                            path.rename(path.with_suffix(".timeout"))
                            print("Timed out, retaining partial log and retrying", key, flush=True)
                            row = sample(binaries[version], path, n, mode == "cap", mode == "cap" and version == "current")
                        groups.setdefault(key, []).append(row)
    print(json.dumps(save_results(groups, args.output), indent=2))


if __name__ == "__main__":
    main()
