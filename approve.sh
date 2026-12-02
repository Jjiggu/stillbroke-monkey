#!/bin/bash
# Usage: ./approve.sh   review/ 에 남은 png를 4:5 JPEG로 바꿔 queue/ 로 옮기고 push
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p queue
shopt -s nullglob
for png in review/*.png; do
  id=$(basename "$png" .png)
  [ -f "review/$id.txt" ] || { echo "$id: 캡션 없음, 건너뜀" >&2; continue; }
  W=$(sips -g pixelWidth "$png" | awk '/pixelWidth/{print $2}')
  H=$(sips -g pixelHeight "$png" | awk '/pixelHeight/{print $2}')
  w=$W; h=$H
  if [ $((h * 4)) -gt $((w * 5)) ]; then h=$((w * 5 / 4)); else w=$(((h * 4 + 4) / 5)); fi  # 올림: 비율이 0.8 밑으로 가면 IG API가 거부
  # 세로로 긴 건 아래 기준으로 잘라 우하단 날짜 스탬프 유지 (sips --cropOffset은 동작 안 함)
  ffmpeg -loglevel error -y -i "$png" -vf "crop=$w:$h:$(((W - w) / 2)):$((H - h))" -q:v 2 "queue/$id.jpg"
  mv "review/$id.txt" "queue/$id.txt"
  rm "$png"
  echo "queued $id (${w}x${h})"
done
git add queue
git diff --cached --quiet && exit 0
git commit -qm "queue: $(ls queue/*.jpg | wc -l | tr -d ' ') posts"
{ git pull -q --rebase --autostash && git push -q; } 2>/dev/null || echo "push 안 됨 (remote 설정 필요)"
