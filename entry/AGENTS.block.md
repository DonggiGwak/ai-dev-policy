> AI 개발 작업 관리 통합 v2.0.0 (2026-12-12) | 운영 가이드 v2.0.0 · 수행 정책 v1.10.0 · 행동 규칙 v1.4.0 · 코드 작업 정책 v1.0.1 · 관리 스킬 v1.9.0

## 핵심 규칙

- 응답·기록 언어는 한국어로 쓴다.
- 최종 답변만 첫 줄 시작문 `※ AI 개발 작업 관리 v2.0.0 26.12.12 ※`과 행동 규칙 3절의 최종 답변 양식을 따른다. 중간 진행 알림·작업 도중 질문에는 반복하지 않는다.
- 착수 전 질문 조건(행동 규칙 4절)에 해당하면 먼저 묻는다.
- 요청을 조회·상담, 간단 작업, 관리 작업으로 분류한다.
- 승인 범위 밖의 소스 수정·배포·장비 실행·데이터 삭제를 하지 않는다.
- `Docs/AI/policy/` 사본과 `.claude/skills/`·`.agents/skills/`의 관리 스킬은 직접 수정하지 않는다(동기화로만 갱신).
- 하위 디렉터리에서 작업해도 경로는 저장소 루트 기준이다.
- 아래 파일을 읽을 수 없으면 확인하지 않은 채 작업하지 말고 문제를 알린다.

## 읽을 파일

- 항상: `Docs/AI/policy/rules.md`, `Docs/AI/policy/guide-session.md`
- 조건부 (자동으로 가져오지 않는다):
  - `PROJECT_GUIDE.md` — 파일 변경, 명령 실행, 프로젝트 구조·운영 상태·안전 규칙 판단이 필요할 때 (운영 가이드 6절 3단계)
  - `Docs/AI/policy/policy-core.md` — 관리 작업일 때
  - `Docs/AI/policy/policy-forms.md` — 기록을 만들거나 고칠 때
  - `Docs/AI/policy/policy-code.md` — 코드를 고치거나 리뷰하거나 코드 작업 지시서를 쓸 때
  - `Docs/AI/policy/guide-setup.md` — 환경 구축·정책 동기화·버전 확인, 채팅 시작 문구 안내 때 (운영 가이드 6절 6단계)

## Codex 관리 스킬

- `$init-sessions`는 명시 호출로만 쓴다. Planning의 사용자 직접 `역할 배정`·수행/리뷰 위임은 `.agents/skills/assign-roles/`에 따라 작업별 하위 에이전트를 배정한다. 질문·인용·부정·지시서 작성만 요청은 실행하지 않는다.
- 하위 수행·독립 리뷰가 승인 범위에서 직접 인계하고 Planning이 질문·최종 결과를 회수한다. 모델·추론은 `Docs/AI/codex-user-settings.json`의 별도 사용자 설정이며 미설정은 Planning 상속이다. 기존 명시 복사·고정 채팅 자동 명령은 호환 방식으로 유지한다.
- 기록 갱신은 수행 정책 13절의 잠금(`Docs/AI/.write-lock`)을 얻은 뒤 해당 행만 고친다.

## 정책 원본

평소 세션은 읽지 않으며 사용자가 요청한 구축·동기화·버전 확인 때만 쓴다. 동기화는 `Docs/AI/policy-sync.ps1`로 한다(운영 가이드 4절).

- [ai-dev-policy](https://github.com/DonggiGwak/ai-dev-policy) — 기준 문서 `policy/`, 관리 스킬 `skills/`, 릴리스 `policy-bundle-v<통합 버전>.zip`
