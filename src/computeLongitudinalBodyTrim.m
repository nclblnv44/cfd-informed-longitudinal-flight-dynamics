function trim = computeLongitudinalBodyTrim( ...
    aircraft, polar, aWing, alpha0L_rad)
%COMPUTELONGITUDINALBODYTRIM Trim orizzontale del modello in assi corpo.

    V = aircraft.V0;
    W = aircraft.weight;
    direction = string(aircraft.thrustDirection);
    limits_rad = deg2rad([min(polar.alpha_deg), max(polar.alpha_deg)]);
    residual = @(alpha_rad) trimResidual( ...
        alpha_rad, V, W, direction, aircraft, polar, aWing, alpha0L_rad);
    lowerResidual = residual(limits_rad(1));
    upperResidual = residual(limits_rad(2));
    if lowerResidual * upperResidual > 0
        error("computeLongitudinalBodyTrim:NoBracket", ...
            "Nessun cambio di segno nell'intervallo CFD.");
    end

    options = optimset("Display", "off", "TolX", 1e-12);
    [alpha_rad, residualAtRoot, exitflag] = ...
        fzero(residual, limits_rad, options);
    if exitflag <= 0
        error("computeLongitudinalBodyTrim:NoConvergence", ...
            "La ricerca del trim in assi corpo non e convergente.");
    end

    [deltaElevator_rad, L, D, M] = trimAerodynamics( ...
        alpha_rad, V, aircraft, polar, aWing, alpha0L_rad);
    switch direction
        case "flightpath"
            thrust = D;
        case "body"
            thrust = D / cos(alpha_rad);
        otherwise
            error("computeLongitudinalBodyTrim:UnknownThrustDirection", ...
                "Direzione della spinta sconosciuta: %s", direction);
    end

    state0 = [V * cos(alpha_rad); V * sin(alpha_rad); 0; alpha_rad; 0; 0];
    stateDot0 = longitudinalBodyDynamics( ...
        0, state0, thrust, deltaElevator_rad, ...
        aircraft, polar, aWing, alpha0L_rad);

    trim.wingLiftModel = string(aircraft.wingLiftModel);
    trim.thrustDirection = direction;
    trim.V = V;
    trim.alpha_rad = alpha_rad;
    trim.alpha_deg = rad2deg(alpha_rad);
    trim.deltaElevator_rad = deltaElevator_rad;
    trim.deltaElevator_deg = rad2deg(deltaElevator_rad);
    trim.thrust = thrust;
    trim.L_total = L;
    trim.D_total = D;
    trim.M_total = M;
    trim.forceResidual = residualAtRoot;
    trim.state0 = state0;
    trim.stateDot0 = stateDot0;
end

function residual = trimResidual( ...
    alpha_rad, V, W, direction, aircraft, polar, aWing, alpha0L_rad)
    [~, L, D] = trimAerodynamics( ...
        alpha_rad, V, aircraft, polar, aWing, alpha0L_rad);
    switch direction
        case "flightpath"
            residual = L - W;
        case "body"
            residual = L + D * tan(alpha_rad) - W;
        otherwise
            error("computeLongitudinalBodyTrim:UnknownThrustDirection", ...
                "Direzione della spinta sconosciuta: %s", direction);
    end
end

function [deltaElevator_rad, L, D, M] = trimAerodynamics( ...
    alpha_rad, V, aircraft, polar, aWing, alpha0L_rad)
    incidenceTail_rad = deg2rad(aircraft.i_t_deg);
    [~, ~, Cm_wing] = airfoilCoefficients(rad2deg(alpha_rad), polar);
    CL_tail_required = Cm_wing / (aircraft.eta_t * aircraft.VH);
    alphaTailRequired_rad = CL_tail_required / aircraft.a_t;
    deltaElevator_rad = (alphaTailRequired_rad ...
        - (1 - aircraft.downwashGradient) * alpha_rad ...
        - incidenceTail_rad) / aircraft.tau_e;
    [L, D, M] = aircraftAerodynamics( ...
        V, alpha_rad, deltaElevator_rad, ...
        aircraft, polar, aWing, alpha0L_rad, 0);
end
