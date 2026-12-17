#!/bin/zsh
# Copies KAB's icon and launch logo (made by render_icons_test.dart) into every size
# Android and iPhone need. Run from app/:  tool/icon/install_icons.sh
set -e
OUT=tool/icon/out
TMP=$(mktemp -d); trap 'rm -rf $TMP' EXIT
RES=android/app/src/main/res
IOS=ios/Runner/Assets.xcassets

# PNG of SIZE x SIZE from SRC, without transparency (the App Store refuses icons with it).
opaque() { # src size dest
  sips -z $2 $2 "$1" --out $TMP/icon.jpg -s format jpeg -s formatOptions 100 >/dev/null
  sips -s format png $TMP/icon.jpg --out "$3" >/dev/null
}
resize() { sips -z $2 $3 "$1" --out "$4" >/dev/null; } # src height width dest

# iPhone: every size in the AppIcon set.
for f in $IOS/AppIcon.appiconset/Icon-App-*.png; do
  n=${f:t:r}; n=${n#Icon-App-}; base=${n%%x*}; scale=${n##*@}; scale=${scale%x}
  px=$(( ${base%.*} * ${scale} )); [[ $base == 83.5 ]] && px=$(( 167 * scale / 2 ))
  opaque $OUT/icon_full.png $px $f
done

# Android: square icons for old phones, adaptive icon (foreground + midnight) for new ones.
typeset -A legacy=(mdpi 48 hdpi 72 xhdpi 96 xxhdpi 144 xxxhdpi 192)
typeset -A fg=(mdpi 108 hdpi 162 xhdpi 216 xxhdpi 324 xxxhdpi 432)
for d in ${(k)legacy}; do
  opaque $OUT/icon_full.png ${legacy[$d]} $RES/mipmap-$d/ic_launcher.png
  resize $OUT/icon_foreground.png ${fg[$d]} ${fg[$d]} $RES/mipmap-$d/ic_launcher_foreground.png
done

# Launch logo: Android (one large image), iPhone (1x, 2x, 3x).
mkdir -p $RES/drawable-xxxhdpi
cp $OUT/launch_logo.png $RES/drawable-xxxhdpi/launch_logo.png
resize $OUT/launch_logo.png 80 200 $IOS/LaunchImage.imageset/LaunchImage.png
resize $OUT/launch_logo.png 160 400 $IOS/LaunchImage.imageset/LaunchImage@2x.png
cp $OUT/launch_logo.png $IOS/LaunchImage.imageset/LaunchImage@3x.png
echo "Icons installed."
