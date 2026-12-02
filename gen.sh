#!/bin/bash
# Usage: ./gen.sh [count] [tired|fun]   → review/{id}.png + review/{id}.txt (caption)
#   mood 생략 시 tired/fun 번갈아 생성 (피드가 지친 사진 ↔ 노는 사진 교차)
set -euo pipefail
cd "$(dirname "$0")"
N=${1:-3}
MOOD=${2:-}
mkdir -p review
git pull -q --rebase --autostash 2>/dev/null || true   # posted.log 최신화 (remote 없으면 무시)

# ponytail: 1장씩 순차 생성 (~1분/장). 느리면 & 로 병렬, 구독 한도 주의
for i in $(seq "$N"); do
  if [ -n "$MOOD" ]; then m=$MOOD; elif [ $((i % 2)) -eq 1 ]; then m=tired; else m=fun; fi
  id=$(date +%Y%m%d-%H%M%S)
  marker=$(mktemp)
  used=$(cat posted.log queue/*.txt review/*.txt 2>/dev/null || true)
  printf '%s\n\n---\nAlready used (do NOT repeat these scenes or jokes):\n%s\n\n---\nTask: The attached image is the canonical reference: same monkey, same hoodie, same earphones. Copy its identity only, NOT its pose or expression.\nMood for this image: %s (see Who and World).\nPick ONE scene matching that mood (from the idea bank or your own in the same world) that is not in the used list, and ONE framing from the framing list.\nGenerate exactly 1 image (portrait). Do not edit any files.\nReply with ONLY the caption line, nothing else.\n' \
    "$(cat character.md)" "$used" "$m" \
    | codex exec --skip-git-repo-check -o "review/$id.txt" -i ref/capuchin.png >/dev/null 2>&1 || true
  png=$(find ~/.codex/generated_images -name '*.png' -newer "$marker" | head -1)
  rm -f "$marker"
  if [ -n "$png" ]; then
    mv "$png" "review/$id.png"
    cap=$(grep -m1 . "review/$id.txt" || true)   # codex가 캡션 뒤에 잡담을 붙일 때가 있어 첫 줄만
    printf '%s\n' "$cap" > "review/$id.txt"
    echo "$id [$m]: $(cat "review/$id.txt")"
  else
    echo "$id: 이미지 생성 실패, 건너뜀" >&2
    rm -f "review/$id.txt"
  fi
done
open review
