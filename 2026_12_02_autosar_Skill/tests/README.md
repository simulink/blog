# Central Door Locking validation

The suite now runs **21 tests**: the 19 original scenarios below, plus parameterized key-fob distance boundaries at 2 and 8 m. These tests override the SWC model-workspace `CDL_KeyProximity_m` using `SimulationInput` and a copied parameter object, preserving the 5 m default. See [configuring key-fob distance](../docs/KeyFobDistance.md).

With the project open, run from the workspace root in MATLAB R2026b with Simulink, Stateflow, AUTOSAR Blockset, and Simulink Test:

```matlab
suite = matlab.unittest.TestSuite.fromProject(currentProject);
results = run(suite);
assertSuccess(results);
```

[`tests.CentralDoorLockingTest`](../+tests/CentralDoorLockingTest.m) inherits from `matlab.unittest.TestCase` and exposes all 19 original scenarios as named test methods. `matlab.toml` registers `+tests` as a test folder, which enables project discovery for this TOML project. The class also carries the `Test` classification label. Its namespace keeps MATLAB's automatic test-folder fixture at the workspace root. It uses the registered CDL_MIL_Harness to simulate the actual CentralDoorLocking_SWC model. Shared setup validates the AUTOSAR model and opens the harness; teardown closes models opened by the suite. The reinitialization test first runs an unlock scenario itself, so it also works in isolation.

To select one test with the framework:

```matlab
suite = matlab.unittest.TestSuite.fromProject(currentProject, ...
    Name="*Ten_message_unlock_FIFO");
results = run(suite);
assertSuccess(results);
```

`CentralDoorLocking-PKE.feature` contains six compiled component tests for the model_test MCP tool. Use draft_mode=false because the inputs include Boolean and single-precision types. Decision coverage requires Simulink Coverage.

The integrated harness explicitly supplies depth-10 FIFO queues. Counts pulse for one millisecond; zero means no message, and payload bits are sent least-significant-bit first. Event scenarios use a temporary PKE entry-point sample-time override to support aperiodic MIL calls. Production metadata remains periodic at 50 ms.

The class can also run directly with `runtests("+tests/CentralDoorLockingTest.m")`.

See the [validation report](../docs/specs/algorithms/CentralDoorLocking/CentralDoorLocking-validation-report.md) for requirement coverage, timing interpretation, and remaining RTE integration work. Each test saves its MAT traces in `results/`. `run(suite)` returns a `matlab.unittest.TestResult` array; `assertSuccess` throws if a test fails or is incomplete. The suite retains the 2,137 original signal comparisons, plus a prerequisite assertion that the reinitialization test's preceding run finished unlocked.
