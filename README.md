# AI 개발 작업 관리 정책 (ai-dev-policy)

Claude·Codex 같은 AI 도구로 개발할 때 쓰는 공통 정책과 관리 스킬의 원본 저장소입니다. 각 프로젝트는 이 저장소의 릴리스(배포 묶음 zip)를 받아 `Docs/AI/policy/` 등에 버전이 고정된 사본으로 둡니다.

> 현재 통합 버전: **v2.0.0** (2026-12-12) — 운영 가이드 v2.0.0 · 수행 정책 v1.10.0 · 행동 규칙 v1.4.0 · 코드 작업 정책 v1.0.1 · 관리 스킬 v1.9.0
>
> 적용된 프로젝트에서 AI 최종 답변 첫 줄: `※ AI 개발 작업 관리 v2.0.0 26.12.12 ※` — 이 줄의 버전이 위 버전보다 낮으면 업데이트할 때입니다.

## 빠른 시작 (Quick setup)

아래 문구를 복사해 프로젝트의 AI 채팅(Claude Code·Codex)에 그대로 붙여 넣으면 됩니다. 로그인·토큰은 필요 없습니다.

### 1. 새 프로젝트에 정책 설치

```text
AI 작업 환경 구축: https://github.com/DonggiGwak/ai-dev-policy 의 README 「AI 실행 절차」대로 이 프로젝트에 최신 정책을 설치해줘. 커밋은 하지 마.
```

### 2. 기존 프로젝트를 이 저장소 방식으로 전환 (v1.x 프로젝트, 처음 한 번만)

```text
정책 동기화(첫 전환): https://github.com/DonggiGwak/ai-dev-policy 의 README 「AI 실행 절차」대로 이 프로젝트를 최신 정책으로 전환해줘. 커밋은 하지 마.
```

### 3. 정책 업데이트 (전환한 프로젝트에서 새 릴리스가 나올 때마다)

```text
정책 동기화
```

### 4. 적용 버전만 확인

```text
버전 확인
```

### 5. 업데이트 뒤 세션에 반영

열린 채팅은 이전 정책을 기억하므로 업데이트 뒤에는 새 채팅을 열거나 clear합니다.

- **Codex**: 새 채팅을 열면 새 정책을 읽습니다.
- **Claude Code (세션 구성을 쓰는 경우)**: `XXX`를 세션 이름 앞부분으로 바꿔 입력합니다.

  처음 구성할 때 — 새 세션에서:

  ```text
  XXX init-sessions
  ```

  처음 구성할 때 — 각 Planning·Orchestrator 채팅에서 수행·리뷰 세션 만들기:

  ```text
  하위 구성
  ```

  업데이트 뒤 — 간단작업 채팅과 각 Planning·Orchestrator 채팅을 clear한 뒤 각각:

  ```text
  XXX 세션 승계
  ```

### GitHub에 접속할 수 없는 PC

