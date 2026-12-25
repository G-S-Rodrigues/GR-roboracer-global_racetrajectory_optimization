*** Settings ***
Library     tumfork_keywords.keywords
Library     OperatingSystem
Library     Collections

*** Variables ***
${WORK}             ${OUTPUT DIR}/mintime-work

*** Keywords ***
Solve The Seeded Oval
    [Arguments]    ${name}    ${omega_z_max}=${None}    ${clockwise}=${False}
    ${case} =    Make Oval Mintime Case    ${WORK}/oval-4070-${name}    ${omega_z_max}    ${clockwise}
    Remove Directory    ${WORK}/export-4070-${name}    recursive=True
    ${before} =    Snapshot Package Outputs
    ${r} =    Run Mintime Solve    ${case}    ${WORK}/4070-${name}.npz    ${WORK}/export-4070-${name}
    ...    timeout=1500    seed=True    threads=1    mu_init=1e-3
    Should Be Equal As Integers    ${r}[rc]    0    ${r}[stderr]
    Should Be Equal    ${r}[status][status]    Solve_Succeeded
    Package Outputs Should Be Unchanged    ${before}
    RETURN    ${r}

*** Test Cases ***
TUMFORK-4040 a cold min-time solve with a wall limit stops, saves state and says so
    [Documentation]    max_wall_time_s=20 on the Spielberg gym 0.40 fixture:
    ...    MintimeNotConverged (exit 1), solver_status.json says stopped_wall_time
    ...    with a wall time counted from the solver call, and the three state files
    ...    hold nx + N*24 values.
    [Tags]    fast
    ${case} =    Make Gym Case    ${WORK}/gym
    Remove Directory    ${WORK}/export-4040    recursive=True
    ${before} =    Snapshot Package Outputs
    ${r} =    Run Mintime Solve    ${case}    ${WORK}/4040.npz    ${WORK}/export-4040
    ...    timeout=900    max_wall_time_s=20
    Log    setup+solve wall ${r}[wall_s] s
    Should Be Equal As Integers    ${r}[rc]    1    ${r}[stderr]
    Should Contain    ${r}[stdout]    MINTIME_NOT_CONVERGED
    Should Be Equal    ${r}[status][status]    stopped_wall_time
    Should Be True    ${r}[status][wall_time_s] <= 30
    FOR    ${name}    IN    w0    lam_x0
        ${n} =    Evaluate    len(open($r['state_dir'] + '/' + $name + '.csv').read().split())
        Should Be Equal As Integers    ${{(${n} - 5) % 24}}    0
    END
    File Should Exist    ${r}[state_dir]/lam_g0.csv
    Package Outputs Should Be Unchanged    ${before}

TUMFORK-4050 resume from the saved state starts nearer the saved objective than a cold start
    [Documentation]    From 4040's state, solver_status.json records x0_source
    ...    warm_start_dir and iteration 0 starts nearer the objective saved at the
    ...    stop than a cold start's iteration 0 does (the bound push moves x, so
    ...    equality is not expected).
    [Tags]    fast
    ${have} =    Run Keyword And Return Status    File Should Exist    ${WORK}/export-4040/mintime/w0.csv
    Run Keyword If    not ${have}    Fail    no saved state: run TUMFORK-4040 first
    ${saved} =    Get File    ${WORK}/export-4040/mintime/solver_status.json
    ${cold} =    Evaluate    json.loads($saved)    json
    ${case} =    Make Gym Case    ${WORK}/gym
    ${before} =    Snapshot Package Outputs
    ${r} =    Run Mintime Solve    ${case}    ${WORK}/4050.npz    ${WORK}/export-4050
    ...    timeout=900    warm_start_dir=${WORK}/export-4040/mintime    max_iter=5
    Should Be Equal    ${r}[status][x0_source]    warm_start_dir
    ${saved_f} =    Set Variable    ${cold}[objective]
    ${d_warm} =    Evaluate    abs(${r}[status][iteration0_objective] - ${saved_f})
    ${d_cold} =    Evaluate    abs(${cold}[iteration0_objective] - ${saved_f})
    Should Be True    ${d_warm} < ${d_cold}    warm ${d_warm} vs cold ${d_cold}

