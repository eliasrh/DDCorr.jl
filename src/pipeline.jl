struct Observation
    i::Int
    j::Int
    station::String
    phase::String
    dt::Float64
    lag::Float64
    cc::Float64
    second_cc::Float64
    gap::Float64
    snr::Float64
    ncomponents::Int
    distance::Float64
    components::String
end

struct FittedCoefficient
    i::Int
    j::Int
    sampled_lag::Float64
    sampled_cc::Float64
    fitted_lag::Float64
    fitted_cc::Float64
end

function compatible(a,b,tol)
    for k in (58,59)
        x,y=a.header.floats[k],b.header.floats[k]
        if isfinite(x) && isfinite(y)
            diff=k==58 ? abs(mod(x-y+180,360)-180) : abs(x-y)
            diff<=tol || return false
        elseif isfinite(x)!=isfinite(y)
            return false
        end
    end
    return true
end

function group_fingerprint(entries,pc,cfg)
    # Change the algorithm version whenever numerical behavior changes.
    io=IOBuffer();print(io,"DDCorr-v0.2.0\n")
    for file in ("sac.jl","signal.jl","pipeline.jl","exports.jl")
        write(io,read(joinpath(@__DIR__,file)))
    end
    print(io,cfg["output"]["write_rejected_pairs"]); TOML.print(io,Dict("plots"=>cfg["plots"]))
    TOML.print(io,Dict("coefficient_lag"=>cfg["output"]["coefficient_lag"]))
    TOML.print(io,Dict("phase"=>pc,"preprocess"=>cfg["preprocess"],"quality"=>cfg["quality"]))
    ctx=SHA.SHA2_256_CTX()
    SHA.update!(ctx,take!(io))
    for (e,h) in entries
        # SHA reads the SAC file in chunks. Flush one metadata record at a time.
        digest=open(sha256,h.path)
        println(io,e.id,' ',e.origin,' ',e.latitude,' ',e.longitude,' ',channelkey(h),
                ' ',h.path,' ',filesize(h.path),' ',bytes2hex(digest))
        SHA.update!(ctx,take!(io))
    end
    bytes2hex(SHA.digest!(ctx))
end

"Budget a single station and phase using headers, before reading waveforms or cached results."
function group_plan(station,phase,entries,cfg)
    n_events=length(Set(e.id for (e,h) in entries))
    pairs=binomial(n_events,2)
    budget=cfg["runtime"]["max_pairs_per_group"]
    budget>0 && pairs>budget && error("$station $phase has $n_events candidate events and $pairs possible pairs, above runtime.max_pairs_per_group=$budget. Select fewer events or increase the limit under [runtime] in the run TOML.")

    pc=cfg["phase"][phase]
    fs=pc["sample_rate_hz"]
    ncore=round(Int,(pc["window_s"][2]-pc["window_s"][1])*fs)+1
    nlag=round(Int,pc["max_lag_s"]*fs)
    nfft=nextpow(2,2ncore+2nlag-1)
    longest=maximum((Int(h.ints[10]) for (e,h) in entries);init=0)
    workers=min(Threads.nthreads(),max(0,n_events-1))
    raw_trace_bytes=10*8*longest
    prepared_trace_bytes=8*(ncore+4nlag+1)+32*(nfft÷2+1)
    if cfg["output"]["coefficient_lag"]=="fitted" && cfg["quality"]["subsample"]
        prepared_trace_bytes+=8*(ncore+2nlag+5)
    end
    worker_bytes=16*(nfft÷2+1)+16*nfft+16*(2nlag+1)
    bytes=raw_trace_bytes+length(entries)*prepared_trace_bytes+workers*worker_bytes
    bytes>cfg["runtime"]["max_group_memory_mib"]*2^20 && error("$station $phase needs an estimated $(round(bytes/2^20;digits=1)) MiB for waveform preparation and FFT work areas, above runtime.max_group_memory_mib. Select fewer events, shorten the windows, or increase the allowance under [runtime] in the run TOML.")
    (;pairs,workers,bytes)
end

