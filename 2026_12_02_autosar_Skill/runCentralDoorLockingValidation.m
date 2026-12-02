function results = runCentralDoorLockingValidation(selected)
%RUNCENTRALDOORLOCKINGVALIDATION Run the class-based Central Door Locking tests.
%   RESULTS = runCentralDoorLockingValidation runs all 19 MIL scenarios and
%   returns a matlab.unittest.TestResult array.
%   RESULTS = runCentralDoorLockingValidation("Ten_message_unlock_FIFO")
%   runs one scenario. SELECTED may contain multiple exact scenario names.
%   Run from the workspace root. Traces and validation-summary.json are saved
%   under tests/results. The function throws if any test fails or is incomplete.
%   To run directly with the framework, use:
%       results = runtests("CentralDoorLockingTest.m");

if nargin == 0
    selected = strings(0);
end
assert(isfile('CentralDoorLocking_SWC.slx'), 'CDL:WorkingFolder', ...
    'Run from the CentralDoorLocking workspace root.');
testFile = fullfile(pwd, 'CentralDoorLockingTest.m');
suite = testsuite(testFile);
if ~isempty(selected)
    names = extractAfter(string({suite.Name}), "/");
    suite = suite(ismember(names, string(selected)));
    assert(~isempty(suite), 'CDL:UnknownScenario', 'No scenario matched.');
end
results = run(suite);

resultFolder = fullfile(pwd, 'tests', 'results');
if ~isfolder(resultFolder)
    mkdir(resultFolder);
end
scenarios = struct('Name', {}, 'Passed', {}, 'Checks', {}, 'Diagnostic', {});
for idx = 1:numel(results)
    name = extractAfter(string(results(idx).Name), "/");
    checks = 0;
    if results(idx).Passed
        saved = load(fullfile(resultFolder, name + ".mat"), 'scenario');
        scenario = saved.scenario;
        checks = numel(scenario.Times) + numel(scenario.ResetTimes) + ...
            numel(scenario.LockRequests) + numel(scenario.UnlockRequests) + ...
            numel(scenario.Passive) + numel(scenario.Previous);
    end
    records = results(idx).Details.DiagnosticRecord;
    reports = strings(numel(records), 1);
    for recordIdx = 1:numel(records)
        reports(recordIdx) = string(records(recordIdx).Report);
    end
    diagnostic = "";
    if ~isempty(reports)
        diagnostic = join(reports, newline);
    end
    scenarios(end+1) = struct('Name', name, 'Passed', results(idx).Passed, ...
        'Checks', checks, 'Diagnostic', diagnostic); %#ok<AGROW>
end
summary = struct('Release', string(version), 'Timestamp', string(datetime('now')), ...
    'Scenarios', scenarios, 'Passed', all([results.Passed]), ...
    'TotalChecks', sum([scenarios.Checks]));
summaryFile = fullfile(resultFolder, 'validation-summary.json');
fileID = fopen(summaryFile, 'w');
assert(fileID >= 0, 'CDL:SummaryFile', 'Cannot write validation summary.');
fileCleanup = onCleanup(@() fclose(fileID));
fprintf(fileID, '%s\n', jsonencode(summary, PrettyPrint=true));
assertSuccess(results);
end
