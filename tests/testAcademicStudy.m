function tests = testAcademicStudy
    tests = functiontests(localfunctions);
end

function setupOnce(testCase)
    root = fileparts(fileparts(mfilename('fullpath')));
    addpath(root);
    setupProject();
    testCase.TestData.cfdFile = fullfile(root, "data", "cfd_results.csv");
    testCase.TestData.ladsonFile = fullfile(root, "data", "reference", "CLCD_Ladson_expdata.dat");
    testCase.TestData.polar = loadCfdPolar(testCase.TestData.cfdFile);
    [a0, alpha0L_rad] = fitSectionLift(testCase.TestData.polar);
    aircraft = aircraftParameters();
    aircraft.thrustDirection = "body";
    testCase.TestData.aircraft = aircraft;
    testCase.TestData.aWing = a0 / (1 + a0 / (pi * aircraft.e * aircraft.AR));
    testCase.TestData.alpha0L_rad = alpha0L_rad;
end

function testSourceChecksums(testCase)
    verifyEqual(testCase, sha256(testCase.TestData.cfdFile), ...
        "4f11ac5379683e1f67b1a118aee08abae75ad6bd6d1412ef40dd9a0021d90472");
    verifyEqual(testCase, sha256(testCase.TestData.ladsonFile), ...
        "78cd2f6aa4968e80f44cbf6c96f699bd9c6e45681d958ec528a10cf72ed23357");
end

