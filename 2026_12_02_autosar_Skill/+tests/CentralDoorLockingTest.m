classdef CentralDoorLockingTest < matlab.unittest.TestCase
    %CENTRALDOORLOCKINGTEST Validate the actual AUTOSAR SWC in its MIL harness.
    %   RESULTS = runtests("+tests/CentralDoorLockingTest.m") runs 21 scenarios.
    %   Run from the workspace root containing CentralDoorLocking_SWC.slx.
    %   Each test saves its traces and scenario under tests/results.

    properties (Access = private)
        Scenarios
        ResultFolder
    end

    properties (TestParameter)
        KeyProximity = struct('ShortRange', single(2), 'LongRange', single(8))
    end

    methods (TestClassSetup)
        function prepareHarness(testCase)
            rootFolder = fileparts(fileparts(mfilename('fullpath')));
            testCase.assertEqual(string(pwd), string(rootFolder), ...
                'Run from the CentralDoorLocking workspace root.');
            testCase.assertTrue(isfile('CentralDoorLocking_SWC.slx'), ...
                'The CentralDoorLocking SWC model is required.');

            if ~bdIsLoaded('CentralDoorLocking_SWC')
                load_system('CentralDoorLocking_SWC');
                testCase.addTeardown(@() close_system('CentralDoorLocking_SWC', 0));
            end
            autosar.api.validateModel('CentralDoorLocking_SWC');
            if ~bdIsLoaded('CDL_MIL_Harness')
                testCase.addTeardown(@closeHarness);
                sltest.harness.open('CentralDoorLocking_SWC', 'CDL_MIL_Harness');
            end

            scenarios = defineScenarios();
            testCase.Scenarios = struct;
            for scenario = scenarios
                testCase.Scenarios.(scenario.Name) = scenario;
            end
            testCase.ResultFolder = fullfile(rootFolder, 'tests', 'results');
            if ~isfolder(testCase.ResultFolder)
                mkdir(testCase.ResultFolder);
            end
        end
    end

    methods (Test, TestTags = {'Integration'})
        function Startup_and_locked_retention(testCase)
            scenario = testCase.Scenarios.Startup_and_locked_retention;
            testCase.verifyScenario(scenario);
        end

        function Unlocked_retention_20_cycles(testCase)
            scenario = testCase.Scenarios.Unlocked_retention_20_cycles;
            testCase.verifyScenario(scenario);
        end

        function Reinitialize_after_prior_unlocked_run(testCase)
            % Establish the preceding run explicitly, even when selected alone.
            prior = testCase.simulateScenario( ...
                testCase.Scenarios.Unlocked_retention_20_cycles);
            testCase.assertFalse(atTimes(prior, 'DoorLocked', 1.05), ...
                'The preceding simulation must finish with the door unlocked.');
            scenario = testCase.Scenarios.Reinitialize_after_prior_unlocked_run;
            testCase.verifyScenario(scenario);
        end

        function Remote_lock_and_freshness(testCase)
            scenario = testCase.Scenarios.Remote_lock_and_freshness;
            testCase.verifyScenario(scenario);
        end

        function Both_buttons_and_driving(testCase)
            scenario = testCase.Scenarios.Both_buttons_and_driving;
            testCase.verifyScenario(scenario);
        end

        function Remote_lock_over_held_passive(testCase)
            scenario = testCase.Scenarios.Remote_lock_over_held_passive;
            testCase.verifyScenario(scenario);
        end

        function Single_threshold_and_no_contact(testCase)
            scenario = testCase.Scenarios.Single_threshold_and_no_contact;
            testCase.verifyScenario(scenario);
        end

        function Configurable_key_fob_distance(testCase, KeyProximity)
            scenario = proximityScenario(KeyProximity, ...
                sprintf('Configured_key_fob_distance_%gm', KeyProximity));
            scenario.KeyProximity = KeyProximity;
            testCase.verifyScenario(scenario);
        end

        function Held_contact_distance_crossing(testCase)
            scenario = testCase.Scenarios.Held_contact_distance_crossing;
            testCase.verifyScenario(scenario);
        end

        function Driving_consumes_unlock_requests(testCase)
            scenario = testCase.Scenarios.Driving_consumes_unlock_requests;
            testCase.verifyScenario(scenario);
        end

        function False_payloads(testCase)
            scenario = testCase.Scenarios.False_payloads;
            testCase.verifyScenario(scenario);
        end

        function Exhaustive_64_priority_state_cases(testCase)
            scenario = testCase.Scenarios.Exhaustive_64_priority_state_cases;
            testCase.verifyScenario(scenario);
        end

        function Ten_message_unlock_FIFO(testCase)
            scenario = testCase.Scenarios.Ten_message_unlock_FIFO;
            testCase.verifyScenario(scenario);
        end

        function Different_queue_backlogs(testCase)
            scenario = testCase.Scenarios.Different_queue_backlogs;
            testCase.verifyScenario(scenario);
        end

        function Event_phase1_at_49ms(testCase)
            scenario = testCase.Scenarios.Event_phase1_at_49ms;
            testCase.verifyScenario(scenario);
        end

        function Event_phase1_at_50ms(testCase)
            scenario = testCase.Scenarios.Event_phase1_at_50ms;
            testCase.verifyScenario(scenario);
        end

        function Event_phase1_at_51ms(testCase)
            scenario = testCase.Scenarios.Event_phase1_at_51ms;
            testCase.verifyScenario(scenario);
        end

        function Event_phase2_at_49ms(testCase)
            scenario = testCase.Scenarios.Event_phase2_at_49ms;
            testCase.verifyScenario(scenario);
        end

        function Event_phase2_at_50ms(testCase)
            scenario = testCase.Scenarios.Event_phase2_at_50ms;
            testCase.verifyScenario(scenario);
        end

        function Event_phase2_at_51ms(testCase)
            scenario = testCase.Scenarios.Event_phase2_at_51ms;
            testCase.verifyScenario(scenario);
        end
    end

    methods (Access = private)
        function traces = simulateScenario(~, scenario)
            simInput = Simulink.SimulationInput('CDL_MIL_Harness');
            simInput = simInput.setExternalInput(makeDataset(scenario.Inputs));
            stopTime = sprintf('%.3f', (size(scenario.Inputs, 1)-1)*0.001);
            simInput = simInput.setModelParameter('StopTime', stopTime, ...
                'SignalLogging', 'on', 'SignalLoggingName', 'logsout');
            if ~isempty(scenario.KeyProximity)
                modelWorkspace = get_param('CentralDoorLocking_SWC', 'ModelWorkspace');
                parameter = copy(getVariable(modelWorkspace, 'CDL_KeyProximity_m'));
                parameter.Value = scenario.KeyProximity;
                simInput = simInput.setVariable('CDL_KeyProximity_m', parameter, ...
                    'Workspace', 'CentralDoorLocking_SWC');
            end
            if any(scenario.Inputs(:,9))
                % Production TimingEvent metadata requires 0.05 s. Aperiodic
                % MIL dispatch needs an inherited function-call context.
                pkeEntry = Simulink.ID.getFullName('CentralDoorLocking_SWC:3');
                simInput = simInput.setBlockParameter(pkeEntry, 'SampleTime', '-1');
            end
            simOutput = sim(simInput);
            traces = simOutput.logsout;
        end

        function verifyScenario(testCase, scenario)
            traces = testCase.simulateScenario(scenario);
            save(fullfile(testCase.ResultFolder, scenario.Name + ".mat"), ...
                'traces', 'scenario');

            testCase.verifySignal(traces, 'DoorLocked', ...
                scenario.Times, scenario.Expected);
            if ~isempty(scenario.LockRequests)
                testCase.verifySignal(traces, 'RemoteLockRequest', ...
                    scenario.Times, scenario.LockRequests);
                testCase.verifySignal(traces, 'RemoteUnlockRequest', ...
                    scenario.Times, scenario.UnlockRequests);
            end
            if ~isempty(scenario.Passive)
                testCase.verifySignal(traces, 'CorePassiveSnapshot', ...
                    scenario.Times, scenario.Passive);
            end
            if ~isempty(scenario.Previous)
                testCase.verifySignal(traces, 'PreviousDoorLocked', ...
                    scenario.Times, scenario.Previous);
            end
            % The final writer at each core frame is the unconditional IRV reset.
            testCase.verifySignal(traces, 'Irv_PE_UnlockReq_b', ...
                scenario.ResetTimes, false(size(scenario.ResetTimes)));
        end

        function verifySignal(testCase, traces, name, times, expected)
            actual = atTimes(traces, name, times);
            expected = logical(expected(:));
            diagnostic = sprintf('%s at the specified scenario times.', name);
            bad = find(actual ~= expected, 1);
            if ~isempty(bad)
                diagnostic = sprintf( ...
                    '%s at %.3f s: expected %d, observed %d.', ...
                    name, times(bad), expected(bad), actual(bad));
            end
            testCase.verifyEqual(actual, expected, diagnostic);
        end
    end
