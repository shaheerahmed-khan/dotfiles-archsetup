#!/usr/bin/env python3
"""Regression guard for the mastery port in bin/lab.

No third-party deps and no vault writes: it loads the engine as a module and
exercises only the pure functions whose thresholds must match the Windows
engine (lab/mastery.mjs). Run: python3 tests/test_mastery.py
"""
import importlib.machinery
import importlib.util
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ENGINE = ROOT / "bin" / "lab"


def load_engine():
    loader = importlib.machinery.SourceFileLoader("lab_engine", str(ENGINE))
    spec = importlib.util.spec_from_loader("lab_engine", loader)
    mod = importlib.util.module_from_spec(spec)
    loader.exec_module(mod)
    return mod


def main() -> int:
    engine = load_engine()
    cases = [
        ("empty evidence scores 0", engine.score_evidence(0, 0, 0) == 0),
        ("max evidence scores 100", engine.score_evidence(8, 4, 10) == 100),
        ("weights are capped", engine.score_evidence(99, 99, 99) == 100),
        ("100 score, 2 durable -> no level", engine.decide_level(1, 0, 100, 2) == (1, 100, False)),
        ("100 score, 3 durable -> level up", engine.decide_level(1, 0, 100, 3) == (2, 0, True)),
        ("level stops at L6", engine.decide_level(6, 0, 100, 9) == (6, 100, False)),
        ("monotonic: hand-set progress survives", engine.decide_level(2, 50, 14, 0) == (2, 50, False)),
        ("progress never exceeds 100", engine.decide_level(1, 100, 100, 0)[1] <= 100),
    ]
    failed = 0
    for name, ok in cases:
        print(("PASS  " if ok else "FAIL  ") + name)
        failed += 0 if ok else 1
    print(f"\n{len(cases) - failed}/{len(cases)} passed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
