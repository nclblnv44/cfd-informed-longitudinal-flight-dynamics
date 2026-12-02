function polar = loadCfdPolar(dataFile)
%LOADCFDPOLAR Read the converged nine-point NACA 0012 section polar.

    data = readtable(dataFile);
    polar = sortrows(data(string(data.mesh) == "449x129", :), "alpha_deg");
    if ~isequal(polar.alpha_deg, (-4:2:12).')
        error("loadCfdPolar:InvalidAngles", ...
            "Expected one CFD point at each angle from -4 to 12 deg in steps of 2 deg.");
    end
    convergence = lower(string(polar.converged_by_force_history));
    if any(~ismember(convergence, ["true", "1"])) || ...
            any(~isfinite(polar{:, ["cl", "cd", "cm"]}), "all") || any(polar.cd <= 0)
        error("loadCfdPolar:InvalidCoefficients", ...
            "The selected CFD points must be force-converged with finite coefficients and positive drag.");
    end
end
