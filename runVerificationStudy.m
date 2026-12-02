function runVerificationStudy(outputDir)
%RUNVERIFICATIONSTUDY Resolve the lift-model difference and test tail sensitivity.

    root = setupProject();
    if nargin == 0
        outputDir = fullfile(root, "results", "verification");
    end
    cfdFile = fullfile(root, "data", "cfd_results.csv");
    ladsonFile = fullfile(root, "data", "reference", "CLCD_Ladson_expdata.dat");
    polar = loadCfdPolar(cfdFile);
    [a0, alpha0L_rad] = fitSectionLift(polar);
    aircraft = aircraftParameters();
    aircraft.thrustDirection = "body";
    aircraft.V0 = 52;
    aircraft.pitchRateTailScale = 1;
    inducedLiftDenominator = pi * aircraft.e * aircraft.AR;
    aWing = a0 / (1 + a0 / inducedLiftDenominator);

    % The full comparison uses the same sampling grid at every ODE setting.
    absTol = 10.^(-10:-1:-14).';
    relTol = 100 * absTol;
    maxStep_s = (0.20 ./ 2.^(0:4)).';
    sampleStep_s = 0.005;
    levels = numel(maxStep_s);
    refinement = table((1:levels).', relTol, absTol, maxStep_s, ...
        repmat(sampleStep_s, levels, 1), ...
        'VariableNames', {'level', 'rel_tol', 'abs_tol', 'max_step_s', 'sample_step_s'});
    comparisonColumns = {'max_gap_20s_deg', 'max_gap_150s_deg', 'time_of_max_gap_s', ...
        'gap_change_vs_previous_deg', 'linear_change_vs_previous_deg', 'cfd_change_vs_previous_deg'};
    comparisons = nan(levels, numel(comparisonColumns));
    previous = [];
    previousTime = [];
    for level = 1:levels
        [t, alpha] = runPair(aircraft, polar, aWing, alpha0L_rad, ...
            sampleStep_s, relTol(level), absTol(level), maxStep_s(level));
        gap = alpha(:, 2) - alpha(:, 1);
        [maxGap, index] = max(abs(gap));
        comparisons(level, 1:3) = [max(abs(gap(t <= 20))), maxGap, t(index)];
        if ~isempty(previous)
            if ~isequal(t, previousTime)
                error("runVerificationStudy:TimeGridMismatch", ...
                    "Refinement levels must use the same time grid.");
            end
            changes = alpha - previous;
            comparisons(level, 4:6) = [max(abs(changes(:, 2) - changes(:, 1))), ...
                max(abs(changes), [], 1)];
        end
        previous = alpha;
        previousTime = t;
    end
    refinement = [refinement, array2table(comparisons, 'VariableNames', comparisonColumns)];

    speeds = [52, 42, 29];
    tailScales = [0, 0.5, 1, 1.5];
    models = ["linear", "cfd"];
    summaries = table();
    for speed = speeds
        aircraft.V0 = speed;
        for model = models
            aircraft.wingLiftModel = model;
            for kq = tailScales
                aircraft.pitchRateTailScale = kq;
                [trim, history] = runCase(aircraft, polar, aWing, alpha0L_rad, ...
                    sampleStep_s, relTol(end), absTol(end), maxStep_s(end));
                [~, ~, modes] = linearizeLongitudinalBody(trim.state0, trim.thrust, ...
                    trim.deltaElevator_rad, aircraft, polar, aWing, alpha0L_rad);
                if numel(modes) ~= 2
                    error("runVerificationStudy:MissingMode", ...
                        "Expected two oscillatory pairs for %s at %g m/s, kq = %g.", model, speed, kq);
                end
                shortPeriod = modes(1);
                wingLift = wingLiftCoefficient(trim.alpha_rad, aircraft, polar, aWing, alpha0L_rad);
                sectionAlpha_deg = rad2deg(trim.alpha_rad - wingLift / inducedLiftDenominator);
                row = table(speed, model, kq, trim.alpha_deg, sectionAlpha_deg, ...
                    max(abs(history.alpha_deg - trim.alpha_deg)), ...
                    max(abs(rad2deg(history.states(:, 3)))), -real(shortPeriod) / abs(shortPeriod), ...
                    real(shortPeriod), imag(shortPeriod), max(history.alpha_deg), ...
                    'VariableNames', {'speed_m_s', 'model', 'tail_rate_scale', 'trim_alpha_deg', ...
                    'trim_section_alpha_deg', 'peak_abs_delta_alpha_deg', 'peak_abs_q_deg_s', ...
                    'short_period_damping_ratio', 'short_period_real_per_s', ...
                    'short_period_imag_per_s', 'maximum_alpha_deg'});
                summaries = [summaries; row]; %#ok<AGROW>
            end
        end
    end

    evidence = availableFluentEvidence(cfdFile, benchmarkLadson(polar, ladsonFile));
    if ~isfolder(outputDir)
        mkdir(outputDir);
    end
    writetable(refinement, fullfile(outputDir, "ode_refinement.csv"));
    writetable(table(t, alpha(:, 1), alpha(:, 2), gap, ...
        'VariableNames', {'time_s', 'linear_delta_alpha_deg', 'cfd_delta_alpha_deg', 'gap_deg'}), ...
        fullfile(outputDir, "nominal_waveforms.csv"));
    writetable(summaries, fullfile(outputDir, "trim_and_tail.csv"));
    writetable(evidence, fullfile(outputDir, "fluent_evidence.csv"));
    disp(refinement);
    fprintf("Verification results: %s\n", outputDir);
