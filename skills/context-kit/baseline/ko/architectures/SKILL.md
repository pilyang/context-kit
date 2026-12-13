---
name: architectures
description: >
  {{fill:project | 프로젝트 이름과 무엇인지를 몇 단어로}} 의 현재 구조 — 컴포넌트 경계,
  {{fill:main-flow | 주요 흐름을 몇 단어로, 예: "키 입력에서 실행까지의 흐름"}}, 불변식 — 를
  기록하고 최신으로 유지하는 skill. references/ 에 구조 문서를 나누어 두고 필요한 문서만 읽는다.
  Use whenever: (1) 구조·흐름 파악이 필요할 때 —
  {{fill:ask-phrases | 이 사용자가 구조를 물을 때 실제로 하는 말 2~3개, 따옴표로, 사용자의 언어로}} —
  코드를 뒤지기 전에 references 를 먼저 본다;
  (2) 구조에 영향을 주는 코드 작업을 시작하거나 마쳤을 때 —
  {{fill:components | 이 프로젝트의 컴포넌트 4~8개, 코드에서 쓰는 이름으로}}: 타입·모듈 추가·이동·삭제,
  컴포넌트 사이 계약 변경, 의존성 추가 — 시작 전에 관련 문서를 읽고
  작업을 마친 같은 턴에 문서를 갱신한다. 사용자가 "architecture" 라고 말하지 않아도 해당한다;
  (3) 명시 요청 — {{fill:explicit-phrases | 1~2개 문구, 예: "구조 문서 확인", 사용자의 언어로}}.
  결정의 근거는 decisions skill<!-- if:plans -->, 진행 중인 작업은 plans skill<!-- /if --> 이 담당한다.
metadata:
  context-kit-baseline: "{{adjust:baseline-version | baseline/VERSION 의 값}}"
  context-kit-language: "{{adjust:language | 언어 코드, 예: en, ko}}"
---

# Architectures — 현재 구조의 단일 소스

<!-- id:arch.purpose -->
목적: 구조 문서가 항상 코드의 현재 상태를 반영한다.
낡은 문서는 잘못된 전제로 작업하게 만든다. 그래서 적게 기록하고 기록한 것은 확실히 최신으로 유지한다.

역할 분담:
- 이 skill: "지금 구조가 어떤가" — 현재 상태만
- decisions skill: "왜 그렇게 정했는가" — 무게 있는 결정은 그쪽에 있고 여기서는 링크한다
<!-- if:plans -->
- plans skill: "지금 무엇을 하는 중인가"
<!-- /if -->
- {{fill:instruction-file | 이 저장소의 agent 지시 파일, 예: CLAUDE.md 또는 AGENTS.md}}: 명령, 컨벤션, 항상 지켜야 하는 규칙. 여기에 옮겨 적지 않는다

## 기록 기준

<!-- id:arch.threshold -->
판정: "코드 1~2개 파일을 5분 읽어서 알 수 있는가?" 알 수 있으면 코드가 곧 문서다.

기록한다:
- 여러 파일·모듈에 걸친 흐름 — {{fill:flow-example | 이 프로젝트의 주요 흐름을 실제 이름의 연쇄로}}
- 컴포넌트 경계와 외부 접점 — {{fill:boundary-example | 이 프로젝트 컴포넌트 사이의 계약과, 프로젝트가 닿는 외부 시스템}}
- 어기면 조용히 깨지는 불변식 — {{fill:invariant-example | 이 프로젝트의 실제 불변식 하나}}
- why 노트 — 되돌릴 위험이 있거나 코드에 안 보이는 제약이 근거일 때, 해당 구조 옆에 1~3줄

코드에 맡긴다: 함수 시그니처, 단일 파일 내부 로직, 디렉터리 트리{{fill:left-to-code | 이 프로젝트에 이미 단일 소스가 있는 목록을 더, 각각 그 소스를 밝혀서, 예: "키 매핑 전수(픽스처 테스트가 단일 소스)". 값은 쉼표와 공백으로 시작한다; 없으면 생략}}.

