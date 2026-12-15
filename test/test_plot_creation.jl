file_path = TEST_OUTPUTS

function test_plots(file_path::String; backend_pkg::String = "cairomakie")
    # Select plot functions based on backend
    if backend_pkg == "cairomakie"
        plot_dataframe_fn = plot_dataframe
        plot_dataframe_fn! = plot_dataframe!
        plot_demand_fn = plot_demand
        plot_results_fn = plot_results
        plot_powerdata_fn = PG.plot_powerdata
        plot_fuel_fn = plot_fuel
    elseif backend_pkg == "plotlylight"
        plot_dataframe_fn = plot_dataframe_plotly
        plot_dataframe_fn! = plot_dataframe_plotly!
        plot_demand_fn = plot_demand_plotly
        plot_results_fn = plot_results_plotly
        plot_powerdata_fn = PG.plot_powerdata_plotly
        plot_fuel_fn = plot_fuel_plotly
    else
        throw(error("$backend_pkg backend_pkg not supported"))
    end

    set_display = false
    cleanup = true
    @info("running tests with $backend_pkg with display $set_display and cleanup $cleanup")

    (results_uc, results_ed) = run_test_sim(TEST_RESULT_DIR, TEST_SIM_NAME)
    gen_uc = get_generation_data(results_uc)
    load_uc = get_load_data(results_uc)
    # The dict-of-DataFrames shape `plot_results` consumes; each entry keeps its
    # own DateTime column.
    results_dict =
        Dict{String, DataFrames.DataFrame}(string(k) => v for (k, v) in gen_uc.data)

    @testset "test $backend_pkg plot production" begin
        out_path = joinpath(file_path, backend_pkg * "_plots")
        !isdir(out_path) && mkdir(out_path)
        plot_dataframe_fn(
            gen_uc.data[:ActivePowerVariable__RenewableDispatch],
            gen_uc.time;
            set_display = set_display,
            title = "df_line",
            save = out_path,
        )
        plot_dataframe_fn(
            gen_uc.data[:ActivePowerVariable__ThermalStandard],
            gen_uc.time;
            set_display = set_display,
            title = "df_stack",
            save = out_path,
            stack = true,
        )
        plot_dataframe_fn(
            gen_uc.data[:ActivePowerVariable__ThermalStandard],
            gen_uc.time;
            set_display = set_display,
            title = "df_stair",
            save = out_path,
            stair = true,
        )
        plot_dataframe_fn(
            gen_uc.data[:ActivePowerVariable__ThermalStandard],
            gen_uc.time;
            set_display = set_display,
            title = "df_bar",
            save = out_path,
            bar = true,
        )
        plot_dataframe_fn(
            gen_uc.data[:ActivePowerVariable__ThermalStandard],
            gen_uc.time;
            set_display = set_display,
            title = "df_bar_stack",
            save = out_path,
            bar = true,
            stack = true,
        )
        plot_dataframe_fn!(
            plot_dataframe_fn(
                gen_uc.data[:ActivePowerVariable__ThermalStandard],
                gen_uc.time;
                set_display = set_display,
                stack = true,
            ),
            no_datetime(load_uc.data[:Load]) .* -1,
            gen_uc.time;
            set_display = set_display,
            title = "df_gen_load",
            save = out_path,
        )

        list = readdir(out_path)
        # PlotlyLight only supports HTML export, CairoMakie supports PNG
        file_ext = backend_pkg == "plotlylight" ? ".html" : ".png"
        expected_files = [
            "df_line$file_ext",
            "df_stack$file_ext",
            "df_stair$file_ext",
            "df_bar$file_ext",
            "df_bar_stack$file_ext",
            "df_gen_load$file_ext",
        ]
        # expected results not created
        @test isempty(setdiff(expected_files, list))
        # extra results created
        @test isempty(setdiff(list, expected_files))

        @info("removing test files")
        cleanup && rm(out_path; recursive = true)
    end

    @testset "test $backend_pkg results plot production" begin
        out_path = joinpath(file_path, backend_pkg * "_results_plots")
        !isdir(out_path) && mkdir(out_path)

        plot_results_fn(
            results_dict;
            set_display = set_display,
            title = "pg_data",
            save = out_path,
            bar = false,
            stack = false,
        )
        plot_results_fn(
            results_dict;
            set_display = set_display,
            title = "pg_data_stack",
            save = out_path,
            bar = false,
            stack = true,
        )
        plot_results_fn(
            results_dict;
            set_display = set_display,
            title = "pg_data_bar",
            save = out_path,
            bar = true,
            stack = false,
        )
        plot_results_fn(
            results_dict;
            set_display = set_display,
            title = "pg_data_bar_stack",
            save = out_path,
            bar = true,
            stack = true,
        )
        # One trace per stored column instead of one aggregated trace per entry.
        p = plot_results_fn(
            results_dict;
            set_display = set_display,
            title = "pg_data_split",
            save = out_path,
            combine_categories = false,
        )
        plot_length = backend_pkg == "cairomakie" ? p.series_count : length(p.data)
        @test plot_length ==
              sum(DataFrames.ncol(no_datetime(v)) for v in values(gen_uc.data))

        list = readdir(out_path)
        # PlotlyLight only supports HTML export, CairoMakie supports PNG
        file_ext = backend_pkg == "plotlylight" ? ".html" : ".png"
        expected_files = [
            "pg_data$file_ext",
            "pg_data_stack$file_ext",
            "pg_data_bar$file_ext",
            "pg_data_bar_stack$file_ext",
            "pg_data_split$file_ext",
        ]
        # expected results not created
        @test isempty(setdiff(expected_files, list))
        # extra results created
        @test isempty(setdiff(list, expected_files))

        @info("removing test files")
        cleanup && rm(out_path; recursive = true)
    end

    @testset "test $backend_pkg deprecated powerdata forwarding" begin
        out_path = joinpath(file_path, backend_pkg * "_powerdata_plots")
        !isdir(out_path) && mkdir(out_path)

        # Deprecated `PowerData` methods warn and still plot.
        @test_logs (:warn, r"deprecated") match_mode = :any plot_powerdata_fn(
            gen_uc;
            set_display = set_display,
            title = "pg_powerdata",
            save = out_path,
        )
        file_ext = backend_pkg == "plotlylight" ? ".html" : ".png"
        @test isfile(joinpath(out_path, "pg_powerdata$file_ext"))

        @info("removing test files")
        cleanup && rm(out_path; recursive = true)
    end

    @testset "test $backend_pkg demand plot production" begin
        out_path = joinpath(file_path, backend_pkg * "_demand_plots")
        !isdir(out_path) && mkdir(out_path)
        plot_demand_fn(
            results_uc;
            set_display = set_display,
            title = "demand",
            save = out_path,
            bar = false,
            stack = false,
            nofill = false,
            filter_func = x -> get_name(get_bus(x)) == "bus2",
        )
        plot_demand_fn(
            results_uc;
            set_display = set_display,
            title = "demand_stack",
            save = out_path,
            bar = false,
            stack = true,
            nofill = false,
        )
        plot_demand_fn(
            results_uc;
            set_display = set_display,
            title = "demand_bar",
            save = out_path,
            bar = true,
            stack = false,
            nofill = false,
        )
        plot_demand_fn(
            results_uc;
            set_display = set_display,
            title = "demand_bar_stack",
            save = out_path,
            bar = true,
            stack = true,
            nofill = false,
        )
        plot_demand_fn(
            results_uc;
            set_display = set_display,
            title = "demand_nofill",
            save = out_path,
            bar = false,
            stack = false,
            nofill = true,
        )
        plot_demand_fn(
            results_uc;
            set_display = set_display,
            title = "demand_nofill_stack",
            save = out_path,
            bar = false,
            stack = true,
            nofill = true,
        )
        plot_demand_fn(
            results_uc;
            set_display = set_display,
            title = "demand_nofill_bar",
            save = out_path,
            bar = true,
            stack = false,
            nofill = true,
        )
        plot_demand_fn(
            results_uc;
            set_display = set_display,
            title = "demand_nofill_bar_stack",
            save = out_path,
            bar = true,
            stack = true,
            nofill = true,
        )

        # Use a freshly-built system rather than results_uc.system: PSI no longer
        # serializes load time series with simulation results, so the system
        # attached to simulation results lacks the forecasts that get_load_data needs.
        sys_with_ts = PSB.build_system(PSB.PSISystems, "5_bus_hydro_uc_sys")
        p = plot_demand_fn(
            sys_with_ts;
            set_display = set_display,
            title = "sysdemand",
            save = out_path,
            aggregate = "System",
        )
        plot_length = backend_pkg == "cairomakie" ? p.series_count : length(p.data)
        @test plot_length == 1

        p = plot_demand_fn(
            sys_with_ts;
            set_display = set_display,
            title = "sysdemand_bus",
            save = out_path,
            aggregate = "Bus",
        )
        plot_length = backend_pkg == "cairomakie" ? p.series_count : length(p.data)
        @test plot_length == 3

        list = readdir(out_path)
        # PlotlyLight only supports HTML export, CairoMakie supports PNG
        file_ext = backend_pkg == "plotlylight" ? ".html" : ".png"
        expected_files = [
            "demand$file_ext",
            "demand_stack$file_ext",
            "demand_bar$file_ext",
            "demand_bar_stack$file_ext",
            "demand_nofill$file_ext",
            "demand_nofill_stack$file_ext",
            "demand_nofill_bar$file_ext",
            "demand_nofill_bar_stack$file_ext",
            "sysdemand$file_ext",
            "sysdemand_bus$file_ext",
        ]
        # expected results not created
        @test isempty(setdiff(expected_files, list))
        # extra results created
        @test isempty(setdiff(list, expected_files))

        @info("removing test files")
        cleanup && rm(out_path; recursive = true)
    end

    @testset "test $backend_pkg fuel plot production" begin
        out_path = joinpath(file_path, backend_pkg * "_fuel_plots")
        !isdir(out_path) && mkdir(out_path)

        plot_fuel_fn(
            results_uc;
            set_display = set_display,
            title = "fuel",
            save = out_path,
            bar = false,
            stack = false,
            filter_func = x -> get_name(get_area(get_bus(x))) == "1",
        )
        plot_fuel_fn(
            results_uc;
            set_display = set_display,
            title = "fuel_stack",
            save = out_path,
            bar = false,
            stack = true,
        )
        plot_fuel_fn(
            results_uc;
            set_display = set_display,
            title = "fuel_bar",
            save = out_path,
            bar = true,
            stack = false,
        )
        plot_fuel_fn(
            results_uc;
            set_display = set_display,
            title = "fuel_bar_stack",
            save = out_path,
            bar = true,
            stack = true,
        )

        list = readdir(out_path)
        # PlotlyLight only supports HTML export, CairoMakie supports PNG
        file_ext = backend_pkg == "plotlylight" ? ".html" : ".png"
        expected_files = [
            "fuel$file_ext",
            "fuel_stack$file_ext",
            "fuel_bar$file_ext",
            "fuel_bar_stack$file_ext",
        ]
        # expected results not created
        @test isempty(setdiff(expected_files, list))
        # extra results created
        @test isempty(setdiff(list, expected_files))

        @info("removing test files")
        cleanup && rm(out_path; recursive = true)
    end

    @testset "test alternate mapping yamls" begin
        # Alternate color palette makes curtailment hot pink
        out_path = joinpath(file_path, backend_pkg * "_alternate_palette")
        !isdir(out_path) && mkdir(out_path)

        palette = PG.load_palette(joinpath(TEST_DIR, "test_yamls/color-palette.yaml"))

        plot_fuel_fn(
            results_uc;
            set_display = set_display,
            title = "fuel",
            save = out_path,
            bar = true,
            generator_mapping_file = joinpath(
                TEST_DIR,
                "test_yamls/generator_mapping.yaml",
            ),
            palette = palette,
        )
        list = readdir(out_path)
        # PlotlyLight only supports HTML export, CairoMakie supports PNG
        file_ext = backend_pkg == "plotlylight" ? ".html" : ".png"
        expected_files = ["fuel$file_ext"]
        @test isempty(setdiff(expected_files, list))
        @test isempty(setdiff(list, expected_files))

        @info "removing alternate test fuel outputs"
        cleanup && rm(out_path; recursive = true)
    end

    # HTML saving only works with PlotlyLight backend
    if backend_pkg == "plotlylight"
        @testset "test html saving" begin
            plot_fuel_fn(
                results_ed;
                set_display = false,
                save = TEST_RESULT_DIR,
                title = "fuel_html_output",
                format = "html",
            )
            @test isfile(joinpath(TEST_RESULT_DIR, "fuel_html_output.html"))
        end
    end
