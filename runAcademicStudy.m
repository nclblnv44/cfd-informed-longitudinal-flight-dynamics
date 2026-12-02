function runAcademicStudy(outputDir)
%RUNACADEMICSTUDY Rebuild the CFD benchmark and longitudinal sensitivity study.

    root = setupProject();
    if nargin == 0
        outputDir = fullfile(root, "results", "academic");
    end
    dataDir = fullfile(root, "data");
    referenceDir = fullfile(dataDir, "reference");
    polar = loadCfdPolar(fullfile(dataDir, "cfd_results.csv"));
    benchmark = benchmarkLadson(polar, fullfile(referenceDir, "CLCD_Ladson_expdata.dat"));
    conditions = jsondecode(fileread(fullfile(referenceDir, "conditions.json")));

    fprintf("\nComparing the CFD polar with Ladson data...\n");
    disp(benchmark.metrics(benchmark.metrics.series == "mean", :));
    fprintf("Running the longitudinal sweep and elevator pulse cases...\n");
    study = studyLongitudinalSensitivity(aircraftParameters(), polar, benchmark, conditions);

    if ~isfolder(outputDir)
        mkdir(outputDir);
    end
    writetable(benchmark.points, fullfile(outputDir, "ladson_points.csv"));
    writetable(benchmark.metrics, fullfile(outputDir, "ladson_metrics.csv"));
    writetable(study.flight, fullfile(outputDir, "flight_cases.csv"));
    writetable(study.modes, fullfile(outputDir, "eigenvalues.csv"));
    writetable(study.comparisons, fullfile(outputDir, "model_comparisons.csv"));
    writetable(study.refinement, fullfile(outputDir, "numerical_refinement.csv"));
    plotAcademicStudy(benchmark, study, outputDir);
    fprintf("Academic study results: %s\n", outputDir);
end
