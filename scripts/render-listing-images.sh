#!/bin/sh
# Renders the CurseForge listing images: every docs/curseforge/images/src/NN-*.html
# becomes docs/curseforge/images/NN-*.png at 1920 x 1080.
#
# Needs Google Chrome and ImageMagick (brew install imagemagick). The pages use
# fonts that ship with macOS (Arial Narrow, Optima, Avenir Next).
#
#   scripts/render-listing-images.sh            all images
#   scripts/render-listing-images.sh 03 05      only those that start with 03 and 05
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
src="$root/docs/curseforge/images/src"
out="$root/docs/curseforge/images"
chrome="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"

[ -x "$chrome" ] || { echo "Google Chrome not found. Set CHROME to its binary." >&2; exit 1; }
command -v magick >/dev/null || { echo "ImageMagick not found: brew install imagemagick" >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

for page in "$src"/[0-9][0-9]-*.html; do
	name=$(basename "$page" .html)
	if [ $# -gt 0 ]; then
		wanted=no
		for prefix in "$@"; do
			case "$name" in "$prefix"*) wanted=yes ;; esac
		done
		[ "$wanted" = yes ] || continue
	fi
	# Drawn at twice the size and scaled down, which keeps the thin lines clean.
	"$chrome" --headless=new --disable-gpu --hide-scrollbars --no-first-run \
		--user-data-dir="$tmp/profile" --force-device-scale-factor=2 --window-size=1920,1080 \
		--virtual-time-budget=3000 --screenshot="$tmp/$name.png" "file://$page" >/dev/null 2>&1
	magick "$tmp/$name.png" -crop 3840x2160+0+0 +repage -filter Lanczos -resize 1920x1080 \
		-strip -define png:compression-level=9 "$out/$name.png"
	echo "$name.png  $(magick identify -format '%wx%h' "$out/$name.png")"
done
