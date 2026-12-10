"""Check production module edges and keep storage out of HotFace feature views."""

import json
from pathlib import Path
import subprocess
import sys

PACKAGE = Path("TrainingKit")
APP = Path("HotFace/App")
ALLOWED = {
    "TrainingDomain": set(),
    "TrainingApplication": {"TrainingDomain"},
    "TrainingRepositories": {"TrainingDomain", "TrainingApplication"},
    "TrainingAdapters": {"TrainingDomain", "TrainingApplication"},
    "TrainingInterface": {"TrainingDomain"},
    "TrainingPresentation": {"TrainingDomain", "TrainingApplication", "TrainingRepositories"},
}

# These files wire services or run diagnostics. Feature UI elsewhere in App is checked by default.
INTEGRATIONS = {
    APP / name for name in (
        "HoldAudioDelegate.swift", "HealthWorkoutController.swift", "WorkoutPresentationEffects.swift",
        "StorageTrialRunner.swift", "HoldTrial.swift", "HoldAudioProbe.swift", "WorkoutProbeView.swift",
    )
}


def source_references(paths):
    swift = Path(subprocess.check_output(["xcrun", "--find", "swift"], text=True).strip())
    # Use the parser shipped with the same toolchain as the compiler.
    host = swift.parent.parent / "lib/swift/host"
    scanner = Path(__file__).with_name("SwiftSourceReferences.swift").resolve()
    return json.loads(subprocess.check_output([
        str(swift), "-I", str(host), "-L", str(host), "-Xlinker", "-rpath", "-Xlinker", str(host),
        str(scanner), *sorted(paths),
    ]))


def violations():
    manifest = json.loads(subprocess.check_output(["swift", "package", "--package-path", str(PACKAGE), "dump-package"]))
    owners = {}
    for target in manifest["targets"]:
        if target["type"] == "test":
            continue
        name = target["name"]
        if name not in ALLOWED:
            yield f"{PACKAGE}/Package.swift: define allowed edges for {name}"
            continue
        for dependency in target["dependencies"]:
            edge = next(iter(dependency.values()))[0]
            if edge not in ALLOWED[name]:
                yield f"{PACKAGE}/Package.swift: {name} cannot depend on {edge}"

        for path in (PACKAGE / (target.get("path") or f"Sources/{name}")).rglob("*.swift"):
            owners[str(path)] = name

    for path in set(APP.rglob("*.swift")) - INTEGRATIONS:
        owners[str(path)] = None

    for path, references in sorted(source_references(owners).items()):
        owner = owners[path]
        for entry in references["imports"]:
            module, line = entry["name"], entry["line"]
            if owner is None:
                if module in {"TrainingRepositories", "SwiftData"}:
                    yield f"{path}:{line}: feature UI cannot import {module}"
            elif ((module in ALLOWED and module not in ALLOWED[owner])
                  or (module == "SwiftData" and owner != "TrainingRepositories")
                  or (module == "SwiftUI" and owner != "TrainingInterface")):
                yield f"{path}:{line}: {owner} cannot import {module}"

        if owner is None:
            for entry in references["storeAccesses"]:
                yield f"{path}:{entry['line']}: use an operation or presentation model instead of {entry['name']}"


if __name__ == "__main__":
    errors = list(violations())
    if errors:
        sys.exit("\n".join(errors))
    print("TrainingKit module edges and HotFace feature views passed.")
