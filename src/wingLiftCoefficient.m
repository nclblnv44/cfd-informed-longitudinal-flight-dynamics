function CL_wing = wingLiftCoefficient( ...
    alpha_rad, aircraft, polar, aWing, alpha0L_rad)
%WINGLIFTCOEFFICIENT Portanza dell'ala finita lineare o dalla polare CFD.
% Nel caso CFD, alpha = alpha_eff + CL/(pi*e*AR). I punti della polare
% definiscono una mappa monotona da alpha_eff ad alpha geometrico: la
% sua interpolazione inversa risolve esattamente la relazione con cl
% interpolato linearmente, senza iterazioni durante l'integrazione.

    model = "linear";
    if isfield(aircraft, "wingLiftModel")
        model = string(aircraft.wingLiftModel);
    end

    switch model
        case "linear"
            CL_wing = aWing .* (alpha_rad - alpha0L_rad);
        case "cfd"
            % Manteniamo anche il dominio geometrico originale: cd e cm
            % del profilo sono ancora richiesti a questo angolo.
            [limits_rad, ~, geometricNodes_rad] = ...
                longitudinalAlphaDomain(aircraft, polar);
            lower = limits_rad(1);
            upper = limits_rad(2);
            tolerance = deg2rad(1e-10);
            if any(alpha_rad < lower - tolerance | ...
                    alpha_rad > upper + tolerance, "all")
                error("wingLiftCoefficient:OutOfRange", ...
                    "Angolo fuori dal dominio CFD di ala finita [%.6f, %.6f] deg.", ...
                    rad2deg(lower), rad2deg(upper));
            end
            alphaClamped_rad = max(lower, min(upper, alpha_rad));
            CL_wing = interp1(geometricNodes_rad, polar.cl, ...
                alphaClamped_rad, "linear");
        otherwise
            error("wingLiftCoefficient:UnknownModel", ...
                "Modello di portanza dell'ala sconosciuto: %s", model);
    end
end