end

function closeHarness()
if bdIsLoaded('CDL_MIL_Harness')
    sltest.harness.close('CentralDoorLocking_SWC', 'CDL_MIL_Harness');
end
end

function scenarios = defineScenarios()
% Input columns: contact, IsUpdated, distance, driving, lock bits, unlock bits,
% lock count, unlock count, PKE event phase. Counts are one-ms send pulses.
scenarios = struct('Name', {}, 'Inputs', {}, 'Times', {}, 'Expected', {}, ...
    'LockRequests', {}, 'UnlockRequests', {}, 'Passive', {}, 'Previous', {}, ...
    'ResetTimes', {}, 'KeyProximity', {});

x = idle(1.05); t = (0:0.05:1.05)';
scenarios(end+1) = caseOf("Startup_and_locked_retention", x, t, true(size(t)));
x = sendAt(x, 0.049, 'unlock', true);
scenarios(end+1) = caseOf("Unlocked_retention_20_cycles", x, t, [true; false(21,1)]);
x = idle(0.1); t = (0:0.05:0.1)';
scenarios(end+1) = caseOf("Reinitialize_after_prior_unlocked_run", x, t, true(3,1));
scenarios(end).LockRequests = false(3,1); scenarios(end).UnlockRequests = false(3,1);
scenarios(end).Previous = true(3,1); scenarios(end).Passive = false(3,1);
x = idle(1.1); t = (0:0.05:1.1)'; x = sendAt(x, 0.049, 'unlock', true);
x = sendAt(x, 0.099, 'lock', true);
scenarios(end+1) = caseOf("Remote_lock_and_freshness", x, t, [true; false; true(21,1)]);
scenarios(end).LockRequests = [false; false; true; false(20,1)];
scenarios(end).UnlockRequests = [false; true; false(21,1)];