<!-- id:arch.overview -->
`references/overview.md` 는 진입점이다. 전체를 컴포넌트 수준에서 보여주고 상세는 개별 reference 로 나눈다.

## 작성 규칙

<!-- id:arch.writing -->
<!-- if:non-english -->
- {{fill:language-rule | 문서 언어를 밝히고, 기술 용어, 타입·함수 이름, 코드는 원래 형태를 유지한다고 적는다}}
<!-- /if -->
- 흐름·관계가 노드 3개 이상이면 mermaid, 같은 속성 축의 나열은 표, 산문은 why 노트와 불변식 설명에만
- 다이어그램·표에 담은 내용은 산문으로 반복하지 않는다
- bullet 한 항목 = 한 줄
- 문서당 200줄 이내. 넘으면 먼저 "코드에 맡긴다" 항목이 섞였는지 확인하고, 덜어내거나 주제를 나눈다
- reference 하나는 작업 하나가 통째로 읽는 단위다. 따로 읽히는 주제 여럿이 한 파일에 모이면 나눈다
- 현재 상태만 쓴다. 이전 값, 변경 이력, 마일스톤 경위는 git 이 보존한다
- 아직 구현되지 않은 설계는 `(예정)` 으로 표시한다
- 구조가 사라지면 붙어 있던 why 노트도 함께 지운다
- 결정 문서가 있는 근거는 why 노트 1~3줄 + 링크까지만 쓴다. 결정 문서의 본문을 반복하지 않는다

## 읽기 — 구조 파악이 필요할 때

<!-- id:arch.reading -->
1. 아래 Reference 표에서 관련 문서만 골라 읽는다. 전부 읽지 않는다
2. 문서가 마지막으로 바뀐 커밋 이후 `paths` 에 커밋이 있는지로 최신성을 판정한다. 기준 커밋은 문서에 적지 않고 git 에서 얻는다:
   ```bash
   git log --oneline $(git log -1 --format=%h -- <문서 경로>)..HEAD -- <paths...>
   ```
   - 출력 없음: 최신이다. 그대로 쓴다
   - 출력 있음: 그 커밋이 문서와 어긋나면 먼저 갱신한 뒤 쓴다. 어긋남이 없으면 frontmatter 의 `last-verified` 만 오늘로 올린다 (문서가 바뀌어야 기준 커밋이 앞으로 간다)
   - 문서가 아직 커밋되지 않음: 판정할 수 없다. 이 명령은 어느 쪽이든 아무것도 출력하지 않는다. 검증되지 않은 문서로 보고 코드와 대조한다
3. 문서에 없는 질문이면 코드를 읽어 답하고, 기록 기준에 맞으면 새 reference 로 남긴다
4. 읽은 불변식·계약을 따른다. 따를 수 없으면 그것은 구조를 바꾸는 일이다. 사용자에게 알리고, decisions skill 의 표에 걸리는 결정이 있는지 먼저 본다

## 갱신 — 구조가 바뀌었을 때

<!-- id:arch.updating -->
구조에 영향을 주는 작업을 마친 같은 턴에:

1. 영향받는 reference 를 갱신한다. 새 영역이면 `references/_template.md` 를 복사해 `references/<kebab-case-slug>.md` 로 만들고 아래 표에 행을 추가한다
2. `last-verified` 를 오늘 날짜로 올린다 (`date +%Y-%m-%d`)
3. 컴포넌트 수준에 영향이 있으면 `overview.md` 도 갱신한다
4. 무게 있는 결정이 포함되면 decisions skill 의 절차(제안 → 승인)를 따르고 why 노트에서 링크한다. 결정 기록이 없어도 구조 문서는 갱신한다

