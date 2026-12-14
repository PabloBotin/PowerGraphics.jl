
# Color Definitions
const DEFAULT_PALETTE_FILE = joinpath(
    dirname(dirname(pathof(PowerGraphics))),
    "report_templates",
    "color-palette.yaml",
)

struct PaletteColor
    category::String
    RGB::String
    color::Colors.RGBA{Float64}
    order::Int64
end

function PaletteColor(category::String, RGB::String, order::Int64)
    rgba =
        parse.(Int64, strip.(split(strip(RGB, ['r', 'g', 'b', 'a', '(', ')', ' ']), ",")))
    color = Colors.RGBA(rgba[1] / 255, rgba[2] / 255, rgba[3] / 255, rgba[4])
    return PaletteColor(category, RGB, color, order)
end

"""
Load a color palette from the environment (`PG_PALETTE`) or the package default.

See
[`color-palette.yaml`](https://github.com/Sienna-Platform/PowerGraphics.jl/blob/main/report_templates/color-palette.yaml)
for an example file layout. Pass a YAML path to `load_palette(file)` to load a custom
palette.

See also [`plot_fuel`](@ref), [Plot styling keywords](@ref plot-style-keywords).
"""
function load_palette()
    if haskey(ENV, "PG_PALETTE")
        load_palette(ENV["PG_PALETTE"])
    else
        load_palette(DEFAULT_PALETTE_FILE)
    end
end

"""
Load a color palette from a YAML file.

See
[`color-palette.yaml`](https://github.com/Sienna-Platform/PowerGraphics.jl/blob/main/report_templates/color-palette.yaml)
for an example file layout.

# Arguments
- `file`: path to YAML color palette

See also [`load_palette`](@ref), [`plot_fuel`](@ref),
[Plot styling keywords](@ref plot-style-keywords).
"""
function load_palette(file)
    palette_config = YAML.load_file(file)
    palette_colors = PaletteColor[]
    for (k, v) in palette_config
        push!(palette_colors, PaletteColor(k, v["RGB"], v["order"]))
    end
    sort!(palette_colors; by = x -> x.order)
    return palette_colors
end

const PALETTE = load_palette()

# Recursively find all subtypes: useful for categorizing variables
function all_subtypes(t::Type)
    st = [t]
    for t in st
        union!(st, InteractiveUtils.subtypes(t))
    end
    return [split(string(s), ".")[end] for s in st]
end

function get_palette_cairomakie(palette)
    # CairoMakie expects an array of color objects
    getfield.(palette, :color)
end

function get_palette_plotly(palette)
    # PlotlyLight expects colors as RGB strings.
    getfield.(palette, :RGB)
end

function get_palette_category(palette)
    getfield.(palette, :category)
end

# Default series colors: the full palette, in each backend's color representation.
function get_palette_seriescolor(backend::CairoMakieBackend, palette)
    return get_palette_cairomakie(palette)
end

function get_palette_seriescolor(backend::PlotlyLightBackend, palette)
    return get_palette_plotly(palette)
end

# Map each fuel-category name to its palette color. Categories absent from the
# palette take the `color_range` colors no displayed category uses, in order, then
# cycle through the full `color_range`.
function _match_fuel_colors(names, palette, color_range)
    categories = get_palette_category(palette)
    matched = Dict{String, eltype(color_range)}()
    for name in names
        ix = findfirst(==(name), categories)
        isnothing(ix) || (matched[name] = color_range[ix])
    end
    used = Set(values(matched))
    unused = filter(c -> !(c in used), color_range)
    default = Vector{eltype(color_range)}()
    fallback_idx = 1
    for name in names
        if haskey(matched, name)
            push!(default, matched[name])
        else
            @debug "No palette color for fuel category '$name', using fallback"
            if fallback_idx <= length(unused)
                push!(default, unused[fallback_idx])
            else
                cycle_idx = fallback_idx - length(unused)
                push!(default, color_range[mod1(cycle_idx, length(color_range))])
            end
            fallback_idx += 1
        end
    end
    return default
end

function match_fuel_colors(
    data::DataFrames.DataFrame,
    backend::PlottingBackend;
    palette = PALETTE,
)
    colors = get_palette_seriescolor(backend, palette)
    return _match_fuel_colors(DataFrames.names(data), palette, colors)
end
