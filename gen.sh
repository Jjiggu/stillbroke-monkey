#!/bin/bash
# Usage: ./gen.sh [count] [tired|fun]   → review/{id}.png + review/{id}.txt (caption)
#   mood 생략 시 tired/fun 번갈아 생성 (피드가 지친 사진 ↔ 노는 사진 교차)
# Usage: ./gen.sh ref1.jpg [ref2.jpg ...]   → 레퍼런스 1장당 1장, 그 사진의 장면·구도·포즈를 우리 캐릭터로 재현
set -euo pipefail
REFS=()
if [ -f "${1:-}" ]; then
  for f in "$@"; do REFS+=("$(cd "$(dirname "$f")" && pwd)/$(basename "$f")"); done
  N=${#REFS[@]}; MOOD=ref
else
  N=${1:-3}; MOOD=${2:-}
fi
cd "$(dirname "$0")"
mkdir -p review
git pull -q --rebase --autostash 2>/dev/null || true   # posted.log 최신화 (remote 없으면 무시)

# ponytail: 1장씩 순차 생성 (~1분/장). 느리면 & 로 병렬, 구독 한도 주의
for i in $(seq "$N"); do
  if [ -n "$MOOD" ]; then m=$MOOD; elif [ $((i % 2)) -eq 1 ]; then m=tired; else m=fun; fi
  id=$(date +%Y%m%d-%H%M%S)
  marker=$(mktemp)
  used=$(cat posted.log queue/*.txt review/*.txt 2>/dev/null || true)
  img=(-i ref/capuchin.png)
  task="Mood for this image: $m (see Who and World). Pick ONE scene matching that mood (from the idea bank or your own in the same world) that is not in the used list, and ONE framing from the framing list."
  if [ ${#REFS[@]} -gt 0 ]; then
    img+=(-i "${REFS[$((i - 1))]}")
    task="The SECOND attached image is an inspiration post from another account. Recreate its scene, composition, framing, pose, props, energy and lighting as closely as possible, but the character must be OUR monkey (identity from the first image, outfit rules from the bible) in our look (present day, orange date stamp). Never copy its watermark, username, logos or any text. Write the caption in our caption style."
  fi
  printf '%s\n\n---\nAlready used (do NOT repeat these scenes or jokes):\n%s\n\n---\nTask: The attached image is the canonical reference: same monkey, same hoodie, same earphones. Copy its identity only, NOT its pose or expression.\n%s\nGenerate exactly 1 image (portrait). Do not edit any files.\nReply with ONLY the caption line, nothing else.\n' \
    "$(cat character.md)" "$used" "$task" \
    | codex exec --skip-git-repo-check -o "review/$id.txt" "${img[@]}" >/dev/null 2>&1 || true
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