end

function [t, alpha] = runPair(aircraft, polar, aWing, alpha0L_rad, sampleStep, relTol, absTol, maxStep)
    models = ["linear", "cfd"];
    for k = 1:numel(models)
        aircraft.wingLiftModel = models(k);
        [trim, history] = runCase(aircraft, polar, aWing, alpha0L_rad, ...
            sampleStep, relTol, absTol, maxStep);
        if k == 1
            t = history.time;
            alpha = zeros(numel(t), numel(models));
        elseif ~isequal(t, history.time)
            error("runVerificationStudy:TimeGridMismatch", "The models must use the same time grid.");
        end
        alpha(:, k) = history.alpha_deg - trim.alpha_deg;
    end
end

function [trim, history] = runCase(aircraft, polar, aWing, alpha0L_rad, sampleStep, relTol, absTol, maxStep)
    trim = computeLongitudinalBodyTrim(aircraft, polar, aWing, alpha0L_rad);
    if abs(trim.forceResidual) > 1e-6 || abs(trim.M_total) > 1e-6
        error("runVerificationStudy:TrimResidual", "The equilibrium force or moment residual is too large.");
    end
    history = simulateBodyElevatorPulseCase(aircraft, trim, polar, aWing, alpha0L_rad, ...
        EndTime=150, SampleStep=sampleStep, RelTol=relTol, AbsTol=absTol, MaxStep=maxStep);
end

function evidence = availableFluentEvidence(cfdFile, benchmark)
    raw = readtable(cfdFile);
    meshes = ["225x65"; "449x129"; "897x257"];
    angles_deg = [0; 10];
    evidence = table(repelem(angles_deg, numel(meshes)), repmat(meshes, numel(angles_deg), 1), ...
        repmat("missing_case", numel(meshes) * numel(angles_deg), 1), ...
        'VariableNames', {'alpha_deg', 'mesh', 'force_history_status'});
    columns = {'iteration', 'cl', 'cd', 'cl_window_std', 'cd_window_std', ...
        'ladson_cl_mean', 'ladson_cd_mean', 'cl_minus_ladson_mean', 'cd_minus_ladson_mean'};
    values = nan(height(evidence), numel(columns));
    for k = 1:height(evidence)
        measured = benchmark.points(benchmark.points.alpha_deg == evidence.alpha_deg(k), :);
        values(k, 6:7) = [measured.cl_mean, measured.cd_mean];
        row = raw(string(raw.mesh) == evidence.mesh(k) & raw.alpha_deg == evidence.alpha_deg(k), :);
        if isempty(row)
            continue
        end
        values(k, 1:3) = [row.iteration, row.cl, row.cd];
        values(k, 8:9) = [row.cl, row.cd] - values(k, 6:7);
        evidence.force_history_status(k) = string(row.reported_as);
        if evidence.force_history_status(k) == "mean_last_200_iterations"
            values(k, 4:5) = [row.cl_std, row.cd_std];
        end
    end
    evidence = [evidence, array2table(values, 'VariableNames', columns)];
end
