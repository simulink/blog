# Central Door Locking validation

Run from the workspace root in MATLAB R2026b with Simulink, Stateflow, AUTOSAR Blockset, and Simulink Test:

```matlab
results = runtests("CentralDoorLockingTest.m");
assertSuccess(results);
```

[`CentralDoorLockingTest`](../CentralDoorLockingTest.m) inherits from `matlab.unittest.TestCase` and exposes all 19 original scenarios as named test methods. The class lives in the workspace root so MATLAB's automatic test-folder fixture keeps the current folder there. It uses the registered CDL_MIL_Harness to simulate the actual CentralDoorLocking_SWC model. Shared setup validates the AUTOSAR model and opens the harness; teardown closes models opened by the suite. The reinitialization test first runs an unlock scenario itself, so it also works in isolation.

To select one test with the framework:

```matlab
results = runtests("CentralDoorLockingTest.m", ...
    Name="*Ten_message_unlock_FIFO");
```

`runCentralDoorLockingValidation` remains a convenience wrapper. It returns a `matlab.unittest.TestResult` array, saves the JSON summary, and throws if a test fails or is incomplete:

```matlab
results = runCentralDoorLockingValidation;
results = runCentralDoorLockingValidation("Ten_message_unlock_FIFO");
```

`CentralDoorLocking-PKE.feature` contains six compiled component tests for the model_test MCP tool. Use draft_mode=false because the inputs include Boolean and single-precision types. Decision coverage requires Simulink Coverage.

The integrated harness explicitly supplies depth-10 FIFO queues. Counts pulse for one millisecond; zero means no message, and payload bits are sent least-significant-bit first. Event scenarios use a temporary PKE entry-point sample-time override to support aperiodic MIL calls. Production metadata remains periodic at 50 ms.

See the [validation report](../docs/specs/algorithms/CentralDoorLocking/CentralDoorLocking-validation-report.md) for requirement coverage, timing interpretation, and remaining RTE integration work. Each test saves its MAT traces in `results/`. The wrapper also writes `validation-summary.json`; rerunning a selected scenario through the wrapper replaces the JSON summary with the selected run. Its check count covers the 2,137 original signal comparisons; the reinitialization test adds a prerequisite assertion that the preceding run finished unlocked.
