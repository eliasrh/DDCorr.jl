# Each cache is already sorted by (i,j). Keep a small block per group during
# the final merge. Reopen only at block boundaries, so large networks do not
# require one open file descriptor per station and phase.
const MERGE_BLOCK_ROWS = 1024

mutable struct GroupCursor
    file::String
    offsets::Vector{Int64}
    rows::Vector{Observation}
    index::Int
end
GroupCursor(file) = GroupCursor(file,Int64[],Observation[],0)

function advance!(c::GroupCursor)
    c.index+=1
    c.index<=length(c.rows) && return true
    isempty(c.offsets) && return false
    c.rows=open(c.file) do io
        seek(io,pop!(c.offsets))
        deserialize(io)::Vector{Observation}
    end
    c.index=1
    true
end

# A min-heap of group cursors gives pair order, with station and phase breaking
# ties exactly as in the original sort. Only the root changes after each row.
current(c::GroupCursor)=c.rows[c.index]
function precedes(a,b)
    r=current(a); s=current(b)
    (r.i,r.j,r.station,r.phase)<(s.i,s.j,s.station,s.phase)
end
function sift_down!(heap,k)
    while 2k<=length(heap)
        child=2k
        if child<length(heap) && precedes(heap[child+1],heap[child])
            child+=1
        end
        precedes(heap[child],heap[k]) || break
        heap[child],heap[k]=heap[k],heap[child]
        k=child
    end
end

function atomic_file(f,path;replace=false)
    mkpath(dirname(path))
    !replace && ispath(path) && error("Output already exists: $path")
    mktemp(dirname(path)) do tmp,io
        result=f(io)
        close(io)
        # Both names are on the same filesystem. Replace the cache in a
        # single rename, without first unlinking an entry another run reads.
        if replace
            Base.Filesystem.rename(tmp,path)
        else
            mv(tmp,path)
        end
        result
    end
end

# Rows, coefficient checks and optional rejections are independent records.
# Remember only the offsets of nonempty row blocks for the pair-ordered merge.
# A final NamedTuple closes each file, including groups with no usable traces.
function cached_group(consume,cursor,station,phase,entries,cfg,plan)
    path=cursor.file
    reuse=cfg["runtime"]["resume"] && isfile(path)
    reuse && println("  Reusing verified-content cached group")
    if cfg["plots"]["enabled"]
        # Figures and closure diagnostics need random access to all groups.
        result=if reuse
            deserialize(path)
        else
            atomic_file(path;replace=true) do io
                r=process_group(station,phase,entries,cfg,plan)
                serialize(io,r)
                r
            end
        end
        cursor.rows=result.rows
        consume(result.rows,result.checks,result.rejected)
        return result
    end
    if reuse
        return open(path) do io
            while true
                offset=position(io)
                item=deserialize(io)
                if item isa NamedTuple
                    eof(io) || error("Unexpected data after group summary in $path")
                    return item
                elseif item isa Vector{Observation}
                    push!(cursor.offsets,offset)
                    consume(item,FittedCoefficient[],Tuple[])
                else
                    checks,rejected=item
                    consume(Observation[],checks,rejected)
                end
            end
        end
    end
    atomic_file(path;replace=true) do io
        function emit(rows,checks,rejected)
            for chunk in Iterators.partition(rows,MERGE_BLOCK_ROWS)
                push!(cursor.offsets,position(io))
                serialize(io,collect(chunk))
            end
            serialize(io,(checks,rejected))
            consume(rows,checks,rejected)
        end
        result=process_group(station,phase,entries,cfg,plan;emit)
        serialize(io,result)
        result
    end
end

weight_for(r,squared)=squared ? r.cc^2 : abs(r.cc)
function write_dtcc(io,r,header,precision,weight)
    header && println(io,"# $(r.i) $(r.j) 0.0")
    @printf(io,"%-12s % .*f %.6f %s\n",r.station,precision,r.dt,weight,r.phase)
end

function publish_group(out,stations,station,phase,entries,cfg,plan,matrices,audits,cursor)
    station in stations || error("Missing coordinates for $station")
    decimals=cfg["output"]["dt_decimals"]::Int
    squared=cfg["output"]["weight"]=="cc_squared"
    function publish(dt)
        result=cached_group(cursor,station,phase,entries,cfg,plan) do rows,checks,rejected
            if !isnothing(dt)
                for r in rows
                    write_dtcc(dt,r,true,decimals,weight_for(r,squared))
                end
            end
            matrix_batch!(matrices,rows)
            for t in rejected
                csvrow(audits.rejected,t...)
            end
            for c in checks
                source=isfinite(c.fitted_cc) ? "fitted" : "sampled_fallback"
                csvrow(audits.fitted,c.i,c.j,station,phase,c.sampled_lag,c.sampled_cc,c.fitted_lag,c.fitted_cc,source)
            end
        end
        finish_matrix_group!(matrices)
        reverse!(cursor.offsets)
        result
    end
    if cfg["output"]["dtcc_layout"]=="combined"
        return publish(nothing)
    end
    # Header validation limits the network/station to safe path components.
    atomic_file(publish,joinpath(out,"correlations",station,phase,"dt.cc"))
