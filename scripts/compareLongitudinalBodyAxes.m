clear;
clc;
close all;

%% 1. Dati comuni
projectFolder = fileparts(fileparts(mfilename("fullpath")));
addpath(projectFolder);
setupProject();
load(fullfile(projectFolder, "data", "polarNACA0012.mat"), "polar");
load(fullfile(projectFolder, "data", "liftCurveParameters.mat"), ...
    "a0", "alpha0L_rad");

nominalAircraft = aircraftParameters();
aWing = a0 / (1 + a0 / (pi * nominalAircraft.e * nominalAircraft.AR));
models = ["linear"; "cfd"];
directions = ["flightpath"; "body"];
bodyResults = struct([]);
equivalenceResults = struct([]);
resultIndex = 0;

%% 2. Trim, impulso e modi negli assi corpo
for modelIndex = 1:numel(models)
    for directionIndex = 1:numel(directions)
        aircraft = nominalAircraft;
        aircraft.wingLiftModel = models(modelIndex);
        aircraft.thrustDirection = directions(directionIndex);
        trim = computeLongitudinalBodyTrim( ...
            aircraft, polar, aWing, alpha0L_rad);
        simulation = simulateBodyElevatorPulseCase( ...
            aircraft, trim, polar, aWing, alpha0L_rad);
        [A, eigenvalues, oscillatoryModes] = linearizeLongitudinalBody( ...
            trim.state0, trim.thrust, trim.deltaElevator_rad, ...
            aircraft, polar, aWing, alpha0L_rad);

        if any(~isfinite(simulation.states), "all")
            error("Stati non finiti per %s, spinta %s.", ...
                models(modelIndex), directions(directionIndex));
        end
        joinError = max(abs(simulation.segmentEndStates(1:2, :) - ...
            simulation.segmentStartStates(2:3, :)), [], "all");
        if joinError > 1e-12
            error("Discontinuita dello stato negli assi corpo.");
        end

        dynamics = @(t, state) longitudinalBodyDynamics( ...
            t, state, trim.thrust, trim.deltaElevator_rad, ...
            aircraft, polar, aWing, alpha0L_rad);
        options = odeset("RelTol", 1e-8, "AbsTol", 1e-10, "MaxStep", 0.1);
        [~, noPulseStates] = ode45(dynamics, [0, 20], trim.state0, options);
        dynamicError = noPulseStates(:, 1:4) - trim.state0(1:4).';
        altitudeError = noPulseStates(:, 6) - trim.state0(6);
        holdError = max(abs([dynamicError, altitudeError]), [], "all");
        if holdError > 1e-6
            error("Il trim in assi corpo non viene mantenuto.");
        end

        resultIndex = resultIndex + 1;
        bodyResults(resultIndex).model = models(modelIndex);
        bodyResults(resultIndex).thrustDirection = directions(directionIndex);
        bodyResults(resultIndex).aircraft = aircraft;
        bodyResults(resultIndex).trim = trim;
        bodyResults(resultIndex).simulation = simulation;
        bodyResults(resultIndex).A = A;
        bodyResults(resultIndex).eigenvalues = eigenvalues;
        bodyResults(resultIndex).oscillatoryModes = oscillatoryModes;
        bodyResults(resultIndex).joinError = joinError;
        bodyResults(resultIndex).holdError = holdError;
        bodyResults(resultIndex).maxAbsAlpha_deg = max(abs( ...
            simulation.alpha_deg - trim.alpha_deg));
        bodyResults(resultIndex).maxAbsPitchRate_deg_s = max(abs( ...
            rad2deg(simulation.states(:, 3))));
        bodyResults(resultIndex).maxAbsV_m_s = max(abs( ...
            simulation.V - trim.V));
        bodyResults(resultIndex).deltaH20_m = simulation.states(end, 6);
    end
end

%% 3. Equivalenza con il modello storico per spinta lungo la traiettoria
commonTime = linspace(0, 20, 1001).';
for modelIndex = 1:numel(models)
    aircraft = nominalAircraft;
    aircraft.wingLiftModel = models(modelIndex);
    legacyTrim = computeLongitudinalTrim( ...
        aircraft, polar, aWing, alpha0L_rad);
    legacySimulation = simulateElevatorPulseCase( ...
        aircraft, legacyTrim, polar, aWing, alpha0L_rad);
    [~, legacyEigenvalues] = linearizeLongitudinal( ...
        legacySimulation.state0, legacySimulation.thrust, ...
        legacyTrim.deltaElevator_rad, aircraft, polar, aWing, alpha0L_rad);

    bodyIndex = find([bodyResults.model] == models(modelIndex) & ...
        [bodyResults.thrustDirection] == "flightpath", 1);
    bodyResult = bodyResults(bodyIndex);
    bodySimulation = bodyResult.simulation;

    legacyValues = [
        legacySimulation.states(:, 1), ...
        legacySimulation.states(:, 2), ...
        legacySimulation.states(:, 3), ...
        legacySimulation.states(:, 4), ...
        legacySimulation.states(:, 5)];
    bodyAlpha_rad = deg2rad(bodySimulation.alpha_deg);
    bodyValues = [
        bodySimulation.V, ...
        bodySimulation.states(:, 4) - bodyAlpha_rad, ...
        bodySimulation.states(:, 4), ...
        bodySimulation.states(:, 3), ...
        bodySimulation.states(:, 6)];
    legacyCommon = interp1(legacySimulation.time, ...
        legacyValues, commonTime, "linear");
    bodyCommon = interp1(bodySimulation.time, ...
        bodyValues, commonTime, "linear");
    maxStateDifferences = max(abs(bodyCommon - legacyCommon), [], 1);
    if any(maxStateDifferences > 1e-5)
        error("Il modello in assi corpo non riproduce il riferimento %s.", ...
            models(modelIndex));
    end

    sortedLegacy = sortEigenvalues(legacyEigenvalues);
    sortedBody = sortEigenvalues(bodyResult.eigenvalues);
    maxEigenvalueDifference = max(abs(sortedBody - sortedLegacy));
    if maxEigenvalueDifference > 1e-4
        error("Gli autovalori in assi corpo non riproducono il riferimento.");
    end

    equivalenceResults(modelIndex).model = models(modelIndex);
    equivalenceResults(modelIndex).maxStateDifferences = maxStateDifferences;
    equivalenceResults(modelIndex).maxEigenvalueDifference = ...
        maxEigenvalueDifference;
