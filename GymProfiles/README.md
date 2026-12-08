# Gym profiles

Run once per checkout from the repository root before building HotFace. The Xcode phase uses this isolated environment with no network access.

```sh
/usr/bin/python3 -m venv GymProfiles/.build/venv
GymProfiles/.build/venv/bin/python -m pip install -r GymProfiles/requirements.txt
GymProfiles/.build/venv/bin/python -m unittest discover -s GymProfiles
GymProfiles/.build/venv/bin/python GymProfiles/validate.py --output /tmp/GymProfiles.json
HOTFACE_GYM_CATALOG=/tmp/GymProfiles.json swift test --package-path TrainingKit
```

## Add or update a gym

1. Copy template.yml into profiles/ with a unique filename ending in .yml. Supply a stable lowercase id, display name and positive integer version. Keep the template outside profiles/.
2. Extend default. Omitted map entries inherit recursively. Lists replace their entire parent list, including an explicit empty list. Keep default inventories and generic options aligned with TrainingDomain. CI compares the compiled seed against the Swift values.
3. Use stable machine IDs independent of names and quoted station strings. Reference machines by ID. Use plates for barbells and plate-loaded machines, dumbbells for individual dumbbells and fixedBars for fixed bars. Only record verified loads. A machine can have no exercises yet. Aliases may identify more than one exercise.
4. Enable photo import only with verified sheet rules. Keep personal photos and training data outside the repository. Review the resolved JSON and run the commands above.
5. Increase the version of each affected named profile for any change to its resolved content, including changes inherited from default. Keep IDs stable across corrections and retirements. Build and release HotFace to distribute the update.

The app target compiles GymProfiles.json on each build so additions and removals are detected. The default seed is separate from the list of selectable gyms. The template is validated but excluded from the app.
