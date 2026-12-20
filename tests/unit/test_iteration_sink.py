"""TUMFORK-1090: iteration_sink through the min-curv IQP (one record per QP)."""

import numpy as np
import trajectory_planning_helpers as tph

from global_racetrajectory_optimization.trajectory_optimizer import (
    trajectory_optimizer,
)

# make_oval.INI_F1TENTH_GYM_LIMITS: optim_opts_mincurv
ITERS_MIN = 5
CURV_ERROR_ALLOWED = 0.1


def _run(case, **kwargs):
    return trajectory_optimizer(
        case["inputs"], case["track"], "mincurv_iqp", 0.4, False, **kwargs
    )


def _assert_outputs_equal(a, b):
    assert len(a) == len(b)
    for x, y in zip(a, b):
        np.testing.assert_array_equal(np.asarray(x), np.asarray(y))


def test_tumfork_1090_sink_gets_one_record_per_qp(oval_case, monkeypatch):
    qps = []
    real = tph.opt_min_curv.opt_min_curv

    def counting(*args, **kwargs):
        out = real(*args, **kwargs)
        qps.append(out[1])
        return out

    monkeypatch.setattr(tph.opt_min_curv, "opt_min_curv", counting)
    records = []
    _run(oval_case, iteration_sink=records.append)

    assert len(qps) >= ITERS_MIN
    assert len(records) == len(qps)
    assert [r["iter"] for r in records] == list(range(1, len(qps) + 1))
    for r, err in zip(records, qps):
        assert set(r) == {"stage", "iter", "xy", "kappa", "curv_error_max"}
        assert r["stage"] == "mincurv"
        n = r["xy"].shape[0]
        assert r["xy"].shape == (n, 2) and n > 10
        assert r["kappa"].shape == (n,)
        assert np.all(np.isfinite(r["xy"])) and np.all(np.isfinite(r["kappa"]))
        assert isinstance(r["curv_error_max"], float)
        assert r["curv_error_max"] == err
    # the last record is the final iteration: the first to meet the stop rule
    stops = [
        r["iter"] >= ITERS_MIN and r["curv_error_max"] <= CURV_ERROR_ALLOWED
        for r in records
    ]
    assert stops[-1] and not any(stops[:-1])


def test_tumfork_1090_none_and_sink_leave_outputs_unchanged(oval_case):
    plain = _run(oval_case)
    with_none = _run(oval_case, iteration_sink=None)
    records = []
    with_sink = _run(oval_case, iteration_sink=records.append)
    assert records
    _assert_outputs_equal(plain, with_none)
    _assert_outputs_equal(plain, with_sink)


def test_tumfork_1090_plain_mincurv_emits_nothing(oval_case):
    records = []
    trajectory_optimizer(
        oval_case["inputs"],
        oval_case["track"],
        "mincurv",
        0.4,
        False,
        iteration_sink=records.append,
    )
    assert records == []
