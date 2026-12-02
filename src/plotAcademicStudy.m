function plotAcademicStudy(benchmark, study, outputDir)
%PLOTACADEMICSTUDY Export the three primary study figures.

    colors = [0.09, 0.30, 0.48; 0.75, 0.24, 0.14; 0.25, 0.46, 0.39; ...
        0.43, 0.35, 0.58; 0.63, 0.45, 0.16];
    plotBenchmark(benchmark, colors, fullfile(outputDir, "ladson_benchmark.png"));
    plotSweep(study, colors, fullfile(outputDir, "trim_and_modes.png"));
    plotPulses(study, colors, fullfile(outputDir, "elevator_and_drag.png"));
end

function plotBenchmark(benchmark, colors, outputFile)
    [fig, layout] = makeFigure(2, 2);
    cleanup = onCleanup(@() close(fig));
    title(layout, "NACA 0012 section benchmark | Re = 6 million, Mach = 0.15");
    names = ["c_l", "c_d"];
    columns = ["cl", "cd"];
    points = benchmark.points;
    common = points.common_support;
    for k = 1:2
        ax = nexttile(layout, k);
        hold(ax, "on");
        plot(ax, points.alpha_deg, points.(columns(k) + "_cfd"), "o-", ...
            "Color", colors(1, :), "MarkerFaceColor", colors(1, :), ...
            "LineWidth", 1.4, "DisplayName", "Fluent CFD");
        for j = 1:numel(benchmark.series)
            samples = benchmark.series(j).samples;
            withinPlot = samples(:, 1) <= 12.5;
            plot(ax, samples(withinPlot, 1), samples(withinPlot, k + 1), ".--", ...
                "Color", colors(j + 2, :), "LineWidth", 1.1, ...
                "DisplayName", seriesLabel(benchmark.series(j).label));
        end
        formatAxes(ax, "Section angle of attack [deg]", names(k));
        if k == 1
            legend(ax, "Location", "northwest");
        end

        residualAxes = nexttile(layout, k + 2);
        hold(residualAxes, "on");
        means = points.(columns(k) + "_mean");
        residual = points.(columns(k) + "_residual_mean");
        minExperiment = points.(columns(k) + "_min");
        maxExperiment = points.(columns(k) + "_max");
        errorbar(residualAxes, points.alpha_deg(common), residual(common), ...
            maxExperiment(common) - means(common), means(common) - minExperiment(common), ...
            "o-", "Color", colors(2, :), "LineWidth", 1.2, ...
            "DisplayName", "Mean residual and grit range");
        yline(residualAxes, 0, ":", "HandleVisibility", "off");
        formatAxes(residualAxes, "Section angle of attack [deg]", ...
            "\Delta " + names(k) + " (CFD - experiment)");
        if k == 1
            legend(residualAxes, "Location", "best");
        end
    end
    exportgraphics(fig, outputFile, "Resolution", 180);
end

function plotSweep(study, colors, outputFile)
    [fig, layout] = makeFigure(2, 3);
    cleanup = onCleanup(@() close(fig));
    title(layout, "Level-flight trim and local modes | Body-aligned thrust");
    labels = ["Trim angle of attack [deg]", "Trim elevator [deg]", "Trim thrust [N]", ...
        "Max. real eigenvalue [1/s]", "Slow mode frequency [Hz]", "Fast mode frequency [Hz]"];
    variables = ["alpha_trim_deg", "elevator_trim_deg", "thrust_trim_N", ...
        "max_real_eigenvalue_per_s"];
    axesList = gobjects(numel(labels), 1);
    for k = 1:numel(labels)
        axesList(k) = nexttile(layout);
        hold(axesList(k), "on");
        formatAxes(axesList(k), "Trim speed [m/s]", labels(k));
        xlim(axesList(k), [26, 65]);
    end
    models = ["linear", "cfd"];
    lineStyles = ["-", "--"];
    for k = 1:numel(models)
        selection = study.flight.scenario == models(k);
        flight = study.flight(selection, :);
        eigenvalues = study.spectra(:, selection);
        frequencies = nan(height(flight), 2);
        for j = 1:height(flight)
            positive = sort(imag(eigenvalues(imag(eigenvalues(:, j)) > 1e-8, j)));
            if numel(positive) == 2
                frequencies(j, :) = positive.' / (2 * pi);
            end
        end
        quantities = [flight{:, variables}, frequencies];
        for j = 1:numel(axesList)
            plot(axesList(j), flight.speed_m_s, quantities(:, j), lineStyles(k), ...
                "Color", colors(k, :), "LineWidth", 1.6, "DisplayName", modelLabel(models(k)));
        end
    end
    yline(axesList(4), 0, ":", "HandleVisibility", "off");
    legend(axesList(1), "Location", "northeast");
    exportgraphics(fig, outputFile, "Resolution", 180);