다른 기기에서 [Releases](https://github.com/DonggiGwak/ai-dev-policy/releases)의 `policy-bundle-v<버전>.zip`을 받아 그 PC의 다운로드 폴더에 옮긴 뒤 입력합니다.

```text
정책 동기화: 다운로드 폴더의 policy-bundle zip으로 해줘 (Docs/AI/policy-sync.ps1 -Downloads)
```

### AI 없이 직접 실행 (PowerShell, 프로젝트 루트에서)

전환한 프로젝트에는 `Docs/AI/policy-sync.ps1`이 있습니다. 미리 보기:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File Docs/AI/policy-sync.ps1 -DryRun
```

적용:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File Docs/AI/policy-sync.ps1
```

출력에 `[수작업 항목]`이 있으면 AI 채팅에 `정책 동기화 수작업 항목 처리해줘`라고 입력해 마무리합니다.

## AI 실행 절차

AI 세션이 위 1·2번 문구를 받았을 때 따르는 절차입니다. 3번(`정책 동기화`)은 프로젝트에 설치된 운영 가이드 `Docs/AI/policy/guide-setup.md` 4절을 따릅니다.

1. 프로젝트 루트를 확인한다. 커밋·push·소스 수정·배포는 하지 않는다.
2. **기존 프로젝트(2번)**: `AGENTS.md`, `CLAUDE.md`, `Docs/AI/POLICY_VERSION.md`의 공통 부분(버전 줄 `> AI 개발 작업 관리 통합 …`부터 정책 링크 절까지, `POLICY_VERSION.md`는 머리말 줄과 버전 표)을 `<!-- ai-policy:begin -->`와 `<!-- ai-policy:end -->` 사이에 넣는다. 프로젝트 고유 줄(안전 규칙 등)은 끝 표식 아래 `## 프로젝트 안전 규칙` 절로 옮기고 지우지 않는다. `POLICY_VERSION.md`의 이전 적용 기록은 그대로 둔다. **새 프로젝트(1번)**: 이 파일들이 없으면 스크립트가 만든다. 이미 있으면 기존 프로젝트와 같이 표식을 넣는다.
3. 동기화 스크립트를 임시 폴더에 받아 미리 보기로 실행한다(프로젝트 루트에서, PowerShell).

   ```powershell
   $s = Join-Path $env:TEMP 'policy-sync.ps1'; Invoke-WebRequest https://raw.githubusercontent.com/DonggiGwak/ai-dev-policy/main/tools/policy-sync.ps1 -OutFile $s -UseBasicParsing; powershell -NoProfile -ExecutionPolicy Bypass -File $s -DryRun
   ```

   `[표식 구간] … 표식 없음`이 나오면 2단계를 마저 한다. `로컬 수정 감지`·`관리 표식 없는 스킬`은 덮어쓰지 않으므로 사용자에게 알린다.
4. 같은 스크립트를 `-DryRun` 대신 `-By "<세션 이름>"`으로 실행해 적용한다. 정책 사본·관리 스킬·`Docs/AI/policy-sync.ps1`·표식 구간이 채워지고 `POLICY_VERSION.md`에 적용 기록 초안이 들어간다.
5. 출력된 `[수작업 항목]`을 처리하고, `POLICY_VERSION.md` 적용 기록 초안의 「적용 상태」와 「미반영·충돌·확인 필요 사항」을 결과로 고친다.
6. **새 프로젝트(1번)**: 설치된 `Docs/AI/policy/guide-setup.md` 3절을 읽고 나머지(`PROJECT_GUIDE.md`, 기록 문서, 진입 파일의 프로젝트 고유 부분)를 만든다.
7. 바뀐 파일, 건너뛴 항목, 사용자 확인이 필요한 사항을 보고한다. Claude에서 관리 스킬 `init-sessions`가 있으면 위 「5. 업데이트 뒤 세션에 반영」 안내를 한 줄로 덧붙인다.

## 구성

| 경로 | 내용 | 프로젝트 배치 경로 |
| --- | --- | --- |
| `policy/rules.md` | AI 공통 행동 규칙 | `Docs/AI/policy/rules.md` |
| `policy/guide-setup.md`, `policy/guide-session.md` | 개발 환경 구축·운영 가이드 (서두·1~5·8절 / 6·7·9절) | `Docs/AI/policy/` |
| `policy/policy-core.md`, `policy/policy-forms.md` | 개발 작업 수행·검증 정책 (서두·1~13·15절 / 14절 양식) | `Docs/AI/policy/` |
| `policy/policy-code.md` | 코드 작업 정책 | `Docs/AI/policy/` |
| `skills/claude/` | Claude 관리 스킬 `assign-roles`·`init-sessions` | `.claude/skills/` |
| `skills/codex/` | Codex 관리 스킬 `assign-roles`·`init-sessions` | `.agents/skills/` |
| `entry/` | `AGENTS.md`·`CLAUDE.md`·`POLICY_VERSION.md`의 표식 구간 공통부 | 각 파일의 `<!-- ai-policy:begin -->` ~ `<!-- ai-policy:end -->` |
| `migrations/v<버전>.md` | 버전별 이행 메모(스크립트가 처리하지 못하는 수작업 항목) | 동기화 때 출력 |
| `tools/policy-sync.ps1` | 동기화 스크립트 | `Docs/AI/policy-sync.ps1` |
| `tools/build-policy-bundle.ps1` | 배포 묶음 생성 | — |
| `bundle-spec.json` | 묶음 명세(버전, 원본 → 배치 경로) | — |
| `CHANGELOG.md` | 변경 이력 | — |

동기화 스크립트는 릴리스 zip의 SHA-256을 확인하고 바뀐 파일만 복사합니다. 지난 동기화 뒤 손으로 고친 사본, 관리 표식이 없는 같은 이름의 스킬, 표식이 없는 진입 파일은 덮어쓰지 않고 보고합니다. 표식 밖의 프로젝트 고유 내용은 건드리지 않습니다.

## 발행 절차 (정책을 고칠 때)

1. 원본(`policy/`, `skills/`, `entry/`)을 고친다. 응답 형식·요청 분류·질문 조건·인계 방식이 바뀌면 수행 정책 1.1의 샘플 평가를 한다.
2. 버전을 올린다: 바뀐 문서 머리말의 `원본 버전`, 모든 `policy/*.md` 머리말의 `통합 버전`, `entry/`의 버전 줄·시작문, `bundle-spec.json`, 이 README 상단. 관리 스킬이 바뀌면 그 `SKILL.md`의 관리 표식 버전과 `skillsLine`도 올린다. 통합 버전은 바뀐 문서 중 가장 큰 단계(MAJOR > MINOR > PATCH)를 따른다.
3. `migrations/v<새 버전>.md`를 쓴다. 수작업이 없으면 `- 수작업 항목 없음.`으로 시작한다.
4. `CHANGELOG.md`에 변경 내용을 쓴다.
5. 묶음을 만든다.

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-policy-bundle.ps1
   ```

6. 시험 프로젝트에서 미리 보기로 확인한다.

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File tools\policy-sync.ps1 -Source dist\policy-bundle-v<버전>.zip -Repo <프로젝트 경로> -DryRun
   ```

7. 커밋·push하고 릴리스를 만든다(`dist/`는 커밋하지 않는다).

   ```powershell
   gh release create v<버전> dist\policy-bundle-v<버전>.zip --title "v<버전>" --notes "CHANGELOG.md 참고"
   ```

- 발행된 릴리스의 묶음은 고치지 않는다. 내용이 바뀌면 새 버전으로 낸다.
