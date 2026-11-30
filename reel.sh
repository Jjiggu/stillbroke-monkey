#!/bin/bash
# Usage: ./reel.sh <image|video> [seconds]  → reels/<name>_reel.mp4 (1080x1920)
#   이미지: 흐린 배경 + 천천히 줌인 (무음)
#   영상(힉스필드 등): 흐린 배경 9:16으로만 감쌈, 원본 소리 유지
# 음원은 폰 인스타 앱에서 트렌딩 사운드로 붙일 것 (앱에서 붙여야 트렌드 노출에 잡힘)
set -euo pipefail
cd "$(dirname "$0")"
in=$1; sec=${2:-6}; n=$((sec * 30))
mkdir -p reels
out="reels/$(basename "${in%.*}")_reel.mp4"
bg="[0]split[a][b];
[a]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,boxblur=40,eq=brightness=-0.08[bg];
[b]scale=1080:-2[fg];
[bg][fg]overlay=(W-w)/2:(H-h)/2"
case "$in" in
  *.mp4|*.mov|*.MP4|*.MOV)
    ffmpeg -loglevel error -y -i "$in" -filter_complex "$bg[v]" -map "[v]" -map '0:a?' \
      -c:v libx264 -pix_fmt yuv420p -crf 18 -c:a aac -movflags +faststart "$out" ;;
  *)
    # 2배 업스케일 후 zoompan (업스케일 안 하면 줌이 덜덜 떨림)
    ffmpeg -loglevel error -y -i "$in" -filter_complex "$bg,scale=2160:3840,
zoompan=z='1+0.15*on/$n':x='iw/2-iw/zoom/2':y='ih/2-ih/zoom/2':d=$n:s=1080x1920:fps=30" \
      -frames:v "$n" -c:v libx264 -pix_fmt yuv420p -crf 18 -movflags +faststart "$out" ;;
esac
echo "$out"