end

function plotPulses(study, colors, outputFile)
    [fig, layout] = makeFigure(2, 2);
    cleanup = onCleanup(@() close(fig));
    title(layout, "Elevator pulse response and profile-drag sensitivity");
    models = ["linear", "cfd"];
    lineStyles = ["-", "--"];
    speedAxes = nexttile(layout, 3);
    hold(speedAxes, "on");
    pulseSpeeds = [29, 52];
    for k = 1:numel(pulseSpeeds)
        speed = pulseSpeeds(k);
        ax = nexttile(layout, k);
        hold(ax, "on");
        for j = 1:numel(models)
            index = find(study.flight.scenario == models(j) & study.flight.speed_m_s == speed, 1);
            history = study.histories{index};
            if isempty(history)
                continue
            end
            plot(ax, history.time, history.alpha_deg - study.flight.alpha_trim_deg(index), ...
                lineStyles(j), "Color", colors(j, :), "LineWidth", 1.5, ...
                "DisplayName", modelLabel(models(j)));
            if speed == 52
                plot(speedAxes, history.time, history.V - speed, lineStyles(j), ...
                    "Color", colors(j, :), "LineWidth", 1.5, "DisplayName", modelLabel(models(j)));
            end
        end
        xline(ax, [2, 2.5], ":", "HandleVisibility", "off");
        xlim(ax, [1.75, 8]);
        formatAxes(ax, "Time [s]", "\Delta angle of attack [deg]");
        title(ax, sprintf("%g m/s | Short-time response", speed));
    end
    formatAxes(speedAxes, "Time [s]", "\Delta speed [m/s]");
    title(speedAxes, "52 m/s | Long-time response");
    legend(speedAxes, "Location", "best");
    dragAxes = nexttile(layout, 4);
    hold(dragAxes, "on");
    comparisons = study.comparisons;
    dragNames = unique(comparisons.scenario(comparisons.reference == "cfd"), "stable");
    for k = 1:numel(dragNames)
        rows = comparisons.scenario == dragNames(k);
        plot(dragAxes, comparisons.speed_m_s(rows), comparisons.delta_thrust_trim_N(rows), ...
            "o", "Color", colors(k + 2, :), "MarkerFaceColor", colors(k + 2, :), ...
            "MarkerSize", 6, "DisplayName", seriesLabel(dragNames(k)));
    end
    yline(dragAxes, 0, ":", "HandleVisibility", "off");
    xticks(dragAxes, pulseSpeeds);
    xlim(dragAxes, [25, 56]);
    formatAxes(dragAxes, "Trim speed [m/s]", "\Delta trim thrust [N]");
    title(dragAxes, "Measured profile drag minus CFD baseline");
    legend(dragAxes, "Location", "best");
    exportgraphics(fig, outputFile, "Resolution", 180);
end

function [fig, layout] = makeFigure(rows, columns)
    fig = figure("Visible", "off", "Color", "white", "Position", [100, 100, 1160, 670]);
    layout = tiledlayout(fig, rows, columns, "TileSpacing", "compact", "Padding", "compact");
end

function formatAxes(ax, xLabel, yLabel)
    xlabel(ax, xLabel);
    ylabel(ax, yLabel);
    grid(ax, "on");
    ax.FontSize = 10;
end

function label = modelLabel(model)
    label = "CFD lift";
    if model == "linear"
        label = "Linear lift";
    end
end

function label = seriesLabel(series)
    label = extractAfter(string(series), "grit_") + " grit";
end