TUMFORK-4030 seeded min-time on Spielberg gym 0.40 reproduces S1c
    [Documentation]    R-SEED settings (mu_init 1e-3, seed, 3 threads): Optimal,
    ...    lap 32.3328 +- 1e-3 s (closed TUM lap), closure < 1e-4, solver_status.json written.
    ...    The iteration count is recorded in the log (S1c took 1715).
    [Tags]    heavy
    ${case} =    Make Gym Case    ${WORK}/gym
    Remove Directory    ${WORK}/export-4030    recursive=True
    ${before} =    Snapshot Package Outputs
    ${r} =    Run Mintime Solve    ${case}    ${WORK}/4030.npz    ${WORK}/export-4030
    ...    timeout=7200    seed=True    mu_init=1e-3
    Should Be Equal As Integers    ${r}[rc]    0    ${r}[stderr]
    Log    iterations ${r}[status][iterations], solve wall ${r}[status][wall_time_s] s
    Should Be Equal    ${r}[status][status]    Solve_Succeeded
    # Reference 32.3328 s: TUM's closed lap, ruling 2026-10-25. The harness lap
    # that gave 32.3268 (STEP1/solve3.py:147, an open left Riemann sum over the
    # 3387-row post line) omitted the closing element, 0.1 m / 16.2 m/s = 6.2e-3 s.
    Should Be True    abs(${r}[arrays][lap_time] - 32.3328) <= 1e-3
    ${c} =    Closure Error    ${r}
    Should Be True    ${c} < 1e-4    closure ${c}
    # Past the last NLP node the exported speed used to sit flat, then jump to
    # v[0] at the wrap: |ax| 4.86x the limit across the seam (last two rows; 8F2).
    ${last}    ${peak} =    Ax Ratios    ${r}    ${case}
    Log    |ax|/limit: seam ${last}, max over the lap ${peak}
    Should Be True    ${last} <= 1    seam |ax| ${last}x the limit
    Should Be True    ${peak} <= 1    peak |ax| ${peak}x the limit
    Create File    ${WORK}/4030.lap    ${r}[arrays][lap_time]
    Package Outputs Should Be Unchanged    ${before}

TUMFORK-4020 seeded min-time on the oval converges and its s closes
    [Documentation]    The oval, seeded from its own min-curv line at mu_init 1e-3:
    ...    exit 0, Solve_Succeeded, closure < 1e-4, and no outputs/ in the package.
    [Tags]    fast
    ${case} =    Make Oval Mintime Case    ${WORK}/oval
    Remove Directory    ${WORK}/export-4020    recursive=True
    ${before} =    Snapshot Package Outputs
    ${r} =    Run Mintime Solve    ${case}    ${WORK}/4020.npz    ${WORK}/export-4020
    ...    timeout=1500    seed=True    mu_init=1e-3
    Should Be Equal As Integers    ${r}[rc]    0    ${r}[stderr]
    Log    iterations ${r}[status][iterations], solve wall ${r}[status][wall_time_s] s, total ${r}[wall_s] s
    Should Be Equal    ${r}[status][status]    Solve_Succeeded
    ${c} =    Closure Error    ${r}
    Should Be True    ${c} < 1e-4    closure ${c}
    # seam and whole-lap |ax| within the limits (clamped speed was 2.19x here)
    ${seam}    ${peak} =    Ax Ratios    ${r}    ${case}
    Log    |ax|/limit: seam ${seam}, max over the lap ${peak}
    Should Be True    ${seam} <= 1    seam |ax| ${seam}x the limit
    Should Be True    ${peak} <= 1    peak |ax| ${peak}x the limit
    Package Outputs Should Be Unchanged    ${before}

TUMFORK-4060 an iteration sink is read-only and gets one record per IPOPT iteration
    [Documentation]    4020's seeded oval, solved twice in this test (OPENBLAS_NUM_THREADS=1,
    ...    the condition for bitwise equality): without a sink, then with one writing JSONL.
    ...    Same iteration count, byte-identical <export>/mintime CSVs and equal arrays;
    ...    records = iterations + 1 (IPOPT reports iteration 0), iter 0..iterations,
    ...    each with xy (N, 2) and v (N,).
    [Tags]    fast
    ${case} =    Make Oval Mintime Case    ${WORK}/oval
    Remove Directory    ${WORK}/export-4060-plain    recursive=True
    Remove Directory    ${WORK}/export-4060-sink    recursive=True
    Remove File    ${WORK}/4060.jsonl
    ${before} =    Snapshot Package Outputs
    ${plain} =    Run Mintime Solve    ${case}    ${WORK}/4060-plain.npz    ${WORK}/export-4060-plain
    ...    timeout=1500    seed=True    threads=1    mu_init=1e-3
    Should Be Equal As Integers    ${plain}[rc]    0    ${plain}[stderr]
    ${sunk} =    Run Mintime Solve    ${case}    ${WORK}/4060-sink.npz    ${WORK}/export-4060-sink
    ...    timeout=1500    seed=True    threads=1    sink_jsonl=${WORK}/4060.jsonl    mu_init=1e-3
    Should Be Equal As Integers    ${sunk}[rc]    0    ${sunk}[stderr]
    ${n} =    Set Variable    ${sunk}[status][iterations]
    Should Be Equal As Integers    ${n}    ${plain}[status][iterations]
    Should Be Equal    ${sunk}[status][status]    Solve_Succeeded
    ${csvs} =    Mintime Csvs Should Be Identical    ${WORK}/export-4060-plain    ${WORK}/export-4060-sink
    FOR    ${k}    IN    traj    bound1    bound2    lap_time
        ${same} =    Evaluate    numpy.array_equal($plain['arrays'][$k], $sunk['arrays'][$k])    numpy
        Should Be True    ${same}    ${k} differs
    END
    ${recs} =    Read Sink Records    ${WORK}/4060.jsonl
    ${count} =    Get Length    ${recs}
    Log    iterations ${n}, sink records ${count}, identical ${csvs}
    Should Be Equal As Integers    ${count}    ${{int($n) + 1}}
    ${iters} =    Evaluate    [r['iter'] for r in $recs]
    Should Be Equal    ${iters}    ${{list(range(int($n) + 1))}}
    Package Outputs Should Be Unchanged    ${before}

