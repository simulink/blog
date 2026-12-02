# Central Door Locking (CDL) Functional Requirements

### REQ_CDL_001: Default State Retention (Latching)
In the absence of active transition triggers, the CDL algorithm shall maintain its current door lock state. If no active lock or unlock conditions specified in `REQ_CDL_002`, `REQ_CDL_003`, `REQ_CDL_004`, or `REQ_CDL_005` are satisfied, the target lock output (`DoorLocked`) shall retain its value from the previous execution cycle ($t-1$).

---

### REQ_CDL_002: Drive-Lock Functionality
The CDL algorithm shall command the door lock state (`DoorLocked`) to `TRUE` when the vehicle is in a driving state (`Driving` is `TRUE`).

---

### REQ_CDL_003: Passive Entry Unlocking
The CDL algorithm shall command the door lock state (`DoorLocked`) to `FALSE` when an authorized key is within the configured proximity (`KeyDistance` <= `CDL_KeyProximity_m`) and the door handle detects contact (`DoorContact` is `TRUE`). `CDL_KeyProximity_m` shall be a shared AUTOSAR calibration parameter in meters, with a default value of `5.0`. The boundary is inclusive.

---

### REQ_CDL_004: Active Remote Locking
The CDL algorithm shall command the door lock state (`DoorLocked`) to `TRUE` when the remote lock button is pressed (`KeyLockBtn` is `TRUE`).

---

### REQ_CDL_005: Active Remote Unlocking
The CDL algorithm shall command the door lock state (`DoorLocked`) to `FALSE` when the remote unlock button is pressed (`KeyUnlockBtn` is `TRUE`).

---

### REQ_CDL_006: Functional Priority and Conflict Resolution
To ensure deterministic execution, the CDL algorithm shall resolve conflicting concurrent input states according to the following strict, descending priority hierarchy:

1. **Priority 1 (Highest): Drive-Lock State**
   * If `Driving` is `TRUE`, `DoorLocked` shall be forced to `TRUE`. All other concurrent unlocking requests (PEPS or Remote Unlock) shall be overridden and ignored.

2. **Priority 2: Active Remote Unlock**
   * If `Driving` is `FALSE` and `KeyUnlockBtn` is `TRUE`, `DoorLocked` shall be commanded to `FALSE`. This remote unlock request shall override any simultaneous remote lock button presses.

3. **Priority 3: Active Remote Lock**
   * If `Driving` is `FALSE`, `KeyUnlockBtn` is `FALSE`, and `KeyLockBtn` is `TRUE`, `DoorLocked` shall be commanded to `TRUE`.

4. **Priority 4: Passive Entry Unlock**
   * If `Driving` is `FALSE` and no remote buttons are active, but `KeyDistance` <= `CDL_KeyProximity_m` AND `DoorContact` is `TRUE`, `DoorLocked` shall be commanded to `FALSE`.

5. **Priority 5 (Lowest): Latch Previous State**
   * If none of the active lock/unlock triggers in Priorities 1-4 are active, `DoorLocked` shall retain its state from the previous execution cycle.
