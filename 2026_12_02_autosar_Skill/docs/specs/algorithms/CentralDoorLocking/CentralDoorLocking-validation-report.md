# CentralDoorLocking implementation and validation

Status: Component implementation and MIL validation complete; representative RTE integration pending.
Validated: 2026-12-01, MATLAB R2026b Update 3.

## Plan review and implemented behavior

The priority table, current-condition passive entry, Boolean Unit Delay, and invocation-local button requests form a consistent implementation of REQ_CDL_001–006. The request to implement the plan authorized its one-message-per-queue-per-cycle policy and locked startup assumption. These remain design assumptions derived from the supplier interface rather than additional functional requirements.

The saved [SWC](../../../../CentralDoorLocking_SWC.slx) computes contact AND single-precision distance <= CDL_KeyProximity_m in PKE. The threshold is a `Simulink.Parameter` in the SWC model workspace, defaulting to single(5.0) m, mapped to AUTOSAR `SharedParameter` with `ReadWrite` calibration access. The previous numeric dictionary entry was removed. Core applies Driving > RemoteUnlock > RemoteLock > PassiveEntry > PreviousState and outputs the result in the current invocation. PreviousDoorLocked starts true. Both queued charts assign false before checking for a message, receive at most one message per invocation, and preserve their imported message interfaces. Core unconditionally resets the mapped eligibility IRV after arbitration.

Both periodic events have period 0.05 s. The original contact DataReceivedEvent, runnable symbols, root data ports, explicit/implicit communication mappings, depth-10 button declarations, and explicit IRV mapping remain. The supplier ARXML is preserved. Model validation and diagram update pass.

## Harness and rerunning

[CDL_MIL_Harness.slx](../../../../CDL_MIL_Harness.slx) references the actual SWC and is registered in CentralDoorLocking_SWC_harnessInfo.xml. Its scheduler initializes the model, then executes PKE before core every 50 ms on a 1 ms clock. Extra PKE events can execute before or after the periodic calls. All calls execute serially.

