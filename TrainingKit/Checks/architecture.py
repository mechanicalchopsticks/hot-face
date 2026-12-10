"""Check production module edges and keep storage out of HotFace feature views."""

import json
from pathlib import Path
import re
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

# Match Swift's ordinary, attributed, access-qualified and scoped import declarations.
IMPORT = re.compile(
    r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|package|internal|fileprivate|private)\s+)?"
    r"import\s+(?:(?:class|struct|enum|protocol|func|var|let|typealias)\s+)?(\w+)"
)
STORE_ACCESS = re.compile(r"\b(?:openStore|TrainingStoreFactory|TrainingStorage|CoordinatedModelStore|withContext)\b")
# These files wire services or run diagnostics. Feature UI elsewhere in App is checked by default.
INTEGRATIONS = {
    APP / name for name in (
        "HoldAudioDelegate.swift", "HealthWorkoutController.swift", "WorkoutPresentationEffects.swift",
        "StorageTrialRunner.swift", "HoldTrial.swift", "HoldAudioProbe.swift", "WorkoutProbeView.swift",
    )
}


def imports(path):
    for number, line in enumerate(path.read_text().splitlines(), 1):
        match = IMPORT.match(line)
        if match:
            yield number, match[1]


def violations():
    manifest = json.loads(subprocess.check_output(["swift", "package", "--package-path", str(PACKAGE), "dump-package"]))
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
            for number, module in imports(path):
                if ((module in ALLOWED and module not in ALLOWED[name])
                    or (module == "SwiftData" and name != "TrainingRepositories")
                    or (module == "SwiftUI" and name != "TrainingInterface")):
                    yield f"{path}:{number}: {name} cannot import {module}"

    for path in sorted(set(APP.rglob("*.swift")) - INTEGRATIONS):
        for number, module in imports(path):
            if module in {"TrainingRepositories", "SwiftData"}:
                yield f"{path}:{number}: feature UI cannot import {module}"
        for number, line in enumerate(path.read_text().splitlines(), 1):
            match = STORE_ACCESS.search(line.split("//", 1)[0])
            if match:
                yield f"{path}:{number}: use an operation or presentation model instead of {match[0]}"


if __name__ == "__main__":
    errors = list(violations())
    if errors:
        sys.exit("\n".join(errors))
    print("TrainingKit module edges and HotFace feature views passed.")
