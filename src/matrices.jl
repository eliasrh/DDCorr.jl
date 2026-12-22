"""
Export accepted station–phase observations without inventing unmeasured edges.

Sparse upper-triangle CSV is the default. Optional dense CSV keeps missing values
and the uncomputed diagonal as NA. Peak correlation is symmetric, whereas the
signed differential time and pick correction change sign when event order flips.
These lag-maximized similarities are not guaranteed positive semidefinite.
"""
function write_matrices(out, events, rows, cfg)
    m = start_matrices(out,events,cfg)
    isnothing(m) && return nothing
    try
        # Existing callers may supply arbitrary row order. Sort indices only.
        groups = Dict{Tuple{String,String},Vector{Int}}()
        for (i,r) in pairs(rows)
            push!(get!(Vector{Int},groups,(r.station,r.phase)),i)
        end
        for key in sort!(collect(keys(groups)))
            indices = sort!(groups[key]; by=i->(rows[i].i,rows[i].j))
            matrix_batch!(m,view(rows,indices))
            finish_matrix_group!(m)
        end
        return finish_matrices!(m)
    finally
        close_matrices!(m)
    end
end

# Stream one ordered group. Only the optional dense CSVs need a lookup, and
# only for the current group. Publish the directory once every limit passes.
Base.@kwdef mutable struct MatrixWriter{C}
    cfg::C
    target::String
    n::Int
    groups::Int = 0
    edges::Int = 0
    group_edges::Int = 0
    key::Tuple{String,String} = ("","")
    previous::Tuple{Int,Int} = (0,0)
    sparse::Union{Nothing,IOStream} = nothing
    lookup::Dict{Tuple{Int,Int},NTuple{3,Float64}} = Dict{Tuple{Int,Int},NTuple{3,Float64}}()
end

function start_matrices(out,events,cfg)
    mc = cfg["matrices"]
    mc["enabled"] || return nothing
    n = length(events)
    ordered = sort(events; by=e->e.id)
    all(i->ordered[i].id==i,1:n) || error("Matrix export requires sequential event IDs 1:N")
    if mc["dense"] && n > mc["max_dense_events"]
        error("Dense matrices need $n events; raise matrices.max_dense_events intentionally or set dense=false")
    end
    ispath(joinpath(out,"matrices")) && error("Matrix output exists: $(joinpath(out,"matrices"))")
    mkpath(out)
    target = mktempdir(out; prefix=".matrices-")
    try
        open(joinpath(target,"event_order.csv"),"w") do io
            csvrow(io,"matrix_index","event_id","original_event_id")
            for e in ordered; csvrow(io,e.id,e.id,e.name); end
        end
        open(joinpath(target,"index.csv"),"w") do io
            csvrow(io,"group","station","phase","accepted_edges","events_in_catalog","sparse_file","cc_dense_file","dt_dense_file","lag_dense_file")
        end
        return MatrixWriter(cfg=cfg,target=target,n=n)
    catch
        rm(target;recursive=true)
        rethrow()
    end
end

matrix_batch!(::Nothing,rows) = nothing
finish_matrix_group!(::Nothing) = nothing
finish_matrices!(::Nothing) = nothing
close_matrices!(::Nothing) = nothing

function close_matrices!(m::MatrixWriter)
    isnothing(m.sparse) || close(m.sparse)
    isdir(m.target) && rm(m.target;recursive=true)
    nothing
end

function matrix_batch!(m::MatrixWriter,rows)
    isempty(rows) && return
    mc = m.cfg["matrices"]
    dense = mc["dense"]::Bool
    precision = get(m.cfg["output"],"dt_decimals",4)::Int
    squared = m.cfg["output"]["weight"] == "cc_squared"
    if isnothing(m.sparse)
        key = (first(rows).station,first(rows).phase)
        m.groups==0 || m.key < key || error("Matrix groups must be in increasing station and phase order")
        if dense
            cells = big(3) * m.n * m.n * (m.groups+1)
            cells <= mc["max_dense_cells"] || error("Dense matrices need $cells cells; raise matrices.max_dense_cells intentionally or set dense=false")
        end
        m.key = key
        m.groups += 1
        m.previous = (0,0)
        m.group_edges = 0
        m.sparse = open(joinpath(m.target,@sprintf("group_%04d_edges.csv",m.groups)),"w")
        csvrow(m.sparse,"event_i","event_j","cc_signed","dt_i_minus_j_s","lag_j_later_s","weight")
    end
    io = m.sparse::IOStream
    for r in rows
        (r.station,r.phase)==m.key || error("Close the previous station and phase before writing another")
        1 <= r.i < r.j <= m.n || error("Matrix edge must have 1 <= i < j <= N")
        isfinite(r.cc) && abs(r.cc) <= 1 && isfinite(r.dt) && isfinite(r.lag) ||
            error("Matrix edge contains nonfinite/out-of-range measurements")
        pair = (r.i,r.j)
        m.previous < pair || error("Duplicate or out-of-order matrix edge: $(m.key) $pair")
        m.previous = pair
        m.group_edges += 1
        weight = squared ? r.cc^2 : abs(r.cc)
        csvrow(io,r.i,r.j,r.cc,round(r.dt;digits=precision),round(r.lag;digits=precision),weight)
        dense && (m.lookup[pair]=(r.cc,r.dt,r.lag))
    end
    nothing
