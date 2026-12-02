# --- front-matter:toml ---
model = "CentralDoorLocking_SWC.slx"
component = "CentralDoorLocking_SWC/Runnable_PKE_sys"
[inputs]
Contact = "Rp_Door_Contact_I_Door_Contact_b"
Updated = "Rp_Door_Contact_I_Door_Contact_b_IsUpdated"
Distance = "Rp_Key_Distance_I_Key_Distance_m"
[outputs]
Eligible = "Irv_PE_UnlockReq_b_write"
# --- end front-matter ---

Feature: Periodic passive entry eligibility REQ_CDL_003

Scenario: Exactly five meters with held contact
  Given inputs
    * Contact = const(1)
    * Updated = const(0)
    * Distance = const(5)
  When simulate for 200ms in Normal mode
  Then outputs
    * InclusiveBoundary: Eligible == 1 when t > 0s

Scenario: Single precision immediately below boundary
  Given inputs
    * Contact = const(1)
    * Updated = const(0)
    * Distance = const(4.999999523162842)
  When simulate for 200ms in Normal mode
  Then outputs
    * BelowBoundary: Eligible == 1 when t > 0s

Scenario: Single precision immediately above boundary
  Given inputs
    * Contact = const(1)
    * Updated = const(0)
    * Distance = const(5.000000476837158)
  When simulate for 200ms in Normal mode
  Then outputs
    * AboveBoundary: Eligible == 0

Scenario: No contact at boundary
  Given inputs
    * Contact = const(0)
    * Updated = const(1)
    * Distance = const(5)
  When simulate for 200ms in Normal mode
  Then outputs
    * ContactRequired: Eligible == 0

Scenario: Distance changes without contact update
  Given inputs
    * Contact = const(1)
    * Updated = const(0)
    * Distance = step(6 -> 4 @ 100ms)
  When simulate for 250ms in Normal mode
  Then outputs
    * InitiallyFar: Eligible == 0 when t < 100ms
    * PeriodicRefresh: Eligible == 1 when t >= 150ms

Scenario: Eligibility clears above threshold
  Given inputs
    * Contact = const(1)
    * Updated = const(0)
    * Distance = step(4 -> 6 @ 100ms)
  When simulate for 250ms in Normal mode
  Then outputs
    * RefreshClears: Eligible == 0 when t >= 150ms
