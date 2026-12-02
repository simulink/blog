# CentralDoorLocking implementation plan

Status: Steps 0–5 completed for component MIL; representative RTE integration remains.
Last updated: 2026-12-01.
Requirements: [Source](../../../../Door_Lock_System_Requirements.md).
Design: [System](CentralDoorLocking-system.md), [architecture](CentralDoorLocking-architecture.md).
Validation: [Test plan](CentralDoorLocking-test-plan.md).

## 0. Freeze the contract

Before editing, agree on the proposed button queue policy: one FIFO receive per queue per 50 ms core execution, with an empty queue producing false. The user has already selected periodic contact/proximity evaluation every 50 ms. Record locked startup from the supplier InitValue and the assumption that distance belongs to an authorized key.

Freeze the existing root data ports, types, queue depths, runnable symbols, core period, and IRV mappings. Record the deliberate scheduling extension: a periodic 50 ms PKE event, ordered before core, in addition to the existing contact-data event. The execution-order and cross-runnable serialization contract gates integration and any parallel subsystem work.

Checkpoint completed: the 2026-12-01 request to implement this plan authorized current-state passive entry, one FIFO receive per queue per invocation, locked startup, and the serialized PKE-before-core MIL scheduler. RTE integration must provide the same ordering and serialization.

## 1. Implement passive-entry eligibility

- Define CDL_KeyProximity_m as single(5.0) in CentralDoorLocking_SWC.sldd.
- In Runnable_PKE_sys (SID 4), replace the Ground output with distance <= threshold AND contact.
- Preserve the ExplicitReceive/IsUpdated pair. Evaluate the condition on every periodic invocation regardless of IsUpdated.
- Connect the result to the existing IRV write output. Write false when eligibility is false.

Checkpoint: PKE produces the exact conjunction below, at, and above 5.0 m for both contact values. Inspect the subsystem and parameter types, update the diagram, and validate AUTOSAR mappings.

## 2. Make remote requests fresh per invocation

- Modify the existing lock and unlock queue charts (SIDs 20 and 23) so each invocation starts with a false request and uses the received Boolean payload when a message exists.
- Preserve message types, depth-10 queues, and QueuedExplicitReceive mappings.
- Replace the request-output Terminators with connections to core arbitration.

Checkpoint: true-message followed by an empty invocation yields true then false for each adapter. Verify false payloads, FIFO behavior, and simultaneous lock/unlock messages. Run Stateflow lint and diagram update.

## 3. Implement core priority and retained lock state

- In Runnable_Core_sys (SID 14), implement the ordered Boolean Switch chain: Driving > RemoteUnlock > RemoteLock > PassiveEntry > PreviousState.
- Add a Boolean Unit Delay initialized true; connect the selected current-cycle output to both DoorLocked and the delay input.
- Remove the functional placeholder Ground and connect existing driving, fresh requests, and IRV read inputs to the decision chain.
- Set startup state/output consistently with the existing initialization runnable and supplier sender InitValue.
- Use the existing core IRV write output to clear the request after each arbitration, including when driving or a remote request overrides it.

Checkpoint: all 64 combinations of five Boolean conditions and two previous states match the independent priority table. Latching sequences retain both lock states. Confirm the output changes in the current invocation and the feedback delay stores the preceding invocation's result.

## 4. Integrate periodic PKE and AUTOSAR scheduling

- Add a 0.05 s TimingEvent targeting Runnable_PKE; retain the existing DataReceivedEvent, core event, and runnable symbols.
- Schedule periodic PKE immediately before core on each frame in the simulation harness. Cover the same order and serialized event execution in the production RTE integration contract.
- Check the imported IRV read, PKE write, and core reset mappings rather than replacing them with unrelated workspace storage.
- Preserve the original supplier ARXML. The model now contains an intentional scheduling extension; exporting updated component ARXML is a later artifact step if requested.

Checkpoint: unchanged contact with distance moving across 5.0 m is reevaluated by the next eligible core frame. Check event-before-core, event-after-core, and same-time ordering, and confirm that no overridden request is replayed after driving stops.

## 5. Validate and save

- Run structural connectivity checks and Stateflow lint. Confirm any tool-reported connectivity warning against native Simulink port handles, as the imported Bus Element structure previously produced a false warning.
- Run diagram update and autosar.api.validateModel, and inspect mapping/event metadata.
- Execute component and integrated model-in-the-loop scenarios from the test plan using the actual model and a scheduler/message-capable harness.
- Save the implemented model, existing dictionary, and reusable tests. Summarize requirement coverage and remaining assumptions.

Checkpoint: every requirement passes its scenarios, no functional placeholders remain in the decision paths, and the saved model and dictionary reopen with the expected mappings and initial conditions.

## Optional artifact verification

The implemented model/dictionary and persistent harness are saved. [Validation evidence](CentralDoorLocking-validation-report.md) records all completed checkpoints, the temporary MIL sample-time override for off-grid events, and rerun instructions.

If generated code or updated ARXML is requested later, check both runnable symbols, added PKE timing event, queued receive calls, explicit IRV access, initialization, and MIL/SIL output equivalence. Model-level validation alone does not certify deployment scheduling or generated artifacts.

