# CentralDoorLocking architecture

Status: Implemented and validated in MIL; production RTE integration remains.
Last updated: 2026-12-01.
Contract: [System specification](CentralDoorLocking-system.md).
Execution sequence: [Implementation plan](CentralDoorLocking-implementation-plan.md).

## Imported baseline observations

The imported model contains function-call subsystems Runnable_PKE_sys (SID 4) and Runnable_Core_sys (SID 14), plus an initialization subsystem (SID 1). PKE currently has only a door-contact DataReceivedEvent; core has a 0.05 s TimingEvent. Their generated symbols are Runnable_PKE_Func and Runnable_Core_Func.

PKE inputs are contact, contact IsUpdated, and single-precision distance. Core inputs are driving, the two queued button streams, and Irv_PE_UnlockReq_b. PKE writes that IRV; core reads it and can write a reset value. The importer implements this transfer with Goto/From blocks and a Merge. These blocks represent the imported IRV mapping; they do not implement the lock-state memory.

Both runnable outputs currently use Ground placeholders, and functional inputs terminate without implementing the requirements. The two imported button-processing Stateflow charts (SIDs 20 and 23) read at most one message per execution. Their InitializeOutput property is false, and their empty-queue paths do not assign the output; connecting their outputs directly would retain an old button value.

The door-contact data mapping is ExplicitReceive with an associated IsUpdated mapping. Driving and distance are ImplicitReceive; buttons are QueuedExplicitReceive. The existing configuration uses autosar.tlc and a fixed-step discrete solver with step 0.05 s. The model references CentralDoorLocking_SWC.sldd.

## Implemented data flow

```text
Contact + KeyDistance
          |
          v
Runnable_PKE_sys: Contact AND (KeyDistance <= CDL_KeyProximity_m)
          |
          v
Irv_PE_UnlockReq_b --> Runnable_Core_sys --> DoorLocked
                           ^                    |
                           |                    v
              Driving + fresh button      Boolean Unit Delay
              requests                    (initially true)
```

### Periodic passive-entry evaluation

Add a 0.05 s TimingEvent for the existing PKE runnable. Preserve its existing DataReceivedEvent and generated symbol. The timing addition extends the component's scheduling metadata; adding only a Simulink test trigger would not establish the production AUTOSAR schedule.

The periodic scheduler must execute PKE before core on each 50 ms frame. PKE computes and writes both true and false eligibility values on every execution. Contact IsUpdated must not gate this calculation: a held contact with changing distance must be reevaluated even when no new contact message arrives.

Use a Relational Operator with a named single-precision threshold and a Logical Operator for the contact conjunction. Replace the PKE output Ground and connect the calculation to the existing IRV output.

The event activation remains an additional opportunity to refresh eligibility between periodic frames. Both runnable execution contexts must be serialized, including event dispatch, so an asynchronous PKE write cannot interleave with the core IRV read/reset. Per-runnable CAN-BE-INVOKED-CONCURRENTLY=false alone does not establish mutual exclusion between two different runnables. The test scheduler and RTE integration contract must explicitly provide this ordering and serialization.

### Button request adapters

Preserve the two queued AUTOSAR mappings and existing chart message inputs. Initialize each chart's request output to false at the start of every invocation, then overwrite it with the received message's Boolean data when a message is present. Keep one FIFO receive per queue per core invocation as the proposed backlog policy.

Arbitration sees one fresh request from each queue. If both are true in the same invocation, unlock wins unless driving is true. Priority applies to requests presented to that execution; a queued request not yet received is not a concurrent request for this purpose.

### Core arbitration and memory

Replace the output Ground with four Boolean Switch stages, with driving as the outermost selection. The fallback for passive entry is the previous lock state from a Unit Delay. Feed the selected current result to both DoorLocked and the Unit Delay input.

```text
nextLocked = previousLocked
if passiveEntryEligible: nextLocked = false
if remoteLockRequest:    nextLocked = true
if remoteUnlockRequest:  nextLocked = false
if driving:              nextLocked = true
```

This ordering implements REQ_CDL_006. The Unit Delay output provides t-1 state, while the switch result provides the current-cycle output, avoiding an extra cycle of output latency. The feedback crosses the Unit Delay and therefore has no all-direct-feedthrough cycle. Reset that state to true at model initialization and set the root output's initialization consistently with the ARXML sender InitValue.

Core snapshots the eligibility IRV, applies arbitration, and writes false through its existing IRV reset output on every invocation, including when a higher-priority request wins. The next periodic PKE execution refreshes the current condition before core uses it again. Thus reset does not prevent continued passive entry when contact and proximity remain true, and old event requests are not deferred through driving.

## Component catalog

| Component | Implementation | Execution | Direct feedthrough |
|---|---|---|---|
| PassiveEntryEligibility | Relational and Logical Operators inside PKE | Periodic 50 ms plus contact event | Yes |
| RemoteLockRequest / RemoteUnlockRequest | Existing Stateflow message charts with invocation reset | Core invocation | Yes for message-to-request calculation |
| LockPriority | Boolean Switch chain inside core | Core 50 ms | Yes |
| PreviousDoorLocked | Boolean Unit Delay | Core invocation | No |
| IRV transfer and reset | Existing mapped signal transfer | Serialized PKE/core executions | Stateful across invocations |

## Parameters

| Name | Value and type | Unit | Source |
|---|---|---|---|
| CDL_KeyProximity_m | Simulink.Parameter, single, default 5.0, minimum 0 | m | REQ_CDL_003, REQ_CDL_006; SWC model workspace |
| Core and PKE periodic event periods | 0.05 | s | Existing core ARXML period; user-selected periodic PKE evaluation |
| Lock-state initial condition | true, boolean | none | Supplier output InitValue = 1 |
| IRV and request initial values | false, boolean | none | Internal absence of a request at startup |
| Button queue depths | 10 each | messages | Supplier queued receiver ComSpecs |

The named threshold lives in the SWC model workspace and is mapped to AUTOSAR `SharedParameter` with `ReadWrite` calibration access. It is not a model argument, so all component instances share its value. The previous numeric dictionary entry was removed to keep a single definition. The Constant block references this parameter and supplies its configured value to the inclusive comparator. Tests cover the 5.0 m default and overrides at 2.0 and 8.0 m. See [configuring key-fob distance](../../../KeyFobDistance.md).

## API and behavior evidence

Implemented with model_edit and inspected with model_read, model_check, AUTOSAR property/mapping APIs, diagram update, and compiled type queries in MATLAB R2026b Update 3. The saved model passes AUTOSAR validation. All 64 priority/state combinations, queue freshness/FIFO behavior, threshold boundaries, and integrated scheduling scenarios pass; see the [validation report](CentralDoorLocking-validation-report.md).

The imported queue charts use external queues (`UseInternalQueue=false`); the MIL harness therefore supplies explicit depth-10 FIFO Queue blocks. Queue behavior is supplied by the RTE in deployment.

Adding the PKE TimingEvent requires a positive 0.05 s exported-function Inport sample time for AUTOSAR validation. Simulink model reference rejects calls at 49 or 51 ms against that periodic declaration. Event scenarios use a temporary `SimulationInput` override to inherited sample time for the PKE entry point, then restore the saved 0.05 s setting automatically. This validates the actual algorithm and serialized IRV behavior under aperiodic calls; production event dispatch and RTE scheduling still require representative integration validation.