end
try
    test_plots(file_path; backend_pkg = "cairomakie")
    @info("done with CairoMakie, starting plotlylight")
    test_plots(file_path; backend_pkg = "plotlylight")
finally
    nothing
end

@testset "path separators in a title do not nest the save path" begin
    save_dir = mktempdir()
    kwargs = Dict{Symbol, Any}(:save => save_dir)
    @test PG._resolve_save_file(CairoMakieBackend(), "North/REG a\\b", kwargs) ==
          joinpath(save_dir, "North_REG_a_b.png")

    results = Dict(
        "x" => DataFrames.DataFrame(
            "DateTime" => DateTime(2024, 1, 1):Hour(1):DateTime(2024, 1, 1, 2),
            "a" => [1.0, 2.0, 3.0],
        ),
    )
    p = plot_results(results; set_display = false, title = "North/REG", save = save_dir)
    @test readdir(save_dir) == ["North_REG.png"]
    # The displayed title is unchanged.
    @test get_plot_title(p) == "North/REG"
end

@testset "flattened results labels stay unique" begin
    time = DateTime(2024, 1, 1):Hour(1):DateTime(2024, 1, 1, 1)
    results = Dict(
        "A__B" => DataFrames.DataFrame("DateTime" => time, "C" => [1.0, 2.0]),
        "A" => DataFrames.DataFrame("DateTime" => time, "B__C" => [10.0, 20.0]),
    )
    flat = PG._flatten_result_categories(first(PG._split_results_time(results)))
    @test sort(names(flat)) == ["A__B__C", "A__B__C_1"]
    @test sort([sum(c) for c in eachcol(flat)]) == [3.0, 30.0]
    for (_, backend) in TEST_BACKENDS
        p = plot_results(
            results;
            backend = backend,
            set_display = false,
            combine_categories = false,
            label_fn = identity,
        )
        @test sort(collect(keys(series_map(p)))) == ["A__B__C", "A__B__C_1"]
    end
