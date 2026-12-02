# Configure key-fob trigger distance

`CDL_KeyProximity_m` controls passive-entry proximity in meters. It defaults to **5 m** and is a single-precision `Simulink.Parameter` in the **CentralDoorLocking_SWC model workspace**, mapped to AUTOSAR **SharedParameter** with **ReadWrite** calibration access. All instances of this component share its value.

The passive-entry condition is `DoorContact && (KeyDistance <= CDL_KeyProximity_m)`. The boundary is inclusive. Driving and remote-button priorities still apply.

In Model Explorer, select **CentralDoorLocking_SWC > Model Workspace > CDL_KeyProximity_m**, edit **Value**, and save the model. Use a finite, nonnegative value in meters. The old numeric entry in `CentralDoorLocking_SWC.sldd` has been removed.

To save a 3 m default from the project root:

```matlab
open_system('CentralDoorLocking_SWC');
modelWorkspace = get_param('CentralDoorLocking_SWC', 'ModelWorkspace');
parameter = copy(getVariable(modelWorkspace, 'CDL_KeyProximity_m'));
parameter.Value = single(3);
assignin(modelWorkspace, 'CDL_KeyProximity_m', parameter);
save_system('CentralDoorLocking_SWC');
```

For a temporary simulation override, use the configured MIL harness inputs and set the variable on its referenced SWC:

```matlab
parameter = copy(getVariable(modelWorkspace, 'CDL_KeyProximity_m'));
parameter.Value = single(3);
simInput = simInput.setVariable('CDL_KeyProximity_m', parameter, ...
    'Workspace', 'CentralDoorLocking_SWC');
simOutput = sim(simInput);
```

Copy the parameter before changing it so the override does not mutate the original object. The integrated test suite checks values immediately below, exactly at, and immediately above 2, 5, and 8 m, with and without contact. The 19 original scenarios use the shipped 5 m default.

The model mapping is configured for calibration. Generated C, component ARXML, and production RTE calibration integration have not been regenerated or verified by this change. The supplied ARXML remains the original import source.