# Julia's reduce(vcat, parts; init=...) repeatedly copies the growing prefix.
# The vector-of-vectors specialization without init sizes the result once.
join_rows(parts::Vector{Vector{T}}) where T = isempty(parts) ? T[] : reduce(vcat,parts)

const PAIR_BATCH_SIZE = 65_536

# Advance through the upper triangle without allocating a list of pairs.
# A span may start or stop in the middle of a long row, so even a station
# with tens of thousands of events can use every available worker.
function skip_pairs(i,j,n,count)
    while count>0
        step=min(count,n-j+1)
        j+=step
        count-=step
        if j>n
            i+=1
            j=i+1
        end
    end
    i,j
end

function measure_span!(group,w,counts,hist,batch,ia,ib,count)
    (;station,phase,ids,prepared,parents,pc,quality,fitted_output,keep_rejected,tol)=group
    totalcurve=similar(w.curve)
    common=String[]; bases=Float64[]
    for _ in 1:count
        A=prepared[ids[ia]]
        B=prepared[ids[ib]]
        empty!(common)
        for key in keys(A)
            haskey(B,key) && compatible(A[key],B[key],tol) && push!(common,key)
        end
        sort!(common)
        state=""; measured=nothing
        if length(common)<pc["min_components"]
            state="insufficient_components"
        else
            a,b=A[common[1]],B[common[1]]
            distance=haversine(a.event,b.event)
            if quality["max_pair_distance_km"]>0 && distance>quality["max_pair_distance_km"]
                state="pair_distance"
            else
                fill!(totalcurve,0)
                snr=Inf
                for key in common
                    totalcurve .+= correlation!(w,A[key],B[key])
                    snr=min(snr,A[key].snr,B[key].snr)
                end
                totalcurve ./= length(common)
                m=measure(totalcurve,pc,quality); measured=m; state=m.status
                bin=clamp(floor(Int,(m.cc+1)*20)+1,1,40)
                hist[bin]+=1
                if state=="accepted"
                    # Individual component picks can differ slightly: each component
                    # must have the same reduced pick difference before curve stacking.
                    empty!(bases)
                    for k in common
                        push!(bases,A[k].reduced_pick-B[k].reduced_pick)
                    end
                    if maximum(bases)-minimum(bases)>quality["component_pick_tolerance_s"]
                        state="component_pick_mismatch"
                    else
                        exported_cc=m.cc
                        if fitted_output
                            fitted_cc=m.lag==m.sampled_lag ? m.cc : fitted_correlation!(w.ab,A,B,common,parents,m.lag)
                            push!(batch.checks,FittedCoefficient(ids[ia],ids[ib],m.sampled_lag,m.cc,m.lag,fitted_cc))
                            # A constant shifted window has undefined Pearson r.
                            # Keep its original measurement and identify the fallback in the audit.
                            isfinite(fitted_cc) && (exported_cc=fitted_cc)
                        end
                        obs=Observation(ids[ia],ids[ib],station,phase,mean(bases)-m.lag,m.lag,exported_cc,
                            m.second_cc,m.gap,snr,length(common),distance,join(common,';'))
                        push!(batch.rows,obs)
                    end
                end
            end
        end
        counts[state]=get(counts,state,0)+1
        if keep_rejected && state!="accepted"
            push!(batch.rejected,(ids[ia],ids[ib],station,phase,state,
                  measured===nothing ? NaN : measured.cc,measured===nothing ? NaN : measured.lag))
        end
        ib+=1
        if ib>length(ids)
            ia+=1
            ib=ia+1
        end
    end
end