function testBenchmarkCommonSupport(testCase)
    benchmark = benchmarkLadson(testCase.TestData.polar, testCase.TestData.ladsonFile);
    points = benchmark.points;
    verifyEqual(testCase, points.alpha_deg(points.common_support), (-2:2:12).');
    verifyEqual(testCase, points.n_experimental_series(1), 2);
    verifyTrue(testCase, isnan(points.cl_grit_180(1)));
    verifyTrue(testCase, isnan(points.cd_mean(1)));
    verifyTrue(testCase, all(isfinite(points.cl_cfd)));
    metrics = benchmark.metrics(benchmark.metrics.series == "mean", :);
    verifyEqual(testCase, metrics.n_points, [8; 8]);
    verifyEqual(testCase, metrics.rmse, [0.0121432196382964; 0.00120379276058118], ...
        'AbsTol', 1e-12);
    verifyEqual(testCase, metrics.bias, [0.0115257781569256; 0.000818108774119059], ...
        'AbsTol', 1e-12);
    verifyEqual(testCase, metrics.max_abs_error_alpha_deg(2), 12);
end

function testNominalBodyTrim(testCase)
    data = testCase.TestData;
    models = ["linear", "cfd"];
    expected = [3.560339, -4.804632, 330.006538; 3.557178, -4.800361, 329.987649];
    for k = 1:numel(models)
        aircraft = data.aircraft;
        aircraft.wingLiftModel = models(k);
        trim = computeLongitudinalBodyTrim(aircraft, data.polar, data.aWing, data.alpha0L_rad);
        verifyEqual(testCase, [trim.alpha_deg, trim.deltaElevator_deg], expected(k, 1:2), ...
            'AbsTol', 1e-5);
        verifyEqual(testCase, trim.thrust, expected(k, 3), 'AbsTol', 1e-3);
        verifyLessThanOrEqual(testCase, abs(trim.forceResidual), 1e-6);
        verifyLessThanOrEqual(testCase, abs(trim.M_total), 1e-6);
        verifyEqual(testCase, trim.stateDot0([1:4, 6]), zeros(5, 1), 'AbsTol', 1e-8);
    end
end

function testFlightPathEquivalence(testCase)
    data = testCase.TestData;
    aircraft = data.aircraft;
    aircraft.thrustDirection = "flightpath";
    for model = ["linear", "cfd"]
        aircraft.wingLiftModel = model;
        bodyTrim = computeLongitudinalBodyTrim(aircraft, data.polar, data.aWing, data.alpha0L_rad);
        legacyTrim = computeLongitudinalTrim(aircraft, data.polar, data.aWing, data.alpha0L_rad);
        verifyEqual(testCase, [bodyTrim.alpha_deg, bodyTrim.deltaElevator_deg, bodyTrim.thrust], ...
            [legacyTrim.alpha_deg, legacyTrim.deltaElevator_deg, legacyTrim.thrust], 'AbsTol', 1e-8);
        body = simulateBodyElevatorPulseCase(aircraft, bodyTrim, ...
            data.polar, data.aWing, data.alpha0L_rad);
        legacy = simulateElevatorPulseCase(aircraft, legacyTrim, ...
            data.polar, data.aWing, data.alpha0L_rad);
        time = (0:0.02:20).';
        bodyTrajectory = [body.V, deg2rad(body.gamma_deg), body.states(:, [4, 3, 6])];
        verifyEqual(testCase, interp1(body.time, bodyTrajectory, time), ...
            interp1(legacy.time, legacy.states, time), 'AbsTol', 1e-5);
    end
end

function testPulseSampleGridAndJoin(testCase)
    data = testCase.TestData;
    aircraft = data.aircraft;
    trim = computeLongitudinalBodyTrim(aircraft, data.polar, data.aWing, data.alpha0L_rad);
    simulation = simulateBodyElevatorPulseCase(aircraft, trim, ...
        data.polar, data.aWing, data.alpha0L_rad, EndTime=3, SampleStep=0.01);
    verifyEqual(testCase, simulation.time, (0:0.01:3).', 'AbsTol', 1e-12);
    verifyEqual(testCase, simulation.segmentEndStates(1:2, :), simulation.segmentStartStates(2:3, :));
    verifyEqual(testCase, simulation.deltaElevator_deg(simulation.time == 2), ...
        trim.deltaElevator_deg - 0.5, 'AbsTol', 1e-12);
    verifyEqual(testCase, simulation.deltaElevator_deg(simulation.time == 2.5), ...
        trim.deltaElevator_deg, 'AbsTol', 1e-12);
end

function testNoTrimBracket(testCase)
    data = testCase.TestData;
    aircraft = data.aircraft;
    aircraft.V0 = 27;
    aircraft.wingLiftModel = "cfd";
    verifyError(testCase, @() computeLongitudinalBodyTrim(aircraft, ...
        data.polar, data.aWing, data.alpha0L_rad), "computeLongitudinalBodyTrim:NoBracket");
end

function testNoExtrapolation(testCase)
    data = testCase.TestData;
    verifyError(testCase, @() airfoilCoefficients(12.1, data.polar), "airfoilCoefficients:OutOfRange");
    polar = data.polar;
    polar.cl = polar.cl + 1;
    aircraft = data.aircraft;
    aircraft.V0 = 29;
    aircraft.wingLiftModel = "cfd";
    limits = longitudinalAlphaDomain(aircraft, polar);
    verifyGreaterThan(testCase, limits(1), deg2rad(-4));
    verifyError(testCase, @() wingLiftCoefficient(deg2rad(-4), aircraft, ...
        polar, data.aWing, data.alpha0L_rad), "wingLiftCoefficient:OutOfRange");
    trim = computeLongitudinalBodyTrim(aircraft, polar, data.aWing, data.alpha0L_rad);
    verifyGreaterThan(testCase, trim.alpha_rad, limits(1));
end

function testPulseOutsidePolar(testCase)
    data = testCase.TestData;
    aircraft = data.aircraft;
    aircraft.wingLiftModel = "cfd";
    aircraft.V0 = 29;
    trim = computeLongitudinalBodyTrim(aircraft, data.polar, data.aWing, data.alpha0L_rad);
    verifyError(testCase, @() simulateBodyElevatorPulseCase(aircraft, trim, data.polar, ...
        data.aWing, data.alpha0L_rad, EndTime=3, Amplitude_deg=-5), "airfoilCoefficients:OutOfRange");
end

function testLinearizationRejectsCrossKnotStencil(testCase)
    data = testCase.TestData;
    aircraft = data.aircraft;
    angle = deg2rad(4);
    state = [aircraft.V0 * cos(angle); aircraft.V0 * sin(angle); 0; angle; 0; 0];
    verifyError(testCase, @() linearizeLongitudinalBody(state, 300, 0, aircraft, ...
        data.polar, data.aWing, data.alpha0L_rad), "linearizeLongitudinalBody:NonSmoothTrim");
end

function testRefinedPulseAndEigenvalues(testCase)
    data = testCase.TestData;
    aircraft = data.aircraft;
    aircraft.wingLiftModel = "cfd";
    for speed = [29, 52]
        aircraft.V0 = speed;
        trim = computeLongitudinalBodyTrim(aircraft, data.polar, data.aWing, data.alpha0L_rad);
        nominal = simulateBodyElevatorPulseCase(aircraft, trim, data.polar, ...
            data.aWing, data.alpha0L_rad, EndTime=150, SampleStep=0.01, ...
            RelTol=1e-9, AbsTol=1e-11, MaxStep=0.10);
        refined = simulateBodyElevatorPulseCase(aircraft, trim, data.polar, ...
            data.aWing, data.alpha0L_rad, EndTime=150, SampleStep=0.01, ...
            RelTol=1e-10, AbsTol=1e-12, MaxStep=0.05);
        verifyEqual(testCase, nominal.time, refined.time);
        verifyEqual(testCase, nominal.alpha_deg, refined.alpha_deg, 'AbsTol', 1e-5);
        verifyEqual(testCase, nominal.V, refined.V, 'AbsTol', 1e-5);
        verifyEqual(testCase, rad2deg(nominal.states(:, 3)), ...
            rad2deg(refined.states(:, 3)), 'AbsTol', 1e-5);
        [~, nominalModes] = linearizeLongitudinalBody(trim.state0, trim.thrust, ...
            trim.deltaElevator_rad, aircraft, data.polar, data.aWing, data.alpha0L_rad);
        [~, refinedModes] = linearizeLongitudinalBody(trim.state0, trim.thrust, ...
            trim.deltaElevator_rad, aircraft, data.polar, data.aWing, data.alpha0L_rad, 0.5);
        eigenvalueParts = @(values) sortrows([imag(values), real(values)]);
        verifyEqual(testCase, eigenvalueParts(nominalModes), eigenvalueParts(refinedModes), ...
            'AbsTol', 1e-5);
    end
end

function checksum = sha256(file)
    fid = fopen(file, 'rb');
    cleanup = onCleanup(@() fclose(fid));
    bytes = fread(fid, Inf, '*uint8');
    digest = java.security.MessageDigest.getInstance('SHA-256');
    digest.update(typecast(bytes, 'int8'));
    checksum = string(lower(reshape(dec2hex(typecast(digest.digest(), 'uint8'), 2).', 1, [])));
end
