#!/bin/bash
# Make the promo film of Axie Battle: real play inside an old television. English, made to be sent to people who have not seen the game.
# Heard is what the game itself lets be heard; the film adds no sound.
# usage: promo.sh             everything
#        promo.sh clips [name...]   films the passages (tools/promo/clips.gd), five at a time, into ~/.cache/axie-build/promo/clips
#        promo.sh art         draws the titles and the faces; needs the clips
#        promo.sh still 5,12  pictures of moments, to look at
#        promo.sh film        puts all together into build/axie-battle-retro-tour.mp4. MB: how big it may get (24)
cd "$(dirname "$0")/.." || exit 1; C=~/.cache/axie-build/promo; H=$PWD/tools/promo; mkdir -p "$C/clips"
P=~/.cache/axie-build/sound-venv/bin/python I=~/.cache/axie-build/class-icon O=$PWD/build/axie-battle-retro-tour.mp4
reel() { local s=$1; shift; local o=(); while [ "$1" != -- ]; do o+=("$1"); shift; done; PROJECT=$H SIZE=1920x1080 bash tools/gl.sh $s --fullscreen "${o[@]}" -s res://film.gd "$@"; }
clip() {
  local n=$1
  rm -rf "$C/clips/$n"; mkdir -p "$C/clips/$n"
  SIZE=1600x900 bash tools/gl.sh 280 --fullscreen --write-movie "$C/clips/$n.avi" --fixed-fps 60 -s "$H/clips.gd" -- $n > "$C/clips/$n.log" 2>&1
  ffmpeg -v error -y -i "$C/clips/$n.avi" -c:v copy -an "$C/clips/$n/%05d.jpg" -vn "$C/clips/$n.wav" && rm "$C/clips/$n.avi"
  echo "$n: $(ls "$C/clips/$n" | wc -l) frames, $(du -sh "$C/clips/$n" | cut -f1)"; grep -E "ERROR|never" "$C/clips/$n.log" | grep -v "resources still in use" | head -3
}
export -f clip; export C H
case $1 in
  clips) shift; [ $# -gt 0 ] || set -- end pick battle boss status cards turn ult-{aquatic,plant,bird,beast,bug,reptile} fin-{aquatic,plant,bird,beast,bug,reptile}
    printf '%s\n' "$@" | xargs -P 5 -I{} bash -c 'clip {}' ;;
  art) for f in jersey10/Jersey10-Regular jersey25/Jersey25-Regular pressstart2p/PressStart2P-Regular; do n=$C/fonts/$(basename $f).ttf; [ -s "$n" ] || curl -sSf --create-dirs -o "$n" "https://raw.githubusercontent.com/google/fonts/main/ofl/$f.ttf" || exit 1; done
    "$P" -B "$H/art.py" "$H/film.json" "$C/clips" "$C/fonts" "$C/art" ;;
  still) rm -f "$C"/still-*.png; reel 60 -- "$C" "$I" "$2" still; ls "$C"/still-*.png ;;
  film) L=$("$P" -c "import json; print(sum(s['long'] for s in json.load(open('$H/film.json'))['shots']))"); N=6; rm -f "$C"/part-*
    for i in $(seq 0 $((N - 1))); do read -r a b < <("$P" -c "f=lambda i: round($L*30*i/$N)/30; print(f($i), f($i+1))"); reel 280 --write-movie "$C/part-$i.avi" --fixed-fps 30 -- "$C" "$I" $a $b > "$C/part-$i.log" 2>&1 & done; wait
    grep -hE "ERROR" "$C"/part-*.log | grep -v "still in use" | sort -u | head
    "$P" -B "$H/mix.py" "$H/film.json" "$C/clips" "$C/sound.wav" || exit 1
    for i in $(seq 0 $((N - 1))); do echo "file 'part-$i.avi'"; done > "$C/parts.txt"; mkdir -p "$(dirname "$O")"
    B=$("$P" -c "print(int(${MB:-24} * 8e6 / $L - 135e3))"); enc() { ffmpeg -v error -y -f concat -safe 0 -i "$C/parts.txt" "$@"; }; cd "$C"      # two passes, to fit the size
    X="-c:v libx264 -preset slow -b:v $B -maxrate $((B * 5 / 2)) -bufsize $((B * 4)) -pix_fmt yuv420p"
    enc -an $X -pass 1 -f null - && enc -i sound.wav -map 0:v -map 1:a $X -pass 2 -c:a aac -b:a 128k -movflags +faststart "$O"; rm -f part-*.avi ffmpeg2pass*; ls -la "$O" ;;
  "") bash "$0" clips && bash "$0" art && bash "$0" film ;;
esac
