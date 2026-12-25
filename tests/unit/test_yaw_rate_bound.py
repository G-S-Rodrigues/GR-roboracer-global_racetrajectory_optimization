import numpy as np
import pytest

from global_racetrajectory_optimization.opt_mintime_traj.src.solver_options import (  # noqa: E501
    yaw_rate_bound,
)


def test_tumfork_1110_no_key_is_upstreams_half_pi():
    assert yaw_rate_bound({}) == 0.5 * np.pi


def test_tumfork_1110_the_key_gives_its_value():
    assert yaw_rate_bound({"omega_z_max": 12.0}) == 12.0


@pytest.mark.parametrize("value", [0, -1])
def test_tumfork_1110_a_non_positive_bound_is_refused_by_name(value):
    with pytest.raises(ValueError, match="omega_z_max"):
        yaw_rate_bound({"omega_z_max": value})