TUMFORK-4070 the yaw-rate bound is an option that defaults to pi/2
    [Documentation]    The seeded oval (OPENBLAS_NUM_THREADS=1). No omega_z_max key and an
    ...    explicit pi/2 give byte-identical <export>/mintime CSVs. With the bound at 0.8 x
    ...    the default solve's peak yaw rate, the exported states stay within it (1e-5,
    ...    states.csv has 5 decimals) and the lap is slower. Clockwise with 12.0, the peak
    ...    magnitude passes pi/2 + 0.1, so the negative bound takes the option too.
    [Tags]    fast
    ${default} =    Solve The Seeded Oval    default
    ${half_pi} =    Evaluate    math.pi / 2    math
    ${explicit} =    Solve The Seeded Oval    half-pi    ${half_pi}
    ${csvs} =    Mintime Csvs Should Be Identical    ${WORK}/export-4070-default    ${WORK}/export-4070-half-pi
    ${peak} =    Peak Yaw Rate    ${WORK}/export-4070-default
    ${bound} =    Evaluate    0.8 * ${peak}
    ${bounded} =    Solve The Seeded Oval    bounded    ${bound}
    ${bounded_peak} =    Peak Yaw Rate    ${WORK}/export-4070-bounded
    Log    identical ${csvs}; default peak ${peak} rad/s, lap ${default}[arrays][lap_time] s; bound ${bound} rad/s, peak ${bounded_peak} rad/s, lap ${bounded}[arrays][lap_time] s
    Should Be True    ${bounded_peak} <= ${bound} + 1e-5    peak ${bounded_peak} over the bound ${bound}
    Should Be True    ${bounded}[arrays][lap_time] > ${default}[arrays][lap_time]
    Solve The Seeded Oval    clockwise    ${12.0}    clockwise=${True}
    ${right_peak} =    Peak Yaw Rate    ${WORK}/export-4070-clockwise
    Log    clockwise, bound 12.0: peak ${right_peak} rad/s
    Should Be True    ${right_peak} > math.pi / 2 + 0.1    clockwise peak ${right_peak} is held near pi/2

TUMFORK-4050h resume from 4030's converged state converges to the same lap
    [Documentation]    From 4030's saved state, warm_start_dir: same lap (1e-6),
    ...    iterations <= 1188, which is 2x the 594 measured once in gr-tum-dev on 2026-10-25
    ...    (TUM's default warm start pushes bounds and mu by 1e-3, so a resume is not instant).
    [Tags]    heavy
    ${case} =    Make Gym Case    ${WORK}/gym
    Remove Directory    ${WORK}/export-4050h    recursive=True
    ${before} =    Snapshot Package Outputs
    ${r} =    Run Mintime Solve    ${case}    ${WORK}/4050h.npz    ${WORK}/export-4050h
    ...    timeout=3600    warm_start_dir=${WORK}/export-4030/mintime
    Should Be Equal As Integers    ${r}[rc]    0    ${r}[stderr]
    Log    resume iterations ${r}[status][iterations], lap ${r}[arrays][lap_time]
    Should Be Equal    ${r}[status][x0_source]    warm_start_dir
    ${ref} =    Get File    ${WORK}/4030.lap
    Should Be True    abs(${r}[arrays][lap_time] - ${ref}) <= 1e-6
    Should Be True    ${r}[status][iterations] <= 1188    2x the measured 594
