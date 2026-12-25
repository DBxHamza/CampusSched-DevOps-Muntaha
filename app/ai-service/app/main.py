"""Demo edition of the solver service: only the health check is real.

The production timetable solver is not part of this edition.
"""

import hmac
import os

from fastapi import FastAPI, Header, HTTPException

app = FastAPI(title="CampusSched solver (demo edition)")


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/solve")
def solve(x_ai_key: str | None = Header(default=None)) -> dict[str, str]:
    expected = os.environ.get("AI_SERVICE_KEY", "").strip()
    if expected and not hmac.compare_digest((x_ai_key or "").encode(), expected.encode()):
        raise HTTPException(status_code=401, detail="Missing or wrong X-AI-Key")
    return {"status": "demo edition: the real solver is not included"}