function process_group(station,phase,entries,cfg,plan=group_plan(station,phase,entries,cfg);
                       emit=nothing, batch_size=PAIR_BATCH_SIZE)
    pc=cfg["phase"][phase]; quality=cfg["quality"]
    fitted_output=cfg["output"]["coefficient_lag"]=="fitted"
    parents=Dict{String,FilteredWindow}()
    prepared=Dict{Int,Dict{String,CachedTrace}}(); issues=Tuple{String,String}[]
    for (e,h) in entries
        try
            c,parent=prepare_trace(e,h,pc,cfg["preprocess"],fitted_output && quality["subsample"])
            traces=get!(prepared,e.id,Dict{String,CachedTrace}())
            key=channelkey(h)
            haskey(traces,key) && error("Duplicate event/channel SAC file")
            traces[key]=c
            isnothing(parent) || (parents[h.path]=parent)
        catch err
            # Data problems are audited; programming/API errors must stop the run.
            err isa ErrorException || rethrow()
            push!(issues,(h.path,sprint(showerror,err)))
        end
    end
    ids=sort(collect(keys(prepared))); n=length(ids)
    rows=Observation[]; checks=FittedCoefficient[]; rejected=Tuple[]
    nw=min(plan.workers,max(0,n-1))
    worker_counts=[Dict{String,Int}() for _ in 1:nw]
    worker_hist=[zeros(Int,40) for _ in 1:nw]
    keep_rejected=cfg["output"]["write_rejected_pairs"]
    if n>=2
        sample=first(values(prepared[ids[1]]))
        # Allocate plans serially; worker tasks own their buffers even if tasks migrate.
        work=[CorrelationWorkspace(sample.nfft,sample.nlag) for _ in 1:nw]
        group=(;station,phase,ids,prepared,parents,pc,quality,fitted_output,keep_rejected,
               tol=cfg["preprocess"]["orientation_tolerance_deg"])
        left=binomial(n,2)
        i,j=1,2
        batch_size>0 || error("Pair batch size must be positive")
        while left>0
            take=isnothing(emit) ? left : min(left,batch_size)
            workers=min(nw,take)
            slots=[(rows=Observation[],checks=FittedCoefficient[],rejected=Tuple[]) for _ in 1:workers]
            unit,extra=divrem(take,workers)
            @sync for worker in 1:workers
                count=unit+(worker<=extra)
                let ia=i, ib=j, size=count, slot=slots[worker]
                    Threads.@spawn measure_span!(group,work[worker],worker_counts[worker],
                                                 worker_hist[worker],slot,ia,ib,size)
                end
                i,j=skip_pairs(i,j,n,count)
            end
            # Drain in pair order, independent of task completion order.
            batch=(join_rows([s.rows for s in slots]), join_rows([s.checks for s in slots]),
                   join_rows([s.rejected for s in slots]))
            if isnothing(emit)
                rows,checks,rejected=batch
            else
                emit(batch...)
            end
            left-=take
        end
    end
    counts=Dict{String,Int}()
    for d in worker_counts,(k,v) in d;counts[k]=get(counts,k,0)+v;end
    hist=reduce(+,worker_hist;init=zeros(Int,40))
    # Only accepted observations qualify for pictures. Explicit requested pairs
    # use the same computed observations and curves as scientific outputs.
    examples=NamedTuple[]
    if cfg["plots"]["enabled"] && (cfg["plots"]["examples"] || cfg["plots"]["filters"]) && !isempty(rows) && (isempty(cfg["plots"]["example_stations"]) || station in cfg["plots"]["example_stations"]) && phase in cfg["plots"]["example_phases"]
        requested=Set(Tuple(sort(Int.(pair))) for pair in cfg["plots"]["event_pairs"])
        selected=if isempty(requested)
            # Use the sampled score that admitted each observation. Changing the
            # export weight then leaves the weak/middle/strong examples comparable.
            ranked=sortperm(eachindex(rows);by=i->(abs(fitted_output ? checks[i].sampled_cc : rows[i].cc),rows[i].i,rows[i].j))
            rows[ranked[unique([1,cld(length(ranked),2),length(ranked)])]]
        else
            filter(r->(r.i,r.j) in requested,rows)
        end
        # Store a bounded set per group; globally capped again by the report.
        isempty(requested) && (selected=selected[1:min(length(selected),max(1,cfg["plots"]["max_examples"]))])
        fallback_lags=Dict((c.i,c.j)=>c.sampled_lag for c in checks if !isfinite(c.fitted_cc))
        for row in selected
            keys=split(row.components,';');A=prepared[row.i];B=prepared[row.j]
            w=CorrelationWorkspace(A[keys[1]].nfft,A[keys[1]].nlag);curve=zeros(length(w.curve))
            component_curves=[copy(correlation!(w,A[k],B[k])) for k in keys]
            for c in component_curves;curve .+= c;end
            curve ./= length(keys)
            summaries=if phase=="S"
                grid_lag=measure(curve,pc,quality).sampled_lag
                grid_index=round(Int,grid_lag*pc["sample_rate_hz"])+A[keys[1]].nlag+1
                map(keys,component_curves) do k,c
                    individual=measure(c,pc,quality)
                    at_grid=c[grid_index]
                    at_output=fitted_output && row.lag!=grid_lag ? fitted_correlation!(w.ab,A,B,(k,),parents,row.lag) : at_grid
                    (channel=A[k].header.channel,best_lag=individual.sampled_lag,best_cc=individual.cc,at_grid=at_grid,at_output=at_output)
                end
            else
                NamedTuple[]
            end
            score_lag=get(fallback_lags,(row.i,row.j),row.lag)
            a,b=A[keys[1]],B[keys[1]]
            shifted=fitted_output && quality["subsample"] ? sample_shifted!(zeros(b.ncore),parents[b.header.path],row.lag) : nothing
            push!(examples,(row=row,a=a,b=b,curve=curve,score_lag=score_lag,shifted=shifted,components=summaries))
        end
    end
    return (station=station,phase=phase,rows=rows,checks=checks,counts=counts,hist=hist,issues=issues,
            examples=examples,prepared_events=n,files=length(entries),rejected=rejected)
