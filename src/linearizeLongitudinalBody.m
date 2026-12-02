function [A, eigenvalues, oscillatoryModes] = linearizeLongitudinalBody( ...
    state0, thrust, deltaElevator_rad, aircraft, polar, aWing, alpha0L_rad, stepScale)
%LINEARIZELONGITUDINALBODY Linearizzazione locale di [u,w,q,theta].

    if nargin < 8
        stepScale = 1;
    end
    validateattributes(stepScale, {'numeric'}, {'scalar', 'positive', 'finite'});
    dynamics = @(state) longitudinalBodyDynamics( ...
        0, state, thrust, deltaElevator_rad, ...
        aircraft, polar, aWing, alpha0L_rad);
    A = zeros(4);
    steps = stepScale * [1e-4; 1e-4; 1e-6; 1e-6];
    [limits_rad, knots_rad] = longitudinalAlphaDomain(aircraft, polar);
    for k = 1:4
        xp = state0;
        xm = state0;
        xp(k) = xp(k) + steps(k);
        xm(k) = xm(k) - steps(k);
        if k <= 2
            stencil_rad = sort([atan2(xp(2), xp(1)), atan2(xm(2), xm(1))]);
            crossesKnot = any(knots_rad >= stencil_rad(1) & knots_rad <= stencil_rad(2));
            if crossesKnot || stencil_rad(1) < limits_rad(1) || stencil_rad(2) > limits_rad(2)
                error("linearizeLongitudinalBody:NonSmoothTrim", ...
                    "The angle stencil touches or crosses a polar knot or domain boundary.");
            end
        end
        fp = dynamics(xp);
        fm = dynamics(xm);
        A(:, k) = (fp(1:4) - fm(1:4)) / (2 * steps(k));
    end
    eigenvalues = eig(A);
    oscillatoryModes = eigenvalues(imag(eigenvalues) > 1e-8);
    [~, order] = sort(abs(imag(oscillatoryModes)), "descend");
    oscillatoryModes = oscillatoryModes(order);
end
