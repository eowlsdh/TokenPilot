# Opus 구현 루프 시작 프롬프트 (TokenPilot Ledger v2 마감)

순서: ① Fable 세션에서 `docs/PLAN_PROMPT.md`의 블록을 붙여넣어 `docs/PLAN.md`를 만든다.
② 아래를 Opus 세션(또는 `/loop` 명령을 지원하는 하네스)에 넣는다.

## `/loop` 로 반복 실행할 때

```text
/loop docs/LOOP.md를 처음부터 읽고 그대로 따라 TokenPilot Ledger v2 마감을 한 반복 진행하세요. 상태는 docs/STATUS.md와 git에서 복원하고, 멈춤 조건이면 보고한 뒤 루프를 끝내세요.
```

## 한 번만 돌릴 때 (반복 예약 없이 1회)

```text
docs/LOOP.md를 처음부터 읽고 그대로 따라 TokenPilot Ledger v2 마감을 한 반복 진행하세요. 상태는 docs/STATUS.md와 git에서 복원하고, 멈춤 조건이면 보고한 뒤 끝내세요.
```

## 루프가 스스로 멈췄을 때 (재개용)

```text
docs/LOOP.md와 docs/STATUS.md를 다시 읽고, 멈춤 조건이 풀렸는지 먼저 확인한 뒤 다음 반복을 하나 진행하세요. 풀리지 않았으면 다시 보고하고 끝내세요.
```

## 참고

- 계획이 없거나 체크리스트가 비면 루프는 구현하지 않고 멈춘다. 그때는 Fable 계획 패스를 먼저 돌린다.
- 모델을 바꿔도 `docs/PLAN.md`, `docs/STATUS.md`, `docs/LOOP.md`, git만으로 이어진다.
- push·PR·App Store·번들 ID 변경은 승인 범위 밖이다(`docs/LOOP.md` 2절, `docs/HUMAN_GATES.md`).
