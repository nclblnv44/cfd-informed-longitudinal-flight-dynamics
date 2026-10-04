clear;
clc;
close all;

%% 1. Dati comuni e scenari
projectFolder = fileparts(fileparts(mfilename("fullpath")));
addpath(projectFolder);
setupProject();
load(fullfile(projectFolder, "data", "polarNACA0012.mat"), "polar");

nominalAircraft = aircraftParameters();
efficiencyValues = [0.60, 0.70, 0.80, 0.90, 1.00];
[nominalA0, nominalAlpha0L_rad] = fitLocalLift(polar);
efficiencyResults = struct([]);

%% 2. Sensibilita all'efficienza di ala finita
for k = 1:numel(efficiencyValues)
    aircraft = nominalAircraft;
    aircraft.e = efficiencyValues(k);
    efficiencyResults(k).efficiency = aircraft.e;
    efficiencyResults(k).comparison = evaluateComparison( ...
        aircraft, polar, nominalA0, nominalAlpha0L_rad);
end

nominalIndex = find(abs(efficiencyValues - nominalAircraft.e) < 1e-12, 1);
nominalComparison = efficiencyResults(nominalIndex).comparison;
reference = [ ...
    3.572781, -4.821444, 330.350994, 0.346727, 1.639474; ...
    3.569632, -4.817190, 330.332486, 0.346948, 1.639197];
for modelIndex = 1:2
    result = nominalComparison.caseResults(modelIndex);
    observed = [result.trim.alpha_deg, result.trim.deltaElevator_deg, ...
        result.trim.thrust, result.maxAbsAlpha_deg, ...
        result.maxAbsPitchRate_deg_s];
    if any(abs(observed - reference(modelIndex, :)) > 5e-5)
        error("Il caso nominale e=0.80 non riproduce il riferimento.");
    end
end

%% 3. Robustezza leave-one-out dei soli valori cl interni
interiorIndices = 2:(height(polar) - 1);
leaveOneOutResults = struct([]);
for k = 1:numel(interiorIndices)
    row = interiorIndices(k);
    polarVariant = polar;
    neighborRows = [row - 1, row + 1];
    reconstructedCl = interp1( ...
        polar.alpha_deg(neighborRows), polar.cl(neighborRows), ...
        polar.alpha_deg(row), "linear");
    originalCl = polar.cl(row);
    polarVariant.cl(row) = reconstructedCl;
    [variantA0, variantAlpha0L_rad] = fitLocalLift(polarVariant);

    leaveOneOutResults(k).removedAlpha_deg = polar.alpha_deg(row);
    leaveOneOutResults(k).originalCl = originalCl;
    leaveOneOutResults(k).reconstructedCl = reconstructedCl;
    leaveOneOutResults(k).a0 = variantA0;
    leaveOneOutResults(k).alpha0L_rad = variantAlpha0L_rad;
    leaveOneOutResults(k).comparison = evaluateComparison( ...
        nominalAircraft, polarVariant, variantA0, variantAlpha0L_rad);
end

%% 4. Riepilogo testuale
report = sprintf("SENSIBILITA ALA FINITA E ROBUSTEZZA DEI PUNTI CFD\n");
report = [report sprintf( ...
    "e e variato come scenario, non come incertezza misurata.\n")];
report = [report sprintf( ...
    "Leave-one-out: solo cl interno e ricostruito dai due vicini; cd e cm restano nominali.\n\n")];
report = [report sprintf( ...
    "e     alphaL    alphaCFD  dAlphaTrim  maxDiffRisposta  maxdAlphaL  maxdAlphaCFD  maxqL     maxqCFD\n")];
report = [report sprintf( ...
    "      deg       deg       deg         deg               deg         deg           deg/s     deg/s\n")];