<!-- id:arch.commit -->
<!-- variant:doc-commit=same-commit -->
문서 갱신은 코드 변경과 같은 커밋(PR)에 넣는다. 같은 커밋이면 그 커밋이 기준 커밋이 되어 최신성 판정에 걸리지 않는다. 오타 수정처럼 문서만 고치는 커밋도 기준 커밋을 옮기므로, 그때 `paths` 의 코드와 어긋남이 없는지 함께 확인한다.
<!-- variant:doc-commit=after-merge -->
문서 갱신은 코드 변경과 같은 커밋(PR)에 넣는다. 구현을 별도 branch 나 worktree 의 워커에 맡긴 경우에는 조율 세션이 그 작업을 머지한 직후 구조 문서를 한 커밋으로 갱신한다. 그 커밋 전까지 머지된 코드에 최신성 판정이 걸리는 것은 맞는 동작이다. 오타 수정처럼 문서만 고치는 커밋도 기준 커밋을 옮기므로, 그때 `paths` 의 코드와 어긋남이 없는지 함께 확인한다.
<!-- /variant -->

## 명시 호출

<!-- id:arch.explicit -->
사용자가 이 skill 을 이름으로 호출했을 때:

- 덧붙인 말 없음: 모든 reference 에 위 `git log` 판정을 돌려 상태를 표로 보고한다. 갱신은 사용자 확인 후 한다
- `update` 또는 영역 지정: 해당 문서를 검증하고 바로 갱신한다

## Reference 문서 형식

<!-- id:arch.paths -->
`references/_template.md` 를 복사해 시작한다. `paths` 는 문서가 실제로 설명하는 코드 경로만 넣는다. 넓게 잡으면 무관한 커밋마다 검증이 걸려 판정이 무의미해진다. `overview.md` 는 예외다. `paths` 는 문서가 이름을 든 컴포넌트의 최상위 소스 디렉터리이고, 여기서의 검증은 컴포넌트나 전체 흐름이 바뀌었는지만 본다.

## 프로젝트 조정

<!-- id:arch.adjustments -->
이 파일의 규칙을 바꾸면 무엇을 왜 바꿨는지 여기에 적는다. 여기에 적은 내용이 위 규칙보다 우선한다.

<!-- if:non-english -->
- 용어: {{fill:glossary | "why note", "reference", "invariant", "planned" 에 대해 이 언어로 고른 말. 이후 문서가 같은 말을 쓰도록}}
<!-- /if -->
<!-- if:empty-repo -->
- 아직 구조가 없다. 여러 파일에 걸친 첫 코드가 들어오면: `references/_template.md` 를 복사해 `references/overview.md` 를 쓰고(전체 흐름은 다이어그램, 컴포넌트는 표, 불변식은 코드에서 확인한 것만) Reference 표에 행을 추가한다; 위 "기록한다" 목록에서 예시가 없는 항목 끝에 " — <코드의 실제 예시>" 를 붙인다; 템플릿의 `paths` 줄은 자리표시를 남기고 "예: <실제 디렉터리>" 를 덧붙인다; 이 skill 의 description 에서 흐름과 컴포넌트를, decisions skill 의 description 에서 영역을 일반적으로 적은 문구를 실제 이름으로 바꾸고 두 description 을 사용자에게 보여준다; 그리고 이 줄과, Reference 표 위에서 여기를 가리키는 문장과, 지침 파일 워크플로 절의 해당 줄을 지운다
<!-- /if -->

## Reference 표

<!-- id:arch.table -->
행은 문서가 추가·삭제·이름 변경될 때만 바꾼다. 내용은 문서가 다루는 주제 한 줄이다. 구현 상태와 코드 경로는 넣지 않는다 (경로는 각 문서 frontmatter 의 `paths`).

<!-- if:empty-repo -->
첫 구조가 생기기 전까지 표는 비어 있다. "프로젝트 조정" 의 메모를 본다.

<!-- /if -->
| 문서 | 다루는 주제 |
|---|---|
| [overview.md](references/overview.md) | {{fill:overview-topic \| 한 줄: 전체 흐름과 컴포넌트}} |