x = idle(0.2); t = (0:0.05:0.2)';
x = sendAt(x, 0.049, 'lock', true); x = sendAt(x, 0.049, 'unlock', true);
x(101:151,4) = 1;
x = sendAt(x, 0.099, 'unlock', true);
scenarios(end+1) = caseOf("Both_buttons_and_driving", x, t, [true; false; true; true; true]);
scenarios(end).LockRequests = [false; true; false; false; false];
scenarios(end).UnlockRequests = [false; true; true; false; false];

x = idle(0.2); x(:,1) = 1; x(:,3) = 5;
x = sendAt(x, 0.049, 'lock', true);
scenarios(end+1) = caseOf("Remote_lock_over_held_passive", x, t, [false; true; false; false; false]);
scenarios(end).Passive = true(5,1);

scenarios(end+1) = proximityScenario(single(5), "Single_threshold_and_no_contact");

x = idle(0.25); t = (0:0.05:0.25)'; x(:,1) = 1;
x = holdAt(x, 0.049, 3, 5); x = holdAt(x, 0.149, 3, 6);
x = sendAt(x, 0.149, 'lock', true);
scenarios(end+1) = caseOf("Held_contact_distance_crossing", x, t, [true; false; false; true; true; true]);
scenarios(end).Passive = [false; true; true; false; false; false];