for k = 1:numel(efficiencyResults)
    comparison = efficiencyResults(k).comparison;
    linearResult = comparison.caseResults(1);
    cfdResult = comparison.caseResults(2);
    report = [report sprintf( ...
        "%.2f  %8.5f  %8.5f  %+10.6f  %15.9f  %10.6f  %12.6f  %9.6f  %9.6f\n", ...
        efficiencyResults(k).efficiency, ...
        linearResult.trim.alpha_deg, cfdResult.trim.alpha_deg, ...
        cfdResult.trim.alpha_deg - linearResult.trim.alpha_deg, ...
        comparison.maxAbsAlphaResponseDifference_deg, ...
        linearResult.maxAbsAlpha_deg, cfdResult.maxAbsAlpha_deg, ...
        linearResult.maxAbsPitchRate_deg_s, ...
        cfdResult.maxAbsPitchRate_deg_s)];
end

report = [report sprintf("\nLeave-one-out a e=0.80:\n")];
report = [report sprintf( ...
    "alpha  clOriginale  clRicostruito  a0          dAlphaTrim  maxDiffRisposta  dPiccoAlphaCFD\n")];
report = [report sprintf( ...
    "deg                              rad^-1      deg         deg               deg\n")];
nominalCfdPeak = nominalComparison.caseResults(2).maxAbsAlpha_deg;
for k = 1:numel(leaveOneOutResults)
    result = leaveOneOutResults(k);
    comparison = result.comparison;
    linearCase = comparison.caseResults(1);
    cfdCase = comparison.caseResults(2);
    report = [report sprintf( ...
        "%+5.0f  %+11.7f  %+13.7f  %10.6f  %+10.6f  %15.9f  %+14.9f\n", ...
        result.removedAlpha_deg, result.originalCl, ...
        result.reconstructedCl, result.a0, ...
        cfdCase.trim.alpha_deg - linearCase.trim.alpha_deg, ...
        comparison.maxAbsAlphaResponseDifference_deg, ...
        cfdCase.maxAbsAlpha_deg - nominalCfdPeak)];
end

maxLeaveOneOutResponseDifference = max(arrayfun( ...
    @(result) result.comparison.maxAbsAlphaResponseDifference_deg, ...
    leaveOneOutResults));
report = [report sprintf( ...
    "\nMassimo leave-one-out della differenza di risposta: %.9f deg\n", ...
    maxLeaveOneOutResponseDifference)];

resultsFolder = fullfile(projectFolder, "results");
fprintf("%s", report);
fid = fopen(fullfile(resultsFolder, ...
    "finite_wing_sensitivity_summary.txt"), "w");
if fid < 0
    error("Impossibile salvare il riepilogo della sensibilita.");
end
fprintf(fid, "%s", report);
fclose(fid);
save(fullfile(resultsFolder, "finite_wing_sensitivity.mat"), ...
    "efficiencyResults", "leaveOneOutResults", ...
    "maxLeaveOneOutResponseDifference", "reference");

%% 5. Figure
trimDifference_deg = arrayfun(@(result) ...
    result.comparison.caseResults(2).trim.alpha_deg - ...
    result.comparison.caseResults(1).trim.alpha_deg, efficiencyResults);
responseDifference_deg = arrayfun(@(result) ...
    result.comparison.maxAbsAlphaResponseDifference_deg, efficiencyResults);
linearAlphaPeak_deg = arrayfun(@(result) ...
    result.comparison.caseResults(1).maxAbsAlpha_deg, efficiencyResults);
cfdAlphaPeak_deg = arrayfun(@(result) ...
    result.comparison.caseResults(2).maxAbsAlpha_deg, efficiencyResults);
linearPitchPeak_deg_s = arrayfun(@(result) ...
    result.comparison.caseResults(1).maxAbsPitchRate_deg_s, efficiencyResults);
cfdPitchPeak_deg_s = arrayfun(@(result) ...
    result.comparison.caseResults(2).maxAbsPitchRate_deg_s, efficiencyResults);

fig = figure("Name", "Sensibilita all'efficienza di ala finita", ...
    "Position", [100, 100, 1100, 800]);