end

function finish_matrix_group!(m::MatrixWriter)
    isnothing(m.sparse) && return
    close(m.sparse)
    m.sparse = nothing
    m.edges += m.group_edges
    stem = @sprintf("group_%04d",m.groups)
    dense_names = ["", "", ""]
    if m.cfg["matrices"]["dense"]
        ids = 1:m.n
        precision = get(m.cfg["output"],"dt_decimals",4)
        for (k, quantity) in enumerate((:cc,:dt,:lag))
            name = stem*"_"*string(quantity)*".csv"
            dense_names[k] = name
            open(joinpath(m.target,name),"w") do io
                csvrow(io,"event_id",ids...)
                for i in ids
                    values = fill("NA",m.n)
                    for j in ids
                        row = get(m.lookup,minmax(i,j),nothing)
                        row === nothing && continue
                        value = row[k]
                        quantity != :cc && i > j && (value = -value)
                        values[j] = string(quantity == :cc ? value : round(value;digits=precision))
                    end
                    csvrow(io,i,values...)
                end
            end
        end
        empty!(m.lookup)
    end
    open(joinpath(m.target,"index.csv"),"a") do io
        csvrow(io,m.groups,m.key...,m.group_edges,m.n,stem*"_edges.csv",dense_names...)
    end
    nothing
end

function finish_matrices!(m::MatrixWriter)
    isnothing(m.sparse) || error("Unfinished station and phase in matrix export")
    target, cfg, n = m.target, m.cfg, m.n
    mc = cfg["matrices"]
    open(joinpath(target,"conventions.toml"),"w") do io
        TOML.print(io,Dict("scope"=>"accepted station-phase observations only",
            "event_count"=>n,"group_count"=>m.groups,"edge_count"=>m.edges,
            "dense"=>mc["dense"],"missing_value"=>"NA",
            "diagonal"=>"NA: self-correlations were not computed",
            "cc_symmetry"=>"symmetric", "dt_and_lag_symmetry"=>"antisymmetric",
            "dt_definition"=>"travel_time(i) - travel_time(j), seconds",
            "lag_definition"=>"residual after centring each waveform on its own pick; positive lag means shift j left to align with i, seconds",
            "weight"=>cfg["output"]["weight"],
            "coefficient_lag"=>get(cfg["output"],"coefficient_lag","sampled"),
            "positive_semidefinite_guaranteed"=>false);sorted=true)
    end
    write(joinpath(target,"README.md"),"""
    # Correlation matrices

    `index.csv` identifies each station/phase and its files. `event_order.csv`
    maps matrix indices to the sequential and original event IDs.

    The sparse edge files contain **accepted observations only**, one row for
    each i < j. An absent pair is missing, not a zero coefficient. Rejected pairs
    and pairs that could not be measured do not enter these matrices. Consult the
    run's decision and preprocessing ledgers to understand those omissions.

    Optional dense CSVs have an event-ID header row and first column. `NA` means
    missing, including the diagonal: no self-correlations were calculated.
    Correlation coefficients are symmetric. Differential times and lags are
    antisymmetric, so swapping i and j reverses their sign. Seconds are used.

    Each pair has its own lag. The coefficient uses the lag policy recorded in
    conventions.toml. Such a matrix need not be positive semidefinite.
    Do not silently fill missing entries with zero or treat exported weights as
    independently calibrated timing precision. No station/phase averaging or
    clustering has been performed here.
    """)
    final = joinpath(dirname(target),"matrices")
    mv(target,final)
    println("Matrix export: $(m.groups) station-phase groups, $(m.edges) accepted edges; dense=$(mc["dense"])")
    return final
end
