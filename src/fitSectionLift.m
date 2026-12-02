function [a0, alpha0L_rad, intercept] = fitSectionLift(polar)
%FITSECTIONLIFT Fit the section lift slope over the reference interval.

    rows = abs(polar.alpha_deg) <= 4;
    coefficients = polyfit(deg2rad(polar.alpha_deg(rows)), polar.cl(rows), 1);
    a0 = coefficients(1);
    intercept = coefficients(2);
    alpha0L_rad = -intercept / a0;
end