tiledlayout(2, 2);
nexttile;
plot(efficiencyValues, trimDifference_deg, "o-", "LineWidth", 1.5);
grid on; xlabel("Efficienza e"); ylabel("alpha CFD - lineare [deg]");
title("Differenza del trim");
nexttile;
plot(efficiencyValues, responseDifference_deg, "o-", "LineWidth", 1.5);
grid on; xlabel("Efficienza e"); ylabel("max |Delta alpha CFD-lineare| [deg]");
title("Differenza della risposta");
nexttile;
plot(efficiencyValues, linearAlphaPeak_deg, "o-", "LineWidth", 1.5);
hold on;
plot(efficiencyValues, cfdAlphaPeak_deg, "s-", "LineWidth", 1.5);
grid on; xlabel("Efficienza e"); ylabel("max |Delta alpha| [deg]");
legend("Lineare", "CFD", "Location", "best"); title("Picco di alpha");
nexttile;
plot(efficiencyValues, linearPitchPeak_deg_s, "o-", "LineWidth", 1.5);
hold on;
plot(efficiencyValues, cfdPitchPeak_deg_s, "s-", "LineWidth", 1.5);
grid on; xlabel("Efficienza e"); ylabel("max |q pitch| [deg/s]");
legend("Lineare", "CFD", "Location", "best"); title("Picco di beccheggio");
exportgraphics(fig, fullfile(resultsFolder, ...
    "finite_wing_efficiency_sensitivity.png"), "Resolution", 180);

removedAlpha_deg = [leaveOneOutResults.removedAlpha_deg];
reconstructedError = [leaveOneOutResults.reconstructedCl] - ...
    [leaveOneOutResults.originalCl];
leaveOutResponse_deg = arrayfun(@(result) ...
    result.comparison.maxAbsAlphaResponseDifference_deg, ...
    leaveOneOutResults);
leaveOutPeakChange_deg = arrayfun(@(result) ...
    result.comparison.caseResults(2).maxAbsAlpha_deg - nominalCfdPeak, ...
    leaveOneOutResults);

looFig = figure("Name", "Robustezza dei punti CFD", ...
    "Position", [100, 100, 1000, 800]);
tiledlayout(3, 1);
nexttile;
stem(removedAlpha_deg, reconstructedError, "filled", "LineWidth", 1.3);
grid on; ylabel("cl ricostruito - originale"); title("Errore di ricostruzione");
nexttile;
plot(removedAlpha_deg, leaveOutResponse_deg, "o-", "LineWidth", 1.5);
grid on; ylabel("max differenza risposta [deg]");
title("Confronto lineare-CFD");
nexttile;
plot(removedAlpha_deg, leaveOutPeakChange_deg, "o-", "LineWidth", 1.5);
grid on; xlabel("Punto cl ricostruito [deg]");
ylabel("variazione picco CFD [deg]"); title("Effetto sul picco di alpha");
exportgraphics(looFig, fullfile(resultsFolder, ...
    "finite_wing_cfd_point_robustness.png"), "Resolution", 180);

