#!/bin/bash
# Prepares this copy of WordDuel so that YOU can install it on YOUR iPhone with a free Apple ID.
# It gives the app its own unique bundle id / App Group (the original ones belong to the author's Apple account)
# and removes the author's Apple team id so Xcode asks for yours.
#
#   ./scripts/setup_my_build.sh yourname [--standard]
#
#   yourname   letters/digits only, e.g. rufat      (the ids become com.<yourname><random>.sozduel ...)
#   --standard builds the normal app (energy limit, Premium locked). Without it your Debug build is always Premium.
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="$(echo "${1:-}" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9')"
if [ -z "$NAME" ]; then echo "Usage: $0 yourname [--standard]"; exit 1; fi
STANDARD=0; [ "${2:-}" = "--standard" ] && STANDARD=1

OLD="matinarslan.sozduel"
if ! grep -rqI "$OLD" ios/SozDuel.xcodeproj ios/Config 2>/dev/null; then
  echo "Already configured (the original ids were not found). Open ios/SozDuel.xcodeproj in Xcode."; exit 0
fi
NEW="${NAME}$(printf '%04d' $((RANDOM % 10000))).sozduel"

FILES=$(grep -rlI --exclude-dir=build --exclude-dir=.git --exclude-dir=xcuserdata "$OLD" ios .github 2>/dev/null || true)
for f in $FILES; do LC_ALL=C sed -i '' "s/$OLD/$NEW/g" "$f"; done

# author's Apple team id -> empty (choose yours in Xcode ▸ Signing & Capabilities)
LC_ALL=C sed -i '' 's/DEVELOPMENT_TEAM = [A-Z0-9]*;/DEVELOPMENT_TEAM = "";/g' ios/SozDuel.xcodeproj/project.pbxproj

if [ "$STANDARD" = 1 ]; then
  LC_ALL=C sed -i '' 's/DEBUG OWNER_PREMIUM \$(inherited)/DEBUG $(inherited)/' ios/SozDuel.xcodeproj/project.pbxproj
fi

echo "Done. Your ids: com.$NEW  (widget: com.$NEW.widgets, group: group.com.$NEW)"
echo "Next: open ios/SozDuel.xcodeproj, pick your Team for BOTH targets (SozDuel and SozDuelWidgets), choose your iPhone and press ⌘R."
