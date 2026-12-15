# Default bridge distribution

Run from the repo root on macOS:
    bash scripts/prepare_bridge.sh

The generated unsigned draft is App/BridgeResources/StrawFocus Bridge.unsigned.shortcut. The build attempts Apple signing; if it fails, no signed candidate is exposed. For a known-good file, create/review the workflow in Shortcuts, choose Share as File / Anyone, verify on a target iPhone, and place the signed export at Shortcuts/StrawFocus Bridge.shortcut before building.

The default has five name branches (勿擾 / 個人 / 睡眠 / 工作 / 學校). The school placeholder is not a real system Focus identifier and must be replaced during import. Confirm all five bindings and the dynamic OFF action. Other names require an additional branch. The serialized workflow and App Intent identity are not verified on a real iPhone, especially after SideStore re-signing. If actions are unavailable, reselect StrawFocus intents in Shortcuts. No private API or unsigned-import bypass is used.