x = idle(0.2); t = (0:0.05:0.2)';
x(1:100,4) = 1; x(1:100,1) = 1; x(1:100,3) = 4;
x = sendAt(x, 0.049, 'unlock', true);
scenarios(end+1) = caseOf("Driving_consumes_unlock_requests", x, t, true(5,1));
scenarios(end).UnlockRequests = [false; true; false; false; false];
scenarios(end).LockRequests = false(5,1);

x = idle(0.2); x = sendAt(x, 0.049, 'unlock', false);
x = sendAt(x, 0.099, 'unlock', true); x = sendAt(x, 0.149, 'lock', false);
scenarios(end+1) = caseOf("False_payloads", x, t, [true; true; false; false; false]);
scenarios(end).LockRequests = false(5,1);
scenarios(end).UnlockRequests = [false; false; true; false; false];

% 64 cases: set the preceding state, then present each Boolean combination.
x = idle(6.4); t = (0:0.05:6.4)'; expected = true(129,1);
previous = true(129,1); lockReq = false(129,1); unlockReq = false(129,1);
passive = false(129,1);
for k = 0:63
    stateBefore = k>=32; bits = logical(bitget(uint8(mod(k,32)),1:5));
    prep = (2*k+1)*0.05; frame = (2*k+2)*0.05;
    x = holdAt(x, prep-0.001, 1, 0); x = holdAt(x, prep-0.001, 4, 0);
    if stateBefore
        x = sendAt(x, prep-0.001, 'lock', true); lockReq(2*k+2) = true;
    else
        x = sendAt(x, prep-0.001, 'unlock', true); unlockReq(2*k+2) = true;
    end
    expected(2*k+2) = stateBefore;
    x = holdAt(x, frame-0.001, 4, bits(1));
    x = holdAt(x, frame-0.001, 1, bits(4));
    x = holdAt(x, frame-0.001, 3, 6-2*bits(5));
    if bits(2), x = sendAt(x, frame-0.001, 'unlock', true); end
    if bits(3), x = sendAt(x, frame-0.001, 'lock', true); end
    % Requirements decision table: first satisfied row selects its result.
    conditions = [bits(1), bits(2), bits(3), bits(4)&&bits(5), true];
    rowResults = [true, false, true, false, stateBefore];
    expected(2*k+3) = rowResults(find(conditions,1));
    lockReq(2*k+3) = bits(3); unlockReq(2*k+3) = bits(2);
    passive(2*k+3) = bits(4)&&bits(5);
end
previous(2:end) = expected(1:end-1);
scenarios(end+1) = caseOf("Exhaustive_64_priority_state_cases", x, t, expected);
scenarios(end).Previous = previous; scenarios(end).Passive = passive;
scenarios(end).LockRequests = lockReq; scenarios(end).UnlockRequests = unlockReq;

