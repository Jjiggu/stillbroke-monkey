"""queue/ 에서 가장 오래된 1개를 인스타에 게시하고 posted/ 로 옮긴다.

필요 env: IG_USER_ID, IG_TOKEN, GITHUB_REPOSITORY (owner/repo, Actions가 자동 설정)
  python3 post.py --dry-run   # 다음 게시물과 이미지 URL만 출력
  python3 post.py --check     # 게시 없이 계정 접근 및 게시 한도 확인

1회 설정 (2026-11 기준 Meta 화면):
  1. 인스타 계정 → 프로페셔널(크리에이터) 전환
  2. developers.facebook.com → 앱 → 이용 사례 → Instagram API → "API setup with Unified login"
     → 비즈니스 포트폴리오 연결 → "2. 액세스 토큰 생성" → 계정 추가
     → 시스템 사용자 토큰(만료 없음, instagram_content_publish) + 인스타 계정 ID
  3. GitHub repo Settings → Secrets → IG_USER_ID, IG_TOKEN
"""
import json, os, sys, time, urllib.parse, urllib.request
from datetime import datetime, timezone
from pathlib import Path

API = "https://graph.facebook.com"  # 통합 로그인 = 시스템 사용자 토큰 → facebook 호스트


def call(method, path, **params):
    params["access_token"] = os.environ["IG_TOKEN"]
    data = urllib.parse.urlencode(params).encode()
    url = f"{API}/{path}"
    req = urllib.request.Request(url, data=data) if method == "POST" else urllib.request.Request(f"{url}?{data.decode()}")
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        body = e.read().decode()
        try:
            error = json.loads(body).get("error", {})
        except (ValueError, AttributeError):
            error = {}
        if error.get("error_subcode") == 5258005:
            print("Meta가 API 접근을 차단했습니다 (200/5258005). 앱·연결된 비즈니스·인스타 계정의 제한 및 필수 조치를 확인하세요. 자동 재시도하지 않습니다.", file=sys.stderr)
        sys.exit(f"{method} {path} 실패: {e.code} {body}")


def main():
    if "--check" in sys.argv:
        uid = os.environ["IG_USER_ID"]
        account = call("GET", uid, fields="id,username")
        limit = call("GET", f"{uid}/content_publishing_limit", fields="quota_usage,config")
        print(f"계정 조회 성공: {account.get('username', uid)}")
        print(f"게시 한도: {json.dumps(limit, ensure_ascii=False)}")
        print("읽기 전용 점검 완료. 실제 게시 권한 및 API 차단 해제까지 보장하지는 않습니다.")
        return
    queue = sorted(Path("queue").glob("*.jpg"))
    selected = os.environ.get("IG_POST_FILENAME", "")
    if selected:
        queue = [img for img in queue if img.name == selected]
        if not queue:
            sys.exit("지정한 이미지가 queue에 없습니다.")
    if not queue:
        print("queue 비어 있음")
        return
    # 예약 실행이 늦게 돌거나 수동 실행과 겹쳐도 하루 1개만 (수동 실행은 --force로 통과)
    log = Path("posted.log")
    today = str(datetime.now(timezone.utc).date())  # 기록·확인 모두 UTC 기준
    if "--force" not in sys.argv and log.exists() and any(l.startswith(today) for l in log.read_text().splitlines()):
        print(f"{today} 이미 게시함, 건너뜀")
        return
    img = queue[0]
    caption = img.with_suffix(".txt").read_text().strip()
    repo = os.environ.get("GITHUB_REPOSITORY", "OWNER/REPO")
    branch = os.environ.get("GITHUB_REF_NAME", "main")
    image_url = f"https://raw.githubusercontent.com/{repo}/{branch}/queue/{img.name}"
    print(f"{img.name}\n{image_url}\n{caption}")
    if "--dry-run" in sys.argv:
        return

    uid = os.environ["IG_USER_ID"]
    container = call("POST", f"{uid}/media", image_url=image_url, caption=caption)["id"]
    for _ in range(20):
        status = call("GET", container, fields="status_code")["status_code"]
        if status == "FINISHED":
            break
        if status == "ERROR":
            sys.exit(f"컨테이너 처리 실패: {container}")
        time.sleep(3)
    media = call("POST", f"{uid}/media_publish", creation_id=container)["id"]
    print(f"게시 완료: {media}")

    Path("posted").mkdir(exist_ok=True)
    for f in (img, img.with_suffix(".txt")):
        f.rename(Path("posted") / f.name)
    with open("posted.log", "a") as log:
        log.write(f"{today}\t{img.stem}\t{caption}\n")


if __name__ == "__main__":
    main()
