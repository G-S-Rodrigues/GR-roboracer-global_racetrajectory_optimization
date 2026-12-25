import numpy as np
import pytest

from global_racetrajectory_optimization.opt_mintime_traj.src.solver_options import (  # noqa: E501
    yaw_rate_bound,
)


def test_tumfork_1110_no_key_is_upstreams_half_pi():
    assert yaw_rate_bound({}) == 0.5 * np.pi


@pytest.mark.parametrize("value", [12, 12.0])
def test_tumfork_1110_the_key_gives_its_value(value):
    assert yaw_rate_bound({"omega_z_max": value}) == 12.0


@pytest.mark.parametrize("value", [0, -1, np.nan, np.inf, "12", None, True])
def test_tumfork_1110_a_bad_bound_is_refused_by_name_and_value(value):
    with pytest.raises(ValueError, match="omega_z_max") as err:
        yaw_rate_bound({"omega_z_max": value})
    assert repr(value) in str(err.value)
