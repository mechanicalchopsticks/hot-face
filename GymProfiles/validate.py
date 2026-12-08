"""Validate gym sources and compile an offline catalog for HotFace."""

import argparse
import json
from pathlib import Path

import yaml
from jsonschema import Draft202012Validator

ROOT = Path(__file__).resolve().parent
SCHEMA = json.loads((ROOT / "schema.json").read_text(encoding="utf-8"))
VALIDATOR = Draft202012Validator(SCHEMA)
INVENTORIES = {
    "dumbbell": "dumbbells", "fixedBar": "fixedBars",
    "barbell": "plates", "plateLoadedMachine": "plates",
}


class ProfileLoader(yaml.SafeLoader):
    def construct_mapping(self, node, deep=False):
        values = {}
        for key_node, value_node in node.value:
            key = self.construct_object(key_node)
            if not isinstance(key, str) or key in values:
                raise ValueError(f"line {key_node.start_mark.line + 1}: invalid or duplicate key {key!r}")
            values[key] = self.construct_object(value_node, deep=deep)
        return values

    def compose_node(self, parent, index):
        if self.check_event(yaml.AliasEvent):
            raise ValueError("YAML aliases are unsupported; use extends: default")
        return super().compose_node(parent, index)


def merge(base, changes):
    if not isinstance(base, dict) or not isinstance(changes, dict):
        return changes
    return {**base, **{key: merge(base.get(key), value) for key, value in changes.items()}}


def unique(records, section, field):
    seen = set()
    for index, item in enumerate(records):
        value = item[field].casefold()
        if value in seen:
            raise ValueError(f"{section}[{index}].{field}: duplicate {value!r}")
        seen.add(value)
    return seen


def validate(profile):
    error = next(VALIDATOR.iter_errors(profile), None)
    if error:
        raise ValueError(f"{error.json_path}: {error.message}")
    unique(profile["genericEquipment"], "genericEquipment", "kind")
    machines = unique(profile["machines"], "machines", "id")
    unique(profile["machines"], "machines", "station")
    unique(profile["exercises"], "exercises", "id")
    for section in ("genericEquipment", "machines"):
        for index, item in enumerate(profile[section]):
            kind = item["kind"]
            path = f"{section}[{index}]"
            if INVENTORIES.get(kind) != "plates":
                for key in ("baseWeight", "maximumAddedWeightPerSide"):
                    if key in item:
                        raise ValueError(f"{path}.{key}: incompatible with {kind}")
            if section == "genericEquipment":
                continue
            if item.get("inventory") != INVENTORIES.get(kind):
                raise ValueError(f"{path}.inventory: expected {INVENTORIES.get(kind)!r} for {kind}")
            if "availableLoads" in item and kind != "selectorizedMachine":
                raise ValueError(f"{path}.availableLoads: incompatible with {kind}")
    for index, exercise in enumerate(profile["exercises"]):
        references = exercise.get("machines", [])
        if not references and not exercise.get("equipmentTypes"):
            raise ValueError(f"exercises[{index}]: supply machines or equipmentTypes")
        for ref in references:
            if ref not in machines:
                raise ValueError(f"exercises[{index}].machines: unknown machine {ref!r}")
    json.dumps(profile, allow_nan=False)


def read(path, base=None):
    try:
        source = yaml.load(path.read_text(encoding="utf-8"), Loader=ProfileLoader)
        if not isinstance(source, dict):
            raise ValueError("expected a profile mapping")
        if base is None:
            if source.get("id") != "default" or "extends" in source:
                raise ValueError("default must have id default and no extends")
            profile = source
        else:
            if source.pop("extends", None) != "default":
                raise ValueError("extends must be default")
            for field in ("id", "name", "version"):
                if field not in source:
                    raise ValueError(f"{field} must be supplied independently")
            profile = merge(base, source)
        validate(profile)
        return profile
    except (ValueError, TypeError, yaml.YAMLError) as error:
        raise ValueError(f"{path.name}: {error}") from error


def compile_catalog(root=ROOT):
    directory = root / "profiles"
    default = directory / "default.yml"
    base = read(default)
    read(root / "template.yml", base)
    profiles = []
    ids = {"default"}
    for path in sorted(directory.glob("*.yml")):
        if path == default:
            continue
        profile = read(path, base)
        if profile["id"] in ids:
            raise ValueError(f"{path.name}: duplicate profile id {profile['id']!r}")
        ids.add(profile["id"])
        profiles.append(profile)
    return {"default": base, "profiles": sorted(profiles, key=lambda item: item["id"])}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    try:
        catalog = compile_catalog()
        if args.output:
            content = json.dumps(catalog, ensure_ascii=False, sort_keys=True, allow_nan=False)
            args.output.write_text(content + "\n", encoding="utf-8")
        print(f"Validated default and {len(catalog['profiles'])} named gym profiles.")
    except (ValueError, OSError) as error:
        parser.error(str(error))