end

%% 4. Riepilogo
report = sprintf("PONTE LONGITUDINALE IN ASSI CORPO\n");
report = [report sprintf( ...
    "Stato: [u, w, q_pitch, theta, x, h]. Assi: x avanti, z in basso.\n")];
report = [report sprintf( ...
    "flightpath verifica il modello storico; body prepara la convenzione 6-DOF.\n\n")];
report = [report sprintf( ...
    "Modello  Spinta      alpha_trim  delta_e_trim  T_trim     max|dAlpha|  max|q|     max|dV|   dH(20s)\n")];
report = [report sprintf( ...
    "                     deg         deg           N          deg          deg/s      m/s       m\n")];
for k = 1:numel(bodyResults)
    result = bodyResults(k);
    report = [report sprintf( ...
        "%-7s  %-10s  %10.6f  %12.6f  %9.6f  %11.6f  %9.6f  %9.6f  %+9.6f\n", ...
        char(result.model), char(result.thrustDirection), ...
        result.trim.alpha_deg, result.trim.deltaElevator_deg, ...
        result.trim.thrust, result.maxAbsAlpha_deg, ...
        result.maxAbsPitchRate_deg_s, result.maxAbsV_m_s, ...
        result.deltaH20_m)];
end
report = [report sprintf("\nEquivalenza flightpath con il modello storico:\n")];
for k = 1:numel(equivalenceResults)
    result = equivalenceResults(k);
    differences = result.maxStateDifferences;
    report = [report sprintf( ...
        "%s: max dV=%.3e, dgamma=%.3e, dtheta=%.3e, dq=%.3e, dh=%.3e; dlambda=%.3e\n", ...
        char(result.model), differences(1), differences(2), ...
        differences(3), differences(4), differences(5), ...
        result.maxEigenvalueDifference)];
end
report = [report sprintf("\nControlli body:\n")];
for k = 1:numel(bodyResults)
    result = bodyResults(k);
    report = [report sprintf( ...
        "%s/%s: residuo=%.3e N, M=%.3e N*m, tenuta=%.3e, raccordo=%.3e\n", ...
        char(result.model), char(result.thrustDirection), ...
        result.trim.forceResidual, result.trim.M_total, ...
        result.holdError, result.joinError)];
    for j = 1:numel(result.eigenvalues)
        lambda = result.eigenvalues(j);
        report = [report sprintf("  lambda=%+.9f %+.9fi [1/s]\n", ...
            real(lambda), imag(lambda))];
    end
end

resultsFolder = fullfile(projectFolder, "results");
fprintf("%s", report);
fid = fopen(fullfile(resultsFolder, ...
    "longitudinal_body_axis_summary.txt"), "w");
if fid < 0
    error("Impossibile salvare il riepilogo degli assi corpo.");
end
fprintf(fid, "%s", report);
fclose(fid);
save(fullfile(resultsFolder, "longitudinal_body_axis_comparison.mat"), ...
    "bodyResults", "equivalenceResults");

%% 5. Figura
fig = figure("Name", "Ponte longitudinale in assi corpo", ...
    "Position", [100, 100, 1200, 900]);
tiledlayout(3, 2);
for modelIndex = 1:numel(models)
    modelResults = bodyResults([bodyResults.model] == models(modelIndex));
    nexttile(modelIndex);
    hold on;
    for k = 1:numel(modelResults)
        result = modelResults(k);
        plot(result.simulation.time, ...
            result.simulation.alpha_deg - result.trim.alpha_deg, ...
            "LineWidth", 1.3);
    end
    grid on; xlabel("Tempo [s]"); ylabel("Delta alpha [deg]");
    title(sprintf("%s: angolo d'attacco", upper(char(models(modelIndex)))));
    legend("Spinta traiettoria", "Spinta corpo", "Location", "best");

    nexttile(2 + modelIndex);
    hold on;
    for k = 1:numel(modelResults)
        result = modelResults(k);
        plot(result.simulation.time, ...
            rad2deg(result.simulation.states(:, 3)), "LineWidth", 1.3);
    end
    grid on; xlabel("Tempo [s]"); ylabel("q pitch [deg/s]");
    title(sprintf("%s: velocita di beccheggio", upper(char(models(modelIndex)))));

    nexttile(4 + modelIndex);
    hold on;
    for k = 1:numel(modelResults)
        result = modelResults(k);
        plot(result.simulation.time, ...
            result.simulation.V - result.trim.V, "LineWidth", 1.3);
    end
    grid on; xlabel("Tempo [s]"); ylabel("Delta V [m/s]");
    title(sprintf("%s: velocita", upper(char(models(modelIndex)))));
end
exportgraphics(fig, fullfile(resultsFolder, ...
    "longitudinal_body_axis_comparison.png"), "Resolution", 180);

function sorted = sortEigenvalues(values)
    [~, order] = sortrows([imag(values), real(values)], [1, 2]);
    sorted = values(order);
end
