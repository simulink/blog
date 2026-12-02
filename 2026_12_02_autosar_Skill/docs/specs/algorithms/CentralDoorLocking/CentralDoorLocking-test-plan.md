# CentralDoorLocking test plan

Status: Implemented and executed; all 21 integrated MIL scenarios pass. Earlier component validation passed six PKE scenarios.
Last updated: 2026-12-01.
Design: [System](CentralDoorLocking-system.md), [architecture](CentralDoorLocking-architecture.md).

## Component model-in-the-loop tests

| Test | Input/sequence | Expected | Requirements |
|---|---|---|---|
| Startup | Initialize with no active requests | DoorLocked=true; IRV=false | Supplier InitValue; 001 |
| Locked retention | Lock once, then 20 idle core cycles | Remains true | 001 |
| Unlocked retention | Unlock once, then 20 idle cycles with contact false | Remains false | 001 |
| Drive-lock | Driving true, including all unlock conditions | True | 002, 006 |
| Remote lock | Driving false, one true lock message, no unlock | True | 004 |
| Remote unlock | Driving false, one true unlock message | False | 005 |
| Both remote buttons | Receive true from both queues in one cycle | False unless driving | 006 |
| Remote lock over passive entry | Lock request with contact/proximity eligible | True for that cycle | 006 |
| Passive entry | No driving/buttons; contact true and distance <=CDL_KeyProximity_m | False | 003 |
| Contact absent | Contact false at distances below/at/above threshold | No passive transition | 003, 001 |
| Threshold boundary | Use single values immediately below, equal to, and immediately above 5.0 m | Eligible, eligible, ineligible when contact=true | 003, 006 |
| Configurable proximity | Override the shared parameter to 2 and 8 m; test single values below/at/above each boundary with and without contact; relock before each case | Inclusive configured boundary; contact required; default restored after simulation | 003, 006 |
| Request freshness | One true button message, then no message | Request=true then false | Queued adapter assumption |
| False payload | Receive a false Boolean message | No active request | Button interface contract |

Exhaustively evaluate all 32 combinations of Driving, RemoteUnlock, RemoteLock, DoorContact, and KeyNear for each of the two preceding lock states: 64 cases. Derive expectations from the requirements' ordered table, not by copying the model's switch wiring. Check exact Boolean equality.

## Integrated execution tests

Use the actual export-function component in a harness with initialization, a 50 ms scheduler that invokes PKE before core, and message producers for both queues. Hold or update the root Bus Element inputs consistently with their mapped communication types. Log output, normalized requests, PKE eligibility, and IRV values around invocation boundaries.

| Scenario | Expected behavior |
|---|---|
| Held contact; distance changes from >5.0 to <=5.0 without a new contact event | Unlock at the next eligible core frame. |
| Held contact; distance moves back above 5.0; then remote lock | Lock and retain; stale PKE data must not unlock again. |
| Passive condition remains active after a remote lock | Remote lock wins that cycle; passive entry unlocks the next idle cycle, matching the selected level-condition semantics. |
| Passive or remote-unlock request while driving, then driving stops with no active inputs | Remain locked; consumed requests do not replay. |
| PKE event before, after, or at a core timestamp | Obey documented serialization and same-time ordering; output decisions occur on core invocations. |
| Empty button queue after a true request, followed by opposite action | The previous request cannot override the new action. |
| Up to 10 messages in one queue | Receive one FIFO message each core cycle under the proposed policy; remaining messages wait. |
| Lock and unlock queues with different backlogs | Priority uses the messages received in the same invocation; unreceived messages do not count as concurrent inputs. |
| Reinitialize after reaching unlocked state | Return to locked startup, with cleared IRV and requests. |

Because one-message-per-cycle FIFO handling can delay the last message in a full queue by several frames, verify and document backlog latency separately from the next-core-cycle response of an already available request. Queue overflow handling remains the configured queue behavior; introducing a new overflow policy requires a requirement.

## Validation stages and limits

1. PKE comparator/conjunction, queue adapters, and priority/latch component tests.
2. Full component tests with periodic and event scheduling, message queues, and IRV transfer.
3. Representative upstream/RTE integration with the same ordering and serialization contract.
4. Boundary and timing variations around the 5.0 m threshold and 50 ms invocation timestamps.
5. MIL/SIL equivalence and generated artifact checks only when code generation is requested.

Use the testing-simulink-models skill when creating executable tests. Confirm that the chosen test mechanism can drive function-call ports and Stateflow messages; use an explicit scheduler/message harness where scalar input injection is insufficient. Do not substitute a MATLAB reimplementation for simulation of the actual component.

The requirements do not define negative/NaN/infinite distance handling, key authentication, debounce, or sensor loss. Record these as unspecified behaviors; do not invent safety acceptance criteria. No plant model is needed to verify the specified command logic, but actuator behavior would require additional requirements and a representative environment.

## Executed artifacts

- Persistent actual-model harness: [CDL_MIL_Harness.slx](../../../../CDL_MIL_Harness.slx), registered through CentralDoorLocking_SWC_harnessInfo.xml.
- Integrated test class: [tests.CentralDoorLockingTest](../../../../+tests/CentralDoorLockingTest.m), in the registered `+tests` test folder. With the project open, run `suite = matlab.unittest.TestSuite.fromProject(currentProject); results = run(suite); assertSuccess(results);` from the workspace root; MATLAB's current directory stays there.
- Compiled PKE tests: [CentralDoorLocking-PKE.feature](../../../../tests/CentralDoorLocking-PKE.feature), executed with model_test and draft_mode=false.
- Evidence, requirement coverage, and limitations: [validation report](CentralDoorLocking-validation-report.md).

The integrated suite performs 2,137 exact checks, including 774 checks across the 64 priority/state cases and their setup cycles. The PKE tests pass seven assessments with 100% execution and decision coverage for PKE only. Off-grid event scenarios explicitly override only the PKE entry-point sample time during MIL; the saved AUTOSAR declaration remains 0.05 s. Reinitialization covers stopping an unlocked run and starting a fresh initialized run, rather than an unspecified runtime reset service.

