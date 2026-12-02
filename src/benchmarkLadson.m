function benchmark = benchmarkLadson(polar, dataFile)
%BENCHMARKLADSON Compare section forces at CFD angles inside experimental support.

    series = readLadsonSeries(dataFile);
    coefficients = ["cl", "cd"];
    alpha_deg = polar.alpha_deg;
    cfd = polar{:, coefficients};
    sampled = nan(height(polar), numel(coefficients), numel(series));
    for k = 1:numel(series)
        samples = series(k).samples;
        sampled(:, :, k) = interp1(samples(:, 1), samples(:, 2:3), alpha_deg, "linear", NaN);
    end
    available = reshape(all(isfinite(sampled), 2), height(polar), []);
    common = all(available, 2);
    if ~any(common)
        error("benchmarkLadson:NoCommonAngles", ...
            "The experimental series share no angles on the CFD grid.");
    end

    meanExperiment = nan(size(cfd));
    minExperiment = nan(size(cfd));
    maxExperiment = nan(size(cfd));
    meanExperiment(common, :) = mean(sampled(common, :, :), 3);
    minExperiment(common, :) = min(sampled(common, :, :), [], 3);
    maxExperiment(common, :) = max(sampled(common, :, :), [], 3);
    points = table(alpha_deg, common, sum(available, 2), ...
        'VariableNames', {'alpha_deg', 'common_support', 'n_experimental_series'});

    labels = ["mean", string({series.label})];
    comparison = cat(3, meanExperiment, sampled);
    metrics = table('Size', [numel(labels) * 2, 7], ...
        'VariableTypes', {'string', 'string', 'double', 'double', 'double', 'double', 'double'}, ...
        'VariableNames', {'series', 'coefficient', 'n_points', 'bias', 'rmse', ...
        'max_abs_error', 'max_abs_error_alpha_deg'});
    row = 0;
    commonAngles_deg = alpha_deg(common);
    for j = 1:numel(coefficients)
        coefficient = coefficients(j);
        points.(coefficient + "_cfd") = cfd(:, j);
        points.(coefficient + "_min") = minExperiment(:, j);
        points.(coefficient + "_max") = maxExperiment(:, j);
        for k = 1:numel(labels)
            experiment = comparison(:, j, k);
            residual = cfd(:, j) - experiment;
            points.(coefficient + "_" + labels(k)) = experiment;
            points.(coefficient + "_residual_" + labels(k)) = residual;
            errors = residual(common);
            [maxError, maxIndex] = max(abs(errors));
            row = row + 1;
            metrics(row, :) = {labels(k), coefficient, nnz(common), mean(errors), ...
                sqrt(mean(errors.^2)), maxError, commonAngles_deg(maxIndex)};
        end
    end
    benchmark.points = points;
    benchmark.metrics = metrics;
    benchmark.series = series;
    benchmark.dragBySeries = reshape(sampled(:, 2, :), height(polar), []);
end

function series = readLadsonSeries(dataFile)
    lines = strip(readlines(dataFile));
    series = struct('label', {}, 'samples', {});
    for k = 1:numel(lines)
        line = lines(k);
        if strlength(line) == 0 || startsWith(line, "#") || startsWith(line, "variables=")
            continue
        end
        zone = regexp(char(line), '^zone,\s*t="(\d+) grit"$', 'tokens', 'once');
        if ~isempty(zone)
            series(end + 1).label = ['grit_', zone{1}]; %#ok<AGROW>
            series(end).samples = zeros(0, 3);
            continue
        end
        tokens = regexp(char(line), '\s+', 'split');
        sample = str2double(tokens);
        if isempty(series) || numel(sample) ~= 3 || any(~isfinite(sample)) || sample(3) <= 0
            error("benchmarkLadson:InvalidRecord", "Invalid Ladson record on line %d.", k);
        end
        series(end).samples(end + 1, :) = sample;
    end
    if ~isequal({series.label}, {'grit_80', 'grit_120', 'grit_180'})
        error("benchmarkLadson:InvalidSeries", "Expected the 80, 120 and 180 grit Ladson series.");
    end
    for k = 1:numel(series)
        angles_deg = series(k).samples(:, 1);
        if numel(angles_deg) < 2 || any(diff(angles_deg) <= 0)
            error("benchmarkLadson:InvalidAngles", ...
                "Ladson series %s must have strictly increasing angles.", series(k).label);
        end
    end
end
