function simulation = simulateBodyElevatorPulseCase( ...
    aircraft, trim, polar, aWing, alpha0L_rad)
%SIMULATEBODYELEVATORPULSECASE Impulso nel modello in assi corpo.

    pulseStart = 2;
    pulseEnd = 2.5;
    simulationEnd = 20;
    pulseAmplitude_deg = -0.5;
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
    options = odeset("RelTol", 1e-8, "AbsTol", 1e-10, "MaxStep", 0.02);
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
        [timeSegment, statesSegment] = ode45( ...
            dynamics, timeBoundaries(segment:segment + 1).', ...
            segmentInitialState, options);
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