function comparison = evaluateComparison(aircraftBase, polar, a0, alpha0L_rad)
    models = ["linear"; "cfd"];
    aWing = a0 / (1 + a0 / (pi * aircraftBase.e * aircraftBase.AR));
    caseResults = struct([]);
    for modelIndex = 1:numel(models)
        aircraft = aircraftBase;
        aircraft.wingLiftModel = models(modelIndex);
        trim = computeLongitudinalTrim( ...
            aircraft, polar, aWing, alpha0L_rad);
        if abs(trim.liftError) > 1e-5 || abs(trim.M_total) > 1e-5
            error("Trim non equilibrato nella sensibilita.");
        end
        simulation = simulateElevatorPulseCase( ...
            aircraft, trim, polar, aWing, alpha0L_rad);
        [A, eigenvalues, oscillatoryModes] = linearizeLongitudinal( ...
            simulation.state0, simulation.thrust, trim.deltaElevator_rad, ...
            aircraft, polar, aWing, alpha0L_rad);
        if any(~isfinite(simulation.states), "all")
            error("Stati non finiti nella sensibilita.");
        end
        joinError = max(abs(simulation.segmentEndStates(1:2, :) - ...
            simulation.segmentStartStates(2:3, :)), [], "all");
        if joinError > 1e-12
            error("Discontinuita dello stato nella sensibilita.");
        end
        dynamics = @(t, state) longitudinalDynamics( ...
            t, state, simulation.thrust, trim.deltaElevator_rad, ...
            aircraft, polar, aWing, alpha0L_rad);
        options = odeset("RelTol", 1e-8, "AbsTol", 1e-10, "MaxStep", 0.1);
        [~, noPulseStates] = ode45(dynamics, [0, 20], ...
            simulation.state0, options);
        holdError = max(abs(noPulseStates - simulation.state0.'), [], "all");
        if holdError > 1e-6
            error("Il trim non viene mantenuto nella sensibilita.");
        end
        caseResults(modelIndex).model = models(modelIndex);
        caseResults(modelIndex).trim = trim;
        caseResults(modelIndex).simulation = simulation;
        caseResults(modelIndex).A = A;
        caseResults(modelIndex).eigenvalues = eigenvalues;
        caseResults(modelIndex).oscillatoryModes = oscillatoryModes;
        caseResults(modelIndex).joinError = joinError;
        caseResults(modelIndex).holdError = holdError;
        caseResults(modelIndex).maxAbsAlpha_deg = max(abs( ...
            simulation.alpha_deg - trim.alpha_deg));
        caseResults(modelIndex).maxAbsPitchRate_deg_s = max(abs( ...
            rad2deg(simulation.states(:, 4))));
        caseResults(modelIndex).maxAbsV_m_s = max(abs( ...
            simulation.states(:, 1) - trim.V));
    end

    alphaGrid_rad = deg2rad(linspace(-4, 12, 81));
    linearAircraft = aircraftBase;
    linearAircraft.wingLiftModel = "linear";
    cfdAircraft = aircraftBase;
    cfdAircraft.wingLiftModel = "cfd";
    CL_linear = wingLiftCoefficient( ...
        alphaGrid_rad, linearAircraft, polar, aWing, alpha0L_rad);
    CL_cfd = wingLiftCoefficient( ...
        alphaGrid_rad, cfdAircraft, polar, aWing, alpha0L_rad);
    effectiveAlpha_rad = alphaGrid_rad - ...
        CL_cfd / (pi * aircraftBase.e * aircraftBase.AR);
    [clCheck, ~, ~] = airfoilCoefficients( ...
        rad2deg(effectiveAlpha_rad), polar);
    closureError = max(abs(CL_cfd - clCheck), [], "all");
    if closureError > 1e-12
        error("Relazione implicita CFD non soddisfatta.");
    end

    commonTime = linspace(0, 20, 1001).';
    linearDeltaAlpha = interp1(caseResults(1).simulation.time, ...
        caseResults(1).simulation.alpha_deg - ...
        caseResults(1).trim.alpha_deg, commonTime, "linear");
    cfdDeltaAlpha = interp1(caseResults(2).simulation.time, ...
        caseResults(2).simulation.alpha_deg - ...
        caseResults(2).trim.alpha_deg, commonTime, "linear");

    comparison.caseResults = caseResults;
    comparison.aWing = aWing;
    comparison.closureError = closureError;
    comparison.minDeltaCL = min(CL_cfd - CL_linear);
    comparison.maxDeltaCL = max(CL_cfd - CL_linear);
    comparison.maxAbsAlphaResponseDifference_deg = ...
        max(abs(cfdDeltaAlpha - linearDeltaAlpha));
end

function [a0, alpha0L_rad] = fitLocalLift(polar)
    rows = polar.alpha_deg >= -4 & polar.alpha_deg <= 4;
    coefficients = polyfit(deg2rad(polar.alpha_deg(rows)), ...
        polar.cl(rows), 1);
    a0 = coefficients(1);
    alpha0L_rad = -coefficients(2) / a0;
end