end

@testset "unmatched fuel categories avoid colors of displayed categories" begin
    palette = PG.PALETTE
    colors = PG.get_palette_seriescolor(CairoMakieBackend(), palette)
    categories = PG.get_palette_category(palette)
    # The first palette category is displayed, so the first fallback skips its color.
    fallback =
        PG._match_fuel_colors([categories[1], "Unknown A", "Unknown B"], palette, colors)
    @test fallback[1] == colors[1]
    @test fallback[2] == colors[2]
    @test fallback[3] == colors[3]
    # Without matched categories, fallbacks start at the beginning of the palette.
    @test PG._match_fuel_colors(["Unknown"], palette, colors) == [colors[1]]
    # Once every unused color is taken, fallbacks cycle through the full range.
    cycled = PG._match_fuel_colors(vcat(categories, ["Unknown"]), palette, colors)
    @test cycled[1:length(categories)] == colors
    @test last(cycled) == colors[1]
end

@testset "unstacked bar legend lists every series" begin
    time = DateTime(2024, 1, 1):Hour(1):DateTime(2024, 1, 1, 1)
    df = DataFrames.DataFrame("DateTime" => time, "a" => [1.0, 2.0], "b" => [3.0, 4.0])
    p = plot_dataframe(df; bar = true, stack = false, set_display = false)
    @test p.legend_labels == ["a", "b"]
