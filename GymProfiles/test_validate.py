import copy
import shutil
import tempfile
import unittest
from pathlib import Path

import yaml
from jsonschema import Draft202012Validator

from validate import ROOT, SCHEMA, compile_catalog


class CatalogTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.directory = self.root / "profiles"
        self.directory.mkdir()
        shutil.copy(ROOT / "profiles/default.yml", self.directory)
        shutil.copy(ROOT / "template.yml", self.root)
        self.profile = yaml.safe_load((self.root / "template.yml").read_text())

    def write(self, name="test.yml"):
        (self.directory / name).write_text(yaml.safe_dump(self.profile))

    def test_default_and_template_are_not_named_gyms(self):
        Draft202012Validator.check_schema(SCHEMA)
        self.assertEqual(compile_catalog(self.root)["profiles"], [])

    def test_replace_lists_and_inherit_siblings(self):
        weights = [{"amount": 7, "unit": "lb"}]
        self.profile["inventories"]["plates"] = weights
        self.profile["exercises"] = []
        self.write()
        catalog = compile_catalog(self.root)
        gym = catalog["profiles"][0]
        self.assertEqual(gym["inventories"]["plates"], weights)
        self.assertEqual(gym["inventories"]["fixedBars"], [])
        self.assertEqual(gym["inventories"]["dumbbells"], catalog["default"]["inventories"]["dumbbells"])
        self.assertEqual(gym["exercises"], [])
        self.assertEqual(len(gym["machines"]), 1)
        self.assertEqual(compile_catalog(self.root), catalog)

    def test_reject_invalid_fields(self):
        machine = self.profile["machines"][0]
        exercise = self.profile["exercises"][0]
        for changes, field in [
            ({"extends": "other"}, "extends"),
            ({"version": 0}, "version"),
            ({"machines": [machine, dict(machine, id="other")]}, "station"),
            ({"machines": [machine, dict(machine, station="02")]}, "id"),
            ({"machines": [dict(machine, inventory="missing")]}, "inventory"),
            ({"machines": [dict(machine, inventory="dumbbells")]}, "inventory"),
            ({"machines": [dict(machine, availableLoads=[10])]}, "availableLoads"),
            ({"machines": [dict(machine, unit="oz")]}, "unit"),
            ({"inventories": {"plates": [{"amount": -1, "unit": "kg"}]}}, "amount"),
            ({"inventories": {"plates": [{"amount": 5, "unit": "oz"}]}}, "unit"),
            ({"exercises": [dict(exercise, machines=["missing"])]}, "machines"),
            ({"exercises": [exercise, copy.deepcopy(exercise)]}, "id"),
            ({"photoImport": {"enabled": True}}, "stationColumn"),
            ({"photoImport": {"enabled": True, "dayLegend": "fixed"}}, "dayLegend"),
        ]:
            with self.subTest(changes=changes):
                (self.directory / "test.yml").write_text(yaml.safe_dump({**self.profile, **changes}))
                with self.assertRaisesRegex(ValueError, "test.yml: .*" + field):
                    compile_catalog(self.root)

    def test_identity_cannot_be_inherited(self):
        for key in ("id", "name", "version", "extends"):
            source = dict(self.profile)
            del source[key]
            (self.directory / "test.yml").write_text(yaml.safe_dump(source))
            with self.assertRaisesRegex(ValueError, key):
                compile_catalog(self.root)

    def test_duplicate_profile_and_yaml_keys(self):
        self.write()
        self.write("other.yml")
        with self.assertRaisesRegex(ValueError, "duplicate profile id"):
            compile_catalog(self.root)
        (self.directory / "test.yml").write_text("id: one\nid: two\n")
        with self.assertRaisesRegex(ValueError, "duplicate key"):
            compile_catalog(self.root)
