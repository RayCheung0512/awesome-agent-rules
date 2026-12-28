# Before and After: Illustrative Examples

These are hand-written teaching illustrations, not controlled benchmark results or evidence of how a named model will behave. Each "before" side imagines a 300-line enterprise-style prompt and a typical overbuilt result; only a relevant excerpt is shown. Each "after" side shows the response this repository's instructions are intended to encourage. We have not measured a before/after effect here. The "before" prompt is hypothetical and would cost context on every turn; the actual generated rules remain within the documented line and word budgets.

## 1. React: two updates, one stale value

**Existing code**

```tsx
import { useState } from "react";

function PairButton() {
  const [count, setCount] = useState(0);

  function addPair() {
    setCount(count + 1);
    setCount(count + 1);
  }

  return <button onClick={addPair}>Add pair: {count}</button>;
}
```

**Task:** Pressing "Add pair" should increase the count by two, but it only adds one. Fix the bug.

### Before (illustrative): bloated prompt, speculative abstraction

> Excerpt from the 300-line prompt: "You are a world-class principal engineer. Think step by step and build a production-grade, future-proof solution. Apply SOLID and clean architecture. Add reusable abstractions for state management, error handling, logging, and testing. Include comprehensive comments and documentation for every export."

An illustrative overbuilt result could replace the component state with a reducer, an event history, a custom hook, and two memoization layers:

```diff
+// src/state/usePairCounter.ts
+import { useCallback, useMemo, useReducer } from "react";
+
+type Action = { type: "increment" } | { type: "reset" };
+interface State { count: number; history: number[]; }
+
+function reducer(state: State, action: Action): State {
+  const count = action.type === "reset" ? 0 : state.count + 1;
+  return { count, history: [...state.history, count] };
+}
+
+export function usePairCounter(initialCount = 0) {
+  const [state, dispatch] = useReducer(reducer, {
+    count: initialCount,
+    history: [initialCount],
+  });
+  const increment = useCallback(() => dispatch({ type: "increment" }), []);
+  const reset = useCallback(() => dispatch({ type: "reset" }), []);
+  return useMemo(() => ({ ...state, increment, reset }), [state, increment, reset]);
+}
```

```diff
 // src/PairButton.tsx
-import { useState } from "react";
+import { usePairCounter } from "./state/usePairCounter";
 
 function PairButton() {
-  const [count, setCount] = useState(0);
-
-  function addPair() {
-    setCount(count + 1);
-    setCount(count + 1);
-  }
+  const { count, increment } = usePairCounter();
 
-  return <button onClick={addPair}>Add pair: {count}</button>;
+  return (
+    <button onClick={() => { increment(); increment(); }}>
+      Add pair: {count}
+    </button>
+  );
 }
```

In this illustration, the bug would be gone, but one arithmetic mistake would now own a new module, a reducer, an unconsumed history and reset API, and memoization that serves no measured cost. Every future reader would pay for that extra context.

### After (illustrative): universal base plus task prompt, smallest coherent fix

Load [`base-universal.md`](../base-universal.md) and [`fix-bug-minimal-diff.md`](../prompts/fix-bug-minimal-diff.md), then send only the task. The prompt requires reproduction, a root-cause statement, the smallest failing-path edit, and targeted proof. A response following that instruction would replace both stale reads with one functional update:

```diff
-    setCount(count + 1);
-    setCount(count + 1);
+    setCount(current => current + 2);
```

Add the focused regression test:

```diff
+it("adds two when Add pair is pressed", () => {
+  render(<PairButton />);
+  fireEvent.click(screen.getByRole("button", { name: /add pair/i }));
+  expect(screen.getByRole("button", { name: /add pair/i })).toHaveTextContent("Add pair: 2");
+});
```

Intended result: one production line changed, one regression test added, no new module or exported API. This remains a hand-written illustration, not a measured result from the pilot evaluation.

## 2. Python: Z timestamps on the minimum supported version

**Existing project constraint and code**

```toml
# pyproject.toml
requires-python = ">=3.10"
```

```python
# timekit/__init__.py
from datetime import datetime

def parse_utc(value: str) -> datetime:
    return datetime.fromisoformat(value)
```

**Task:** `parse_utc` must accept `2026-01-15T12:00:00Z` on every supported Python version.

### Before (illustrative): bloated prompt, unavailable APIs and a new dependency

> Excerpt from the 300-line prompt: "Act as a Python 3.12 staff engineer. Use the newest language features, a typed domain model, and a mature validation library. Build an extensible timestamp abstraction with comprehensive validation, logging, and documentation for future formats."

An illustrative overbuilt result reaches for Python 3.11+ APIs and a new package:

```diff
+# timekit/models.py
+from datetime import UTC, datetime
+from enum import StrEnum
+
+from pydantic import BaseModel, field_validator
+
+class TimestampKind(StrEnum):
+    UTC = "utc"
+
+class ParsedTimestamp(BaseModel):
+    kind: TimestampKind = TimestampKind.UTC
+    value: datetime
+
+    @field_validator("value", mode="before")
+    @classmethod
+    def parse_utc(cls, raw: str) -> datetime:
+        parsed = datetime.fromisoformat(raw)
+        if parsed.tzinfo is None:
+            raise ValueError("timezone required")
+        return parsed.astimezone(UTC)
```

In this illustration, the module raises `ImportError` on the supported Python 3.10 runtime because `datetime.UTC` and `StrEnum` arrived in Python 3.11. The underlying `datetime.fromisoformat` call also rejects the `Z` suffix there, so the added `pydantic` dependency and new public model would not even solve the task.

### After (illustrative): universal base plus task prompt, version-checked fix

Load [`base-universal.md`](../base-universal.md) and [`no-invented-apis.md`](../prompts/no-invented-apis.md), then send only the task. The prompt requires exact-version evidence for every import and signature. A response following it would check the supported Python version, confirm standard-library behavior, and avoid an unnecessary package:

```diff
 from datetime import datetime
 
 
 def parse_utc(value: str) -> datetime:
-    return datetime.fromisoformat(value)
+    if value.endswith("Z"):
+        value = f"{value[:-1]}+00:00"
+    return datetime.fromisoformat(value)
```

Add the focused regression test:

```diff
+from datetime import timedelta
+
+from timekit import parse_utc
+
+
+def test_parse_utc_accepts_z_suffix():
+    parsed = parse_utc("2026-01-15T12:00:00Z")
+    assert parsed.utcoffset() == timedelta(0)
```

Intended result: no new dependency, no import error on Python 3.10, and a focused test for the exact input that failed. This remains a hand-written illustration, not a measured result from the pilot evaluation.
