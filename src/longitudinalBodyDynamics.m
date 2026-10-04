function stateDot = longitudinalBodyDynamics( ...
    t, state, thrust, deltaElevator_rad, ...
    aircraft, polar, aWing, alpha0L_rad)
%LONGITUDINALBODYDYNAMICS Equazioni longitudinali negli assi corpo.
% STATO: [u; w; q_pitch; theta; x; h]. x corpo e in avanti, z corpo e
% verso il basso; h e positiva verso l'alto nel riferimento inerziale.

    u = state(1);
    w = state(2);
    pitchRate = state(3);
    theta = state(4);

    [X, Z, M] = longitudinalBodyForces( ...
        u, w, pitchRate, thrust, deltaElevator_rad, ...
        aircraft, polar, aWing, alpha0L_rad);

    uDot = -pitchRate * w + X / aircraft.mass ...
        - aircraft.g * sin(theta);
    wDot = pitchRate * u + Z / aircraft.mass ...
        + aircraft.g * cos(theta);
    pitchRateDot = M / aircraft.Iyy;
    thetaDot = pitchRate;
    xDot = u * cos(theta) + w * sin(theta);
    hDot = u * sin(theta) - w * cos(theta);

    stateDot = [uDot; wDot; pitchRateDot; thetaDot; xDot; hDot];
end
