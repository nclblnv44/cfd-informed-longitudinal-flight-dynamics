function [limits_rad, knots_rad, geometricNodes_rad, model] = ...
        longitudinalAlphaDomain(aircraft, polar)
%LONGITUDINALALPHADOMAIN Angle range and coefficient knots of the aircraft model.

    model = "linear";
    if isfield(aircraft, "wingLiftModel")
        model = string(aircraft.wingLiftModel);
    end

    sectionNodes_rad = deg2rad(polar.alpha_deg(:));
    limits_rad = [min(sectionNodes_rad), max(sectionNodes_rad)];
    knots_rad = sectionNodes_rad;
    geometricNodes_rad = [];
    switch model
        case "linear"
            return
        case "cfd"
            geometricNodes_rad = sectionNodes_rad + polar.cl(:) ./ ...
                (pi * aircraft.e * aircraft.AR);
            if any(diff(geometricNodes_rad) <= 0)
                error("wingLiftCoefficient:NonMonotone", ...
                    "La mappa di ala finita CFD non e monotona.");
            end
            limits_rad = [max(limits_rad(1), geometricNodes_rad(1)), ...
                min(limits_rad(2), geometricNodes_rad(end))];
            if limits_rad(1) >= limits_rad(2)
                error("longitudinalAlphaDomain:Empty", ...
                    "Section and finite-wing coefficient domains have no common interval.");
            end
            knots_rad = [sectionNodes_rad; geometricNodes_rad];
        otherwise
            error("wingLiftCoefficient:UnknownModel", ...
                "Modello di portanza dell'ala sconosciuto: %s", model);
    end
end
