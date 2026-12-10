#!/bin/sh
# Lints the plugin's QML the way Omarchy lints its own shell: against the
# installed shell's qs.* modules, with the shell's .qmllint.ini (no warnings
# allowed). Quickshell makes up the qs.* modules at run time, so a bare
# `qmllint -I "$OMARCHY_PATH/shell"` can't find them; a qs link to the shell
# stands in for it here.
set -eu

OMARCHY_PATH=${OMARCHY_PATH:-/usr/share/omarchy}
PLUGIN_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
QMLLINT=$(command -v qmllint || echo /usr/lib/qt6/bin/qmllint)

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/imports" "$work/plugin"
ln -s "$OMARCHY_PATH/shell" "$work/imports/qs"
cp "$PLUGIN_DIR"/*.qml "$PLUGIN_DIR"/*.js "$work/plugin/"
cp -r "$PLUGIN_DIR/i18n" "$work/plugin/"
cp "$OMARCHY_PATH/shell/.qmllint.ini" "$work/plugin/"

cd "$work/plugin"
"$QMLLINT" -I "$work/imports" -I "$OMARCHY_PATH/shell" *.qml
echo "qmllint: ok"