x = idle(0.6); t = (0:0.05:0.6)'; payloads = logical(mod(1:10,2));
x = sendAt(x, 0.049, 'unlock', payloads);
scenarios(end+1) = caseOf("Ten_message_unlock_FIFO", x, t, [true; false(12,1)]);
scenarios(end).LockRequests = false(13,1);
scenarios(end).UnlockRequests = [false; payloads'; false; false];
x = idle(0.6); x = sendAt(x, 0.049, 'lock', payloads);
x = sendAt(x, 0.099, 'unlock', true);
expected = [true; true; false; true(10,1)];
scenarios(end+1) = caseOf("Different_queue_backlogs", x, t, expected);
scenarios(end).LockRequests = [false; payloads'; false; false];
scenarios(end).UnlockRequests = [false; false; true; false(10,1)];

for phase = 1:2
    for eventTime = [0.049 0.05 0.051]
        x = idle(0.15); t = (0:0.001:0.15)';
        x = holdAt(x, eventTime, 1, 1); x = holdAt(x, eventTime, 3, 4);
        x(round(eventTime*1000)+1,9) = phase;
        firstCore = ceil((eventTime-1e-9)/0.05)*0.05;
        expected = t < firstCore-1e-9;
        scenarioName = sprintf('Event_phase%d_at_%dms',phase,round(eventTime*1000));
        scenarios(end+1) = caseOf(string(scenarioName), x, t, expected); %#ok<AGROW>
        scenarios(end).ResetTimes = (0:0.05:0.15)';
        if phase == 2 && eventTime == 0.05
            % An event after core writes eligibility after that frame's reset.
            scenarios(end).ResetTimes = [0; 0.1; 0.15];
        end
    end
end
end

function x = idle(stopTime)
x = zeros(round(stopTime*1000)+1,9); x(:,3) = 6;
end

function x = holdAt(x, time, column, value)
x(max(1,round(time*1000)+1):end,column) = value;
end

function x = sendAt(x, time, button, payloads)
assert(numel(payloads)<=10, 'CDL:QueueDepth', 'At most ten messages per burst.');
row = max(1,round(time*1000)+1);
if strcmp(button,'lock'), bitsColumn = 5; countColumn = 7;
else, bitsColumn = 6; countColumn = 8; end
x(row,bitsColumn) = sum(double(payloads(:)').*2.^(0:numel(payloads)-1));
x(row,countColumn) = numel(payloads);
end

function scenario = caseOf(name, x, times, expected)
scenario = struct('Name',string(name), 'Inputs',x, 'Times',times, ...
    'Expected',logical(expected), 'LockRequests',[], 'UnlockRequests',[], ...
    'Passive',[], 'Previous',[], 'ResetTimes',times, 'KeyProximity',[]);
end

function scenario = proximityScenario(threshold, name)
below = double(threshold-eps(threshold));
above = double(threshold+eps(threshold));
distances = [below double(threshold) above below double(threshold) above];
% Relock before each boundary case so state retention cannot mask eligibility.
x = idle(0.6); t = (0:0.05:0.6)';
expected = true(13,1); passive = false(13,1);
for k = 1:6
    prep = (2*k-1)*0.05; frame = 2*k*0.05;
    x = holdAt(x, prep-0.001, 1, 0);
    x = sendAt(x, prep-0.001, 'lock', true);
    x = holdAt(x, frame-0.001, 3, distances(k));
    x = holdAt(x, frame-0.001, 1, k<=3);
    passive(2*k+1) = k<=2; expected(2*k+1) = ~(k<=2);
end
scenario = caseOf(name, x, t, expected);
scenario.Passive = passive;
end

function dataset = makeDataset(x)
names = {'Rp_Door_Contact_data','Rp_Door_Contact_platform_I_Door_Contact_b_isUpdated', ...
    'Rp_Key_Distance','Rp_Driving','LockPayloadBits','UnlockPayloadBits', ...
    'LockSendCount','UnlockSendCount','PkeEventPhase'};
types = {'logical','logical','single','logical','uint16','uint16','uint8','uint8','uint8'};
dataset = Simulink.SimulationData.Dataset;
times = (0:size(x,1)-1)'*0.001;
for column = 1:9
    series = timeseries(cast(x(:,column),types{column}),times);
    series = setinterpmethod(series,'zoh');
    switch column
        case 1
            signalData = struct('I_Door_Contact_b',series);
        case 3
            signalData = struct('I_Key_Distance_m',series);
        case 4
            signalData = struct('I_Driving_b',series);
        otherwise
            signalData = series;
    end
    dataset = dataset.addElement(signalData,names{column});
end
end

function values = atTimes(traces, name, times)
signal = traces.getElement(name);
series = signal.Values;
if isstruct(series)
    series = series.O_Door_Locked_b;
end
% Last sample wins when multiple serialized invocations share a timestamp.
[uniqueTimes, indices] = unique(round(series.Time,9), 'last');
values = interp1(uniqueTimes, double(series.Data(indices)), round(times,9), 'previous', 'extrap');
assert(all(ismember(values,[0 1])), 'CDL:OutputType', '%s is not Boolean.', name);
values = logical(values(:));
end