Custom Stateflow message producers accept a payload bitmask and a send count. A count of zero sends no message. Each send-count pulse lasts one millisecond; payload bits are sent least-significant-bit first. Explicit depth-10 FIFO Queue blocks model the external receiver queues. The imported receiver charts have UseInternalQueue=false, so their QueueCapacity property alone does not provide the MIL backlog buffer. This matches the importer implementation in [StateflowHelper.m, R2026b](https://sourcegraph.mathworks.com/mw/BR2026bd@bdaf09174762e311537622a7eb345231b25944bd/-/blob/matlab/toolbox/coder/autosar/+autosar/+mm/+mm2sl/StateflowHelper.m?L34-43).

With the project open, run from the workspace root:

```matlab
suite = matlab.unittest.TestSuite.fromProject(currentProject);
results = run(suite);
assertSuccess(results);
```

To investigate one scenario:

```matlab
suite = matlab.unittest.TestSuite.fromProject(currentProject, ...
    Name="*Ten_message_unlock_FIFO");
results = run(suite);
assertSuccess(results);
```

The [test class](../../../../+tests/CentralDoorLockingTest.m) inherits from matlab.unittest.TestCase and exposes the 19 scenarios as independent named test methods. It lives in the `tests` namespace, with `+tests` registered as a test folder in matlab.toml. TOML projects discover tests through test folders; the `Test` label is retained for classification. The namespace keeps MATLAB's automatic test-folder fixture at the workspace root. The class simulates the actual referenced model using SimulationInput and typed external-input Datasets. Framework qualifications inspect DoorLocked, normalized requests, prior state, the core passive snapshot, and the IRV reset. The exhaustive expected results come from the ordered requirements table; the tests do not implement a substitute controller. The reinitialization test explicitly establishes an unlocked preceding run, so it can run alone or in any suite order.

`run(suite)` returns matlab.unittest.TestResult objects with per-test outcomes and diagnostics. `assertSuccess` throws if any test fails or is incomplete. Each test saves MAT traces under tests/results. To run the class directly, use `runtests("+tests/CentralDoorLockingTest.m")`.

The [PKE feature](../../../../tests/CentralDoorLocking-PKE.feature) is executable with model_test, draft_mode=false and coverage=decision. Its function-call harness is temporary; the integrated harness is persistent.

## Results

All **21 integrated scenarios passed** after the shared-parameter change (0 failed, 0 incomplete; 53.4 seconds). The 19 original scenarios retain the 5 m default. Two new cases override proximity to 2 and 8 m, checking single-precision values below, at, and above each boundary, with and without contact. Each case relocks before evaluating eligibility so state retention cannot mask failures. Overrides copy the parameter before modifying it. The model-workspace value was verified to remain single(5.0) afterward; AUTOSAR validation passes and Code Analyzer reports no issues for the test class.

Earlier component validation passed **six compiled PKE scenarios with seven assessments**, with **100% execution (3/3) and 100% decision (1/1)** coverage. Component coverage was not recollected for this parameter change and is not a whole-component structural coverage claim. See [configuring key-fob distance](../../../KeyFobDistance.md).

| Requirement / contract | Passing evidence |
|---|---|
| REQ_CDL_001 retention | Locked startup, 20 idle cycles after unlock, 20 idle cycles after remote lock, prior-state assertions in exhaustive cases |
| REQ_CDL_002 drive lock | All conflicting inputs in exhaustive cases; driving consumes passive and remote unlock requests |
| REQ_CDL_003 passive entry | Single values immediately below, at, and above 2, 5, and 8 m; no contact; changing distance while IsUpdated stays false |
| REQ_CDL_004 remote lock | Remote lock/retention; lock over passive entry; differing queue backlogs |
| REQ_CDL_005 remote unlock | Remote unlock/retention; true and false payloads; ten-message FIFO |
| REQ_CDL_006 priority | All 32 input combinations for both preceding states: 64 cases, plus setup cycles and internal-signal checks (774 checks) |
| Queue freshness and consumption | True request followed by empty cycles; opposite request; false payloads; overridden unlock does not replay |
| Queue capacity/FIFO contract | Ten alternating payloads received one per core invocation; different lock/unlock backlogs |
| Scheduling and IRV contract | Extra PKE events at 49, 50, and 51 ms in both serialization positions; current-cycle output, snapshots, and core resets |
| Reinitialization | An unlocked simulation stops; a fresh initialized simulation starts locked with false requests/IRV |

See the per-scenario MAT files under [tests/results](../../../../tests/results). PKE coverage data is under cache/slprj/mbd_agent/test/CentralDoorLocking_SWC/debug.

The final MATLAB Code Analyzer check reports no issues for the test class. Stateflow lint and harness connectivity checks pass. The SWC structural checker reports one imported Bus Element connectivity warning for PKE contact; native port handles show that all three PKE data inputs are connected, and compilation/simulation pass.

## Timing interpretation and remaining work

AUTOSAR validation requires the PKE exported-function Inport to have a positive sample time once its TimingEvent is added. With the saved 0.05 s value, referenced-model simulation rejects additional calls at 49 or 51 ms because they are not multiples of that period. Event scenarios therefore apply a **temporary SimulationInput override to PKE SampleTime=-1**. The actual comparator, IRV transfer, arbitration, and state remain under test; the saved production mapping and sample time are restored automatically. Periodic-only scenarios run without this override.

The off-grid results establish algorithm/IRV behavior under serialized calls. They do not establish that a production RTE dispatches the retained DataReceivedEvent correctly alongside the TimingEvent. Representative integration must enforce PKE-before-core periodic ordering and cross-runnable serialization, including event dispatch. The two runnable concurrency flags alone do not establish mutual exclusion between them.

An event dispatched after core may refresh the IRV after that frame's reset. This is expected: the next periodic PKE recomputes eligibility before core. The after-core, same-timestamp scenario excludes that instant from the end-of-frame reset assertion and checks the next frames and output instead.

The tenth message of a burst sent at 49 ms is received at 500 ms: nine additional 50 ms frames after the first receive, or 451 ms after enqueue in this test. Backlog latency is separate from next-frame response for the message actually received. No queue-overflow acceptance policy is added.

Runtime reset services, sensor faults, negative/NaN/infinite distances, authentication, debounce, actuator dynamics, and relocking remain unspecified. Generated-code/SIL equivalence and updated component ARXML are later artifact checks when requested.
