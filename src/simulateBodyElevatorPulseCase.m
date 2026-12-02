function simulation = simulateBodyElevatorPulseCase( ...
    aircraft, trim, polar, aWing, alpha0L_rad, options)
%SIMULATEBODYELEVATORPULSECASE Impulso nel modello in assi corpo.

    arguments
        aircraft (1,1) struct
        trim (1,1) struct
        polar table
        aWing (1,1) double
        alpha0L_rad (1,1) double
        options.EndTime (1,1) double {mustBeFinite, mustBeGreaterThan(options.EndTime, 2.5)} = 20
        options.Amplitude_deg (1,1) double {mustBeFinite} = -0.5
        options.SampleStep (1,1) double {mustBeFinite, mustBeNonnegative} = 0
        options.RelTol (1,1) double {mustBeFinite, mustBePositive} = 1e-8
        options.AbsTol (1,1) double {mustBeFinite, mustBePositive} = 1e-10
        options.MaxStep (1,1) double {mustBeFinite, mustBePositive} = 0.02
    end

    pulseStart = 2;
    pulseEnd = 2.5;
    simulationEnd = options.EndTime;
    pulseAmplitude_deg = options.Amplitude_deg;
    deltaTrim_rad = trim.deltaElevator_rad;
    deltaPulse_rad = deltaTrim_rad + deg2rad(pulseAmplitude_deg);
    thrust = trim.thrust;
    state0 = trim.state0;

    stateDot0 = longitudinalBodyDynamics( ...
        0, state0, thrust, deltaTrim_rad, ...
        aircraft, polar, aWing, alpha0L_rad);
    if max(abs(stateDot0(1:4))) > 1e-6 || abs(stateDot0(6)) > 1e-6
        error("La condizione iniziale in assi corpo non e in equilibrio.");
    end

    timeBoundaries = [0; pulseStart; pulseEnd; simulationEnd];
    elevatorBySegment = [deltaTrim_rad; deltaPulse_rad; deltaTrim_rad];
    solverOptions = odeset("RelTol", options.RelTol, ...
        "AbsTol", options.AbsTol, "MaxStep", options.MaxStep);
    commonTimes = [];
    if options.SampleStep > 0
        commonTimes = 0:options.SampleStep:simulationEnd;
        % Insert segment boundaries explicitly to avoid duplicate samples.
        commonTimes = commonTimes(~any(abs(commonTimes - timeBoundaries) < 1e-12, 1));
    end
    time = [];
    states = [];
    segmentInitialState = state0;
    segmentStartStates = zeros(3, 6);
    segmentEndStates = zeros(3, 6);

    for segment = 1:3
        deltaSegment_rad = elevatorBySegment(segment);
        segmentStartStates(segment, :) = segmentInitialState.';
        dynamics = @(t, state) longitudinalBodyDynamics( ...
            t, state, thrust, deltaSegment_rad, ...
            aircraft, polar, aWing, alpha0L_rad);
        startTime = timeBoundaries(segment);
        endTime = timeBoundaries(segment + 1);
        interiorTimes = commonTimes(commonTimes > startTime & commonTimes < endTime);
        [timeSegment, statesSegment] = ode45(dynamics, ...
            [startTime, interiorTimes, endTime], segmentInitialState, solverOptions);
        if timeSegment(end) ~= endTime || any(~isfinite(statesSegment), "all")
            error("simulateBodyElevatorPulseCase:Incomplete", ...
                "The integration did not return a finite trajectory through t = %.3f s.", endTime);
        end
        if options.SampleStep > 0 && isempty(interiorTimes)
            timeSegment = timeSegment([1, end]);
            statesSegment = statesSegment([1, end], :);
        end
        segmentInitialState = statesSegment(end, :).';
        segmentEndStates(segment, :) = segmentInitialState.';
        if segment > 1
            timeSegment = timeSegment(2:end);
            statesSegment = statesSegment(2:end, :);
        end
        time = [time; timeSegment]; %#ok<AGROW>
        states = [states; statesSegment]; %#ok<AGROW>
    end

    deltaElevator_rad = deltaTrim_rad * ones(size(time));
    duringPulse = time >= pulseStart & time < pulseEnd;
    deltaElevator_rad(duringPulse) = deltaPulse_rad;
    V = hypot(states(:, 1), states(:, 2));
    alpha_rad = atan2(states(:, 2), states(:, 1));

    simulation.time = time;
    simulation.states = states;
    simulation.state0 = state0;
    simulation.V = V;
    simulation.alpha_deg = rad2deg(alpha_rad);
    simulation.gamma_deg = rad2deg(states(:, 4) - alpha_rad);
    simulation.deltaElevator_deg = rad2deg(deltaElevator_rad);
    simulation.thrust = thrust;
    simulation.pulseStart = pulseStart;
    simulation.pulseEnd = pulseEnd;
    simulation.pulseAmplitude_deg = pulseAmplitude_deg;
    simulation.segmentStartStates = segmentStartStates;
    simulation.segmentEndStates = segmentEndStates;
end