end

function merge_groups!(heap,dt,audit,near,cfg,report_rows)
    filter!(advance!,heap)
    for k in (length(heap)÷2):-1:1
        sift_down!(heap,k)
    end
    precision=cfg["output"]["dt_decimals"]::Int
    squared=cfg["output"]["weight"]=="cc_squared"
    threshold=Float64(cfg["output"]["near_identity_cc"])
    keep=cfg["plots"]["enabled"]::Bool
    previous=(0,0)
    pairs=p=s=0
    while !isempty(heap)
        r=current(heap[1])
        pair=(r.i,r.j)
        header=pair!=previous
        pairs+=header
        previous=pair
        p+=r.phase=="P"
        s+=r.phase=="S"
        keep && push!(report_rows,r)
        weight=weight_for(r,squared)
        isnothing(dt) || write_dtcc(dt,r,header,precision,weight)
        t=round(r.dt;digits=precision)
        lag=round(r.lag;digits=precision)
        csvrow(audit,r.i,r.j,r.station,r.phase,t,lag,r.cc,weight,r.second_cc,r.gap,r.snr,r.ncomponents,r.distance,r.components)
        if abs(r.cc)>=threshold
            csvrow(near,r.i,r.j,r.station,r.phase,r.cc,lag,t,"review waveform overlap and independent arrivals; similarity alone does not prove duplicate event")
        end
        if !advance!(heap[1])
            last=pop!(heap)
            isempty(heap) && break
            heap[1]=last
        end
        sift_down!(heap,1)
    end
    (;p,s,pairs)
end

function write_pair_outputs(out,cursors,cfg,rows)
    open(joinpath(out,"correlations.csv"),"w") do audit
        csvrow(audit,"event_i","event_j","station","phase","dt_s","lag_B_later_s","cc_signed","weight","second_peak","peak_gap","minimum_snr","ncomponents","distance_km","components")
        open(joinpath(out,"near_identity.csv"),"w") do near
            csvrow(near,"event_i","event_j","station","phase","cc_signed","lag_s","dt_s","interpretation")
            merge_file(dt)=merge_groups!(cursors,dt,audit,near,cfg,rows)
            cfg["output"]["dtcc_layout"]=="station_phase" && return merge_file(nothing)
            atomic_file(merge_file,joinpath(out,"dt.cc"))
        end
    end
end

function export_groups(out,events,stations,groups,plans,cfg)
    cache=cfg["runtime"]["cache_dir"]
    mkpath(cache)
    cursors=GroupCursor[]
    results=NamedTuple[]
    rows=Observation[]
    files=IOStream[]
    function table(name,columns...)
        io=open(joinpath(out,name),"w")
        push!(files,io)
        csvrow(io,columns...)
        io
    end
    matrices=start_matrices(out,events,cfg)
    try
        summary=table("group_summary.csv","station","phase","files","prepared_events","status","count")
        issues=table("preprocessing_issues.csv","station","phase","path","reason")
        rejected=cfg["output"]["write_rejected_pairs"] ?
            table("rejected_pairs.csv","event_i","event_j","station","phase","reason","cc","lag_s") : nothing
        fitted=cfg["output"]["coefficient_lag"]=="fitted" ?
            table("coefficient_audit.csv","event_i","event_j","station","phase","sampled_lag_s","sampled_r","fitted_lag_s","fitted_r","coefficient_source") : nothing
        for key in sort!(collect(keys(groups)))
            station,phase=key
            entries=groups[key]
            println("$station $phase: preparing $(length(entries)) SAC traces...");flush(stdout)
            fingerprint=group_fingerprint(entries,cfg["phase"][phase],cfg)
            cursor=GroupCursor(joinpath(cache,fingerprint*".jls"))
            r=publish_group(out,stations,station,phase,entries,cfg,plans[key],matrices,(;rejected,fitted),cursor)
            push!(cursors,cursor)
            cfg["plots"]["enabled"] && push!(results,r)
            for (k,v) in sort(collect(r.counts))
                csvrow(summary,station,phase,r.files,r.prepared_events,k,v)
            end
            for (path,reason) in r.issues
                csvrow(issues,station,phase,path,reason)
            end
            println("  $(get(r.counts,"accepted",0)) accepted; $(length(r.issues)) trace exclusions")
        end
        finish_matrices!(matrices)
    finally
        close_matrices!(matrices)
        foreach(close,files)
    end
    cfg["plots"]["enabled"] && sizehint!(rows,sum(g->length(g.rows),results;init=0))
    counts=write_pair_outputs(out,cursors,cfg,rows)
    results,rows,counts
end
