function study = studyLongitudinalSensitivity(aircraft, polar, benchmark, conditions)
%STUDYLONGITUDINALSENSITIVITY Compare wing lift laws and measured profile drag.

    [a0, alpha0L_rad] = fitSectionLift(polar);
    aWing = a0 / (1 + a0 / (pi * aircraft.e * aircraft.AR));
    aircraft.thrustDirection = "body";
    sampledSpeeds = [29, 34, 42, 52, 65];
    checkSpeeds = [29, 52];
    referenceSpeeds = (26:65).';
    dragNames = string({benchmark.series.label}).';
    scenarios = [repelem(["linear"; "cfd"], numel(referenceSpeeds)); ...
        repelem(dragNames, numel(checkSpeeds))];
    speeds = [repmat(referenceSpeeds, 2, 1); repmat(checkSpeeds.', numel(dragNames), 1)];
    nCases = numel(speeds);
    soundSpeed_m_s = sqrt(conditions.gamma * conditions.gas_constant * conditions.temperature);

    flight = table(scenarios, speeds, ...
        aircraft.rho * speeds * aircraft.c_bar / conditions.viscosity, speeds / soundSpeed_m_s, ...
        repmat("ok", nCases, 1), repmat("not_evaluated", nCases, 1), ...
        repmat("not_requested", nCases, 1), ...
        'VariableNames', {'scenario', 'speed_m_s', 'reynolds', 'mach', ...
        'trim_status', 'mode_status', 'pulse_status'});
    outputs = {'alpha_trim_deg', 'elevator_trim_deg', 'thrust_trim_N', ...
        'force_residual_N', 'moment_residual_Nm', 'polar_margin_deg', ...
        'max_real_eigenvalue_per_s', 'alpha_min_deg', 'alpha_max_deg', ...
        'peak_delta_alpha_deg', 'peak_q_deg_s', 'peak_delta_speed_m_s', ...
        'delta_h_150s_m'};
    flight = [flight, array2table(nan(nCases, numel(outputs)), 'VariableNames', outputs)];
    spectra = complex(nan(4, nCases));
    histories = cell(nCases, 1);
    check = table('Size', [0, 7], ...
        'VariableTypes', {'string', 'double', 'double', 'double', 'double', 'double', 'double'}, ...
        'VariableNames', {'scenario', 'speed_m_s', 'max_alpha_change_deg', ...
        'max_q_change_deg_s', 'max_speed_change_m_s', 'max_altitude_change_m', ...
        'max_eigenvalue_change_per_s'});

    for k = 1:nCases
        scenario = scenarios(k);
        aircraft.V0 = speeds(k);
        casePolar = polar;
        aircraft.wingLiftModel = "linear";
        if scenario ~= "linear"
            aircraft.wingLiftModel = "cfd";
        end
        dragIndex = find(dragNames == scenario, 1);
        if ~isempty(dragIndex)
            common = benchmark.points.common_support;
            casePolar = polar(common, :);
            casePolar.cd = benchmark.dragBySeries(common, dragIndex);
        end
        limits_rad = longitudinalAlphaDomain(aircraft, casePolar);
        try
            trim = computeLongitudinalBodyTrim(aircraft, casePolar, aWing, alpha0L_rad);
        catch exception
            if exception.identifier ~= "computeLongitudinalBodyTrim:NoBracket"
                rethrow(exception)
            end
            flight.trim_status(k) = "no_trim_bracket";
            if ismember(speeds(k), sampledSpeeds)
                flight.pulse_status(k) = "no_trim";
            end
            continue
        end
        if abs(trim.forceResidual) > 1e-6 || abs(trim.M_total) > 1e-6 || ...
                max(abs(trim.stateDot0([1:4, 6]))) > 1e-6
            error("studyLongitudinalSensitivity:TrimResidual", ...
                "The %s trim at %g m/s did not meet equilibrium tolerances.", scenario, speeds(k));
        end
        flight{k, {'alpha_trim_deg', 'elevator_trim_deg', 'thrust_trim_N', ...
            'force_residual_N', 'moment_residual_Nm', 'polar_margin_deg'}} = ...
            [trim.alpha_deg, trim.deltaElevator_deg, trim.thrust, trim.forceResidual, ...
            trim.M_total, rad2deg(min(abs(trim.alpha_rad - limits_rad)))];

        [eigenvalues, modeStatus] = trimSpectrum(trim, aircraft, casePolar, aWing, alpha0L_rad, 1);
        flight.mode_status(k) = modeStatus;
        spectra(:, k) = eigenvalues;
        flight.max_real_eigenvalue_per_s(k) = max(real(eigenvalues));
        if ~ismember(speeds(k), sampledSpeeds)
            continue
        end
        [history, pulseStatus] = pulse(aircraft, trim, casePolar, aWing, alpha0L_rad, 1);
        flight.pulse_status(k) = pulseStatus;
        if isempty(history)
            continue
        end
        histories{k} = history;
        flight{k, {'alpha_min_deg', 'alpha_max_deg', 'peak_delta_alpha_deg', ...
            'peak_q_deg_s', 'peak_delta_speed_m_s', 'delta_h_150s_m'}} = ...
            [min(history.alpha_deg), max(history.alpha_deg), ...
            max(abs(history.alpha_deg - trim.alpha_deg)), ...
            max(abs(rad2deg(history.states(:, 3)))), ...
            max(abs(history.V - trim.V)), history.states(end, 6) - trim.state0(6)];

        if ismember(speeds(k), checkSpeeds)
            [refined, refinedStatus] = pulse(aircraft, trim, casePolar, aWing, alpha0L_rad, 0.1);
            if refinedStatus ~= "ok"
                error("studyLongitudinalSensitivity:RefinementFailed", ...
                    "The refined pulse failed for %s at %g m/s.", scenario, speeds(k));
            end
            refinedEigenvalues = trimSpectrum(trim, aircraft, casePolar, aWing, alpha0L_rad, 0.5);
            change = historyDifference(history, refined);
            check(end + 1, :) = {scenario, speeds(k), change(1), change(2), change(3), ...
                max(abs(history.states(:, 6) - refined.states(:, 6))), ...
                spectrumDifference(eigenvalues, refinedEigenvalues)}; %#ok<AGROW>
        end
    end

    study.flight = flight;
    study.histories = histories;
    study.spectra = spectra;
    study.modes = table(repelem(scenarios, 4), repelem(speeds, 4), ...
        repmat((1:4).', nCases, 1), real(spectra(:)), imag(spectra(:)), ...
        'VariableNames', {'scenario', 'speed_m_s', 'index', 'real_per_s', 'imag_per_s'});
    study.comparisons = compareCases(flight, spectra, histories);
    study.refinement = check;
end

function [eigenvalues, status] = trimSpectrum(trim, aircraft, polar, aWing, alpha0L_rad, stepScale)
    try
        [~, eigenvalues] = linearizeLongitudinalBody(trim.state0, trim.thrust, ...
            trim.deltaElevator_rad, aircraft, polar, aWing, alpha0L_rad, stepScale);
        [~, order] = sortrows([imag(eigenvalues), real(eigenvalues)]);
        eigenvalues = eigenvalues(order);
        status = "ok";
    catch exception
        if exception.identifier ~= "linearizeLongitudinalBody:NonSmoothTrim"
            rethrow(exception)
        end
        eigenvalues = complex(nan(4, 1));
        status = "polar_knot_or_boundary";
    end
end

function [history, status] = pulse(aircraft, trim, polar, aWing, alpha0L_rad, refinement)
    maxStep = 0.10;
    if refinement < 1
        maxStep = maxStep / 2;
    end
    try
        history = simulateBodyElevatorPulseCase(aircraft, trim, polar, aWing, alpha0L_rad, ...
            EndTime=150, SampleStep=0.01, RelTol=refinement*1e-9, ...
            AbsTol=refinement*1e-11, MaxStep=maxStep);
        status = "ok";
    catch exception
        if ~ismember(string(exception.identifier), ...
                ["airfoilCoefficients:OutOfRange", "wingLiftCoefficient:OutOfRange"])
            rethrow(exception)
        end
        history = [];
        status = "outside_polar_evaluation";
    end
end

function comparisons = compareCases(flight, spectra, histories)
    cases = find(flight.scenario ~= "linear");
    differences = nan(numel(cases), 7);
    references = repmat("cfd", numel(cases), 1);
    references(flight.scenario(cases) == "cfd") = "linear";
    outputs = {'alpha_trim_deg', 'elevator_trim_deg', 'thrust_trim_N'};
    for k = 1:numel(cases)
        current = cases(k);
        reference = find(flight.scenario == references(k) & ...
            flight.speed_m_s == flight.speed_m_s(current), 1);
        differences(k, 1:3) = flight{current, outputs} - flight{reference, outputs};
        differences(k, 4) = spectrumDifference(spectra(:, current), spectra(:, reference));
        if ~isempty(histories{current}) && ~isempty(histories{reference})
            alphaTrimDifference = flight.alpha_trim_deg(current) - flight.alpha_trim_deg(reference);
            differences(k, 5:7) = historyDifference( ...
                histories{current}, histories{reference}, alphaTrimDifference);
        end
    end
    comparisons = table(flight.scenario(cases), references, flight.speed_m_s(cases), ...
        'VariableNames', {'scenario', 'reference', 'speed_m_s'});
    comparisons = [comparisons, array2table(differences, 'VariableNames', ...
        {'delta_alpha_trim_deg', 'delta_elevator_trim_deg', 'delta_thrust_trim_N', ...
        'max_eigenvalue_difference_per_s', 'max_delta_alpha_waveform_difference_deg', ...
        'max_q_waveform_difference_deg_s', 'max_delta_speed_waveform_difference_m_s'})];
end

function change = historyDifference(current, reference, alphaTrimDifference)
    if nargin < 3
        alphaTrimDifference = 0;
    end
    if ~isequal(current.time, reference.time)
        error("studyLongitudinalSensitivity:TimeGrid", ...
            "Paired pulse trajectories must share the same sample times.");
    end
    change = [max(abs(current.alpha_deg - reference.alpha_deg - alphaTrimDifference)), ...
        max(abs(rad2deg(current.states(:, 3) - reference.states(:, 3)))), ...
        max(abs(current.V - reference.V))];
end

function difference = spectrumDifference(current, reference)
    if any(~isfinite([current; reference]))
        difference = NaN;
        return
    end
    orders = perms(1:numel(reference));
    candidates = reshape(reference(orders), size(orders));
    difference = min(max(abs(candidates - current.'), [], 2));
end