end

function write_catalog(events,out,cfg)
    open(joinpath(out,"catalog.txt"),"w") do io
        # Keep the original ten-column format when the entire archive lacks MAG.
        include_mag=any(e->isfinite(e.magnitude),events)
        for e in events
            dt=unix2datetime(floor(e.origin)); secs=second(dt)+mod(e.origin,1)
            @printf(io,"%04d %02d %02d %02d %02d %.6f %.7f %.7f %.4f ",
                year(dt),month(dt),day(dt),hour(dt),minute(dt),secs,e.latitude,e.longitude,e.depth)
            include_mag && print(io,Float32(e.magnitude),' ')
            println(io,e.id)
        end
    end
    stations=Dict{String,Vector{Vector{Float64}}}()
    for e in events,h in e.headers
        coords=h.floats[[32,33,34]]
        all(isfinite,coords) || continue
        push!(get!(stations,stationkey(h),Vector{Float64}[]),coords)
    end
    open(joinpath(out,"stations.txt"),"w") do io
        for key in sort(collect(keys(stations)))
            coords=reduce(hcat,stations[key])
            maximum(coords[1,:])-minimum(coords[1,:])<=cfg["input"]["station_coordinate_tolerance_deg"] &&
            maximum(coords[2,:])-minimum(coords[2,:])<=cfg["input"]["station_coordinate_tolerance_deg"] &&
            maximum(coords[3,:])-minimum(coords[3,:])<=cfg["input"]["station_elevation_tolerance_m"] || error("Station $key moved; split station epochs before export")
            @printf(io,"%s %.7f %.7f %.3f\n",key,median(coords[1,:]),median(coords[2,:]),median(coords[3,:]))
        end
    end
    return Set(keys(stations))
end

include("exports.jl")

"Run the complete correlation workflow; source SAC files are never modified."
function run(path;args=String[])
    run_config(load_config(path),args)
end

