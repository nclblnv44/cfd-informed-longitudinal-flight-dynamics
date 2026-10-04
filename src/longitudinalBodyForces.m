function [X, Z, M, details] = longitudinalBodyForces( ...
    u, w, pitchRate_rad_s, thrust, deltaElevator_rad, ...
    aircraft, polar, aWing, alpha0L_rad)
%LONGITUDINALBODYFORCES Forze longitudinali negli assi corpo x-z.
% x e positivo in avanti; z e positivo verso il basso. La spinta puo
% essere applicata lungo l'asse x del corpo oppure lungo la traiettoria.

    V = hypot(u, w);
    if V <= 0
        error("longitudinalBodyForces:NonPositiveSpeed", ...
            "Il modello richiede una velocita positiva.");
    end
    alpha_rad = atan2(w, u);

    [L, D, M] = aircraftAerodynamics( ...
        V, alpha_rad, deltaElevator_rad, aircraft, polar, ...
        aWing, alpha0L_rad, pitchRate_rad_s);

    X_aerodynamic = -D * cos(alpha_rad) + L * sin(alpha_rad);
    Z_aerodynamic = -D * sin(alpha_rad) - L * cos(alpha_rad);

    thrustDirection = "flightpath";
    if isfield(aircraft, "thrustDirection")
        thrustDirection = string(aircraft.thrustDirection);
    end
    switch thrustDirection
        case "flightpath"
            X_thrust = thrust * cos(alpha_rad);
            Z_thrust = thrust * sin(alpha_rad);
        case "body"
            X_thrust = thrust;
            Z_thrust = 0;
        otherwise
            error("longitudinalBodyForces:UnknownThrustDirection", ...
                "Direzione della spinta sconosciuta: %s", thrustDirection);
    end

    X = X_aerodynamic + X_thrust;
    Z = Z_aerodynamic + Z_thrust;

    details.V = V;
    details.alpha_rad = alpha_rad;
    details.L = L;
    details.D = D;
    details.X_aerodynamic = X_aerodynamic;
    details.Z_aerodynamic = Z_aerodynamic;
    details.X_thrust = X_thrust;
    details.Z_thrust = Z_thrust;
    details.thrustDirection = thrustDirection;
end
