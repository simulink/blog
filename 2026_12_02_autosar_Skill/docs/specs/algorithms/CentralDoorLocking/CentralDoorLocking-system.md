# CentralDoorLocking system specification

Status: Implemented and validated in MIL; production RTE integration remains.
Last updated: 2026-12-01.
Source: [Door_Lock_System_Requirements.md](../../../../Door_Lock_System_Requirements.md).
Model: [CentralDoorLocking_SWC.slx](../../../../CentralDoorLocking_SWC.slx).

Implement REQ_CDL_001 through REQ_CDL_006 as a deterministic Boolean lock-state algorithm. The user selected evaluation of contact and key distance every 50 ms. Passive entry is therefore a current condition evaluated each cycle, including when contact remains true while key distance changes.

## Interface contract

| Signal | Existing AUTOSAR port and element | Type | Meaning |
|---|---|---|---|
| Driving | Rp_Driving.I_Driving_b | boolean | True requests drive-lock. |
| KeyDistance | Rp_Key_Distance.I_Key_Distance_m | single | Authorized-key distance in meters; eligibility includes exactly CDL_KeyProximity_m. |
| DoorContact | Rp_Door_Contact.I_Door_Contact_b | boolean | True indicates handle contact. |
| KeyLockBtn | Rp_Key_Lock_Btn.I_Key_Lock_Btn_b | queued boolean | A received true message requests remote lock. |
| KeyUnlockBtn | Rp_Key_Unlock_Btn.I_Key_Unlock_Btn_b | queued boolean | A received true message requests remote unlock. |
| DoorLocked | Pp_Door_Locked.O_Door_Locked_b | boolean | True commands locked; false commands unlocked. |

The button queues each have depth 10 in the supplier ARXML. The implemented adapter consumes one message from each queue per core invocation, matching the imported charts. An empty queue and a received false message each produce no request for that invocation. These queue semantics were accepted for implementation by the 2026-12-01 request to implement this plan; the requirements describe button states without specifying backlog handling.

The interface contains no separate key-authorization input. The specification assumes KeyDistance describes an already authorized key, consistent with REQ_CDL_003. Authentication belongs to the input producer.

## Decision contract and traceability

Evaluate the following rows in order and select the first satisfied condition.

| Priority | Condition | DoorLocked | Requirements |
|---|---|---|---|
| 1 | Driving | true | 002, 006 |
| 2 | RemoteUnlockRequest | false | 005, 006 |
| 3 | RemoteLockRequest | true | 004, 006 |
| 4 | DoorContact AND KeyDistance <= CDL_KeyProximity_m | false | 003, 006 |
| 5 | Otherwise | Previous DoorLocked | 001, 006 |

The remembered lock state starts true, following the supplier ARXML sender InitValue of 1. The functional requirements do not separately specify startup state. The initial passive-entry IRV and per-invocation remote requests start false.

`CDL_KeyProximity_m` is a single-precision `Simulink.Parameter` in the SWC model workspace, mapped to AUTOSAR `SharedParameter` with `ReadWrite` calibration access. Its default is 5.0 m and its minimum is 0 m. All instances of the component share the calibration. See [configuring key-fob distance](../../../KeyFobDistance.md).

Output decisions occur at the 50 ms core executions. An input available before the cycle's PKE evaluation and core queue reads affects that cycle's output. Later input changes affect the next eligible cycle; actual deployment latency also depends on RTE dispatch and input delivery.

## Acceptance

- Every output equals the decision table at each core execution.
- Idle cycles retain either previously locked or previously unlocked state.
- Repeated contact and key-distance conditions are evaluated without requiring a new contact-data event.
- A request overridden by driving is consumed, rather than replayed after driving ends.
- Root data interfaces, runnable symbols, queue depths, and core period remain compatible with the imported component.

No debounce, hysteresis, actuator feedback, time-based relocking, or sensor-fault operating mode is specified in the supplied requirements. Invalid-distance behavior needs a separate requirement before any fault policy is added.

Implementation evidence and remaining integration constraints are recorded in the [validation report](CentralDoorLocking-validation-report.md).

