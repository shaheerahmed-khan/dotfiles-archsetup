#!/usr/bin/env python3
"""Regression guard for the mastery port in bin/lab.

No third-party deps and no vault writes: it loads the engine as a module and
exercises only the pure functions whose thresholds must match the Windows
engine (lab/mastery.mjs).

Both entry points work, because both were being used:

    python3 tests/test_mastery.py     # CI, prints PASS/FAIL per case
    pytest tests/                     # previously collected *nothing*

The cases live in CASES so the two runners cannot drift apart: each pytest
function delegates to the same assertion the script checks.
"""
import importlib.machinery
import importlib.util
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ENGINE = ROOT / "bin" / "lab"

_CACHE = {}


def load_engine():
    """Import bin/lab as a module (it has no .py suffix, hence the loader)."""
    if "engine" not in _CACHE:
        loader = importlib.machinery.SourceFileLoader("lab_engine", str(ENGINE))
        spec = importlib.util.spec_from_loader("lab_engine", loader)
        mod = importlib.util.module_from_spec(spec)
        loader.exec_module(mod)
        _CACHE["engine"] = mod
    return _CACHE["engine"]


def build_cases(engine):
    """(name, actual, expected) — expected values are the Windows contract."""
    return [
        ("empty evidence scores 0", engine.score_evidence(0, 0, 0), 0),
        ("max evidence scores 100", engine.score_evidence(8, 4, 10), 100),
        ("weights are capped", engine.score_evidence(99, 99, 99), 100),
        ("100 score, 2 durable -> no level", engine.decide_level(1, 0, 100, 2), (1, 100, False)),
        ("100 score, 3 durable -> level up", engine.decide_level(1, 0, 100, 3), (2, 0, True)),
        ("level stops at L6", engine.decide_level(6, 0, 100, 9), (6, 100, False)),
        ("monotonic: hand-set progress survives", engine.decide_level(2, 50, 14, 0), (2, 50, False)),
    ]


# ── pytest entry points ───────────────────────────────────────────────
def test_thresholds_match_windows_contract():
    engine = load_engine()
    wrong = [(n, a, e) for n, a, e in build_cases(engine) if a != e]
    assert not wrong, "mastery thresholds drifted: " + "; ".join(
        f"{n}: got {a!r}, want {e!r}" for n, a, e in wrong
    )


def test_progress_never_exceeds_100():
    engine = load_engine()
    assert engine.decide_level(1, 100, 100, 0)[1] <= 100


# ── plain-python runner (what CI and humans use) ──────────────────────
def main() -> int:
    engine = load_engine()
    cases = [(name, actual == expected) for name, actual, expected in build_cases(engine)]
    cases.append(("progress never exceeds 100", engine.decide_level(1, 100, 100, 0)[1] <= 100))

    failed = 0
    for name, ok in cases:
        print(("PASS  " if ok else "FAIL  ") + name)
        failed += 0 if ok else 1
    print(f"\n{len(cases) - failed}/{len(cases)} passed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