function run_config(cfg,args)
    start=time()
    path=cfg["configuration_source"]
    for arg in args
        startswith(arg,"--sac-dir=") && (cfg["input"]["sac_root"]=abspath(split(arg,'=';limit=2)[2]))
        arg=="--no-plots" && (cfg["plots"]["enabled"]=false)
    end
    mode="--inspect" in args ? "inspect" : "correlate"
    stamp=mode*"_"*Dates.format(now(UTC),"yyyy-mm-dd_HHMMSS_sss")
    out=joinpath(cfg["output"]["root"],stamp)
    ispath(out) && error("Output already exists: $out")
    mkpath(out)
    open(joinpath(out,"effective_config.toml"),"w") do io;TOML.print(io,cfg);end
    provenance=Dict("julia_version"=>string(VERSION),"source_sha256"=>Dict(basename(f)=>bytes2hex(open(sha256,f)) for f in readdir(@__DIR__;join=true) if isfile(f)))
    open(joinpath(out,"software_provenance.toml"),"w") do io;TOML.print(io,provenance);end
    println("Configuration: $(abspath(path))\nSAC input: $(cfg["input"]["sac_root"])\n$(uppercasefirst(mode)) directory: $out\nReading SAC metadata...")
    write_run_guide(out,cfg,mode,"started")
    try
    events=inventory(cfg,out)
    stations=write_catalog(events,out,cfg)
    println("$(length(events)) valid events. Sequential IDs: event_id_map.csv. Pick/window checks: phase_readiness.csv.")
    resolve_requested_pairs!(cfg,events)
    if "--inspect" in args
        write_run_guide(out,cfg,mode,"complete")
        println("Inspection complete. No waveforms correlated. Read phase_readiness.csv before processing.")
        return out
    end
    groups=Dict{Tuple{String,String},Vector{Tuple{Event,SACHeader}}}()
    for e in events,h in e.headers,phase in enabled_phases(cfg)
        phase_component(h,phase;tolerance_deg=cfg["input"]["component_inclination_tolerance_deg"]) || continue
        push!(get!(groups,(stationkey(h),phase),Tuple{Event,SACHeader}[]),(e,h))
    end
    check_example_budget(groups,cfg)
    # Check every group's limits before filtering the first waveform. A cache
    # hit is subject to the same preflight as a fresh calculation.
    plans=Dict(key=>group_plan(key...,entries,cfg) for (key,entries) in groups)
    FFTW.set_num_threads(1);BLAS.set_num_threads(1)
    results,rows,counts=export_groups(out,events,stations,groups,plans,cfg)
    if cfg["plots"]["enabled"]
        serialize(joinpath(out,"report_data.jls"),(events=events,groups=results,rows=rows,cfg=cfg))
    end
    summary=Dict("events"=>length(events),"sac_files"=>sum(length(e.headers) for e in events),
        "accepted_P"=>counts.p,"accepted_S"=>counts.s,
        "catalog_has_magnitude_column"=>any(e->isfinite(e.magnitude),events),
        "event_pairs"=>counts.pairs,"threads"=>Threads.nthreads(),
        "correlation_elapsed_s"=>time()-start,"julia_version"=>string(VERSION),
        "dt_convention"=>"(arrival_i-origin_i)-(arrival_j-origin_j); lag positive when B later relative to its pick",
        "id_convention"=>"1..N for valid selected event directories in lexical order; isolated events retained",
        "polarity"=>cfg["quality"]["polarity"],"weight"=>cfg["output"]["weight"],
        "coefficient_lag"=>cfg["output"]["coefficient_lag"])
    open(joinpath(out,"run_summary.toml"),"w") do io;TOML.print(io,summary);end
    if cfg["plots"]["enabled"]
        println("Rendering diagnostics...")
        isdefined(@__MODULE__,:make_report) || include(joinpath(@__DIR__,"report.jl"))
        Base.invokelatest(()->make_report(out,events,results,rows,cfg))
    end
    counts.pairs==0 && println("WARNING: No accepted correlations. Inspect phase_readiness.csv, preprocessing_issues.csv and group_summary.csv.")
    write_run_guide(out,cfg,mode,"complete")
    println("Done: $out\n$(counts.p+counts.s) observations in $(round(time()-start;digits=1)) s")
    cfg["plots"]["enabled"] && println("Open in your browser: $(joinpath(out,"report.html"))")
    out
    catch err
        open(joinpath(out,"failure.txt"),"w") do io
            println(io,sprint(showerror,err))
            println(io,"\nRun incomplete. Do not use any partial relocation exports in this directory.")
        end
        write_run_guide(out,cfg,mode,"failed")
        rethrow()
    end
end

"Inspect SAC metadata and phase/window readiness without running correlations."
inspect(path;args=String[])=run(path;args=vcat(args,["--inspect"]))
