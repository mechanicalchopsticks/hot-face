"""Exercise the architecture check through the same entry point used in CI."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


class ArchitectureCheckTests(unittest.TestCase):
    def test_swift_imports_and_store_access_report_physical_source_lines(self):
        checker = Path(__file__).with_name("architecture.py").resolve()
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "TrainingKit/Sources/TrainingDomain/Rules.swift"
            view = root / "HotFace/App/Feature.swift"
            source.parent.mkdir(parents=True)
            view.parent.mkdir(parents=True)
            (root / "TrainingKit/Package.swift").write_text(
                '// swift-tools-version: 6.0\nimport PackageDescription\n'
                'let package = Package(name: "Fixture", targets: [.target(name: "TrainingDomain")])\n'
            )
            source.write_text(
                '/* outer /* inner */\nimport SwiftData\n*/\n'
                'let example = #"""\nimport SwiftUI\n"""#\n'
                '#if canImport(SwiftData)\nimport /* persistence */ SwiftData\n#endif\n'
            )
            view.write_text(
                '// dependencies.openStore()\n'
                'let example = #"withContext // openStore"#\n'
                '/*\nTrainingStoreFactory\n*/\n'
                'import struct\n  TrainingRepositories.CoordinatedModelStore\n'
                'let message = "store: \\(try dependencies.openStore())"\n'
            )
            result = subprocess.run([sys.executable, str(checker)], cwd=root, capture_output=True, text=True)

        self.assertEqual(result.returncode, 1)
        self.assertCountEqual(result.stderr.splitlines(), [
            "TrainingKit/Sources/TrainingDomain/Rules.swift:8: TrainingDomain cannot import SwiftData",
            "HotFace/App/Feature.swift:6: feature UI cannot import TrainingRepositories",
            "HotFace/App/Feature.swift:8: use an operation or presentation model instead of openStore",
        ])


if __name__ == "__main__":
    unittest.main()