end

# Labels of the entries of the single legend in a CairoMakie plot's figure.
function _legend_entry_labels(p)
    legend = only(elem for elem in p.figure.content if elem isa CairoMakie.Legend)
    return [entry.label[] for group in legend.entrygroups[] for entry in last(group)]
end

# Element types of the entries of the single legend in a CairoMakie plot's figure.
function _legend_entry_types(p)
    legend = only(elem for elem in p.figure.content if elem isa CairoMakie.Legend)
    return [
        typeof(only(entry.elements)) for group in legend.entrygroups[] for
        entry in last(group)
    ]
end

@testset "legend lists series added after a bar plot" begin
    time = DateTime(2024, 1, 1):Hour(1):DateTime(2024, 1, 1, 1)
    bars = DataFrames.DataFrame("DateTime" => time, "a" => [1.0, 2.0], "b" => [3.0, 4.0])
    line = DataFrames.DataFrame("DateTime" => time, "load" => [5.0, 6.0])
    p = plot_dataframe(bars; bar = true, set_display = false)
    plot_dataframe!(p, line; set_display = false)
    @test p.legend_labels == ["a", "b", "load"]
    @test _legend_entry_labels(p) == p.legend_labels
end

@testset "time-series legend follows draw order" begin
    time = DateTime(2024, 1, 1):Hour(1):DateTime(2024, 1, 1, 2)
    df = DataFrames.DataFrame(
        "DateTime" => time,
        "gen" => [3.0, 4.0, 5.0],
        "charge" => [-1.0, -2.0, 0.5],
        "pv" => [0.0, 1.0, 2.0],
    )
    lines_plot = plot_dataframe(df; set_display = false)
    @test _legend_entry_labels(lines_plot) == series_labels(lines_plot)
    @test all(==(CairoMakie.LineElement), _legend_entry_types(lines_plot))
    area_plot = plot_dataframe(df; stack = true, set_display = false)
    # The net-negative series is drawn first.
    @test first(_legend_entry_labels(area_plot)) == "charge"
    @test _legend_entry_labels(area_plot) == series_labels(area_plot)
    @test all(==(CairoMakie.PolyElement), _legend_entry_types(area_plot))
    stair_plot = plot_dataframe(df; stack = true, stair = true, set_display = false)
    @test _legend_entry_labels(stair_plot) == series_labels(stair_plot)
    @test all(==(CairoMakie.LineElement), _legend_entry_types(stair_plot))
end

@testset "empty title saves under the untitled name" begin
    time = DateTime(2024, 1, 1):Hour(1):DateTime(2024, 1, 1, 1)
    df = DataFrames.DataFrame("DateTime" => time, "a" => [1.0, 2.0])
    mktempdir() do dir
        plot_dataframe(df; title = "", save = dir, set_display = false)
        @test isfile(joinpath(dir, "dataframe.png"))
    end
    # An explicit empty title clears an existing one in place.
    p = plot_dataframe(df; title = "Old", set_display = false)
    plot_dataframe!(p, df; title = "", set_display = false)
    @test p.axis.title[] == ""
end
