@testset "Catalogue at inspection, exact per-group files, cache and batch order" begin
    mktempdir() do root
        config=joinpath(root,"run.toml")
        write(config,"""
        [input]
        sac_dir = "sac"
        [output]
        directory = "results"
        coefficient_lag = "fitted"
        write_rejected_pairs = true
        [plots]
        enabled = false
        """)
        # Three identical broadband arrivals per station, plus one short trace
        # group with no usable samples. Preserve original folder and event IDs.
        rng=MersenneTwister(123)
        data=Float32.(0.001randn(rng,8000))
        data[3990:4050] .+= randn(rng,Float32,61)
        for event in 1:3, sta in ("ABC","DEF","BAD"), channel in ("HHN","HHZ")
            dir=mkpath(joinpath(root,"sac","input-$event"))
            path=joinpath(dir,"$sta-$channel.sac")
            write_synthetic_sac(path)
            open(path,"r+") do io
                seek(io,440); write(io,sta)
                seek(io,600); write(io,channel)
                seek(io,232); write(io,Float32(channel=="HHZ" ? 0 : 90))
                seek(io,28); write(io,Float32(event))
                sta=="BAD" && return
                seek(io,0); write(io,0.01f0)
                seek(io,20); write(io,0f0,79.99f0,Float32(event),40f0)
                seek(io,40); write(io,40f0)
                seek(io,316); write(io,Int32(length(data)))
                seek(io,632); write(io,data)
            end
        end
        insp=M.inspect(config)
        @test !ispath(joinpath(insp,"dt.cc"))
        @test !isdir(joinpath(insp,"correlations"))
        @test !ispath(joinpath(root,".ddcorr_cache"))
        settings=M.load_config(config)
        @test settings["output"]["dtcc_layout"]=="combined"
        settings["output"]["dtcc_layout"]="typo"
        @test_throws "output.dtcc_layout" M.validate_config(settings)
        # A failure in the pair budget must still leave usable metadata.
        settings["output"]["dtcc_layout"]="both"
        settings["runtime"]["max_pairs_per_group"]=1
        @test_throws "possible pairs" M.run_config(settings,String[])
        failed=only(filter(p->startswith(basename(p),"correlate_"),readdir(joinpath(root,"results");join=true)))
        @test !isfile(joinpath(failed,"dt.cc"))
        @test !isdir(joinpath(failed,"correlations"))
        settings=M.load_config(config)
        settings["output"]["dtcc_layout"]="both"
        both=M.run_config(settings,String[])
        @test !isfile(joinpath(both,"report_data.jls"))
        for name in ("catalog.txt","stations.txt","event_id_map.csv")
            @test read(joinpath(insp,name))==read(joinpath(failed,name))==read(joinpath(both,name))
        end
        expected=Dict{Tuple{String,String},Vector{String}}()
        header=""
        for line in eachline(joinpath(both,"dt.cc"))
            if startswith(line,"#")
                header=line
            else
                fields=split(line)
                append!(get!(Vector{String},expected,(first(fields),last(fields))),(header,line))
            end
        end
        # Split inside an event row. Batch boundaries must preserve the full
        # precision observations, coefficient checks, order and decision counts.
        scratch=mktempdir(root)
        events=M.inventory(settings,scratch)
        entries=[(e,h) for e in events for h in e.headers if h.station=="ABC" && h.channel=="HHZ"]
        whole=M.process_group("XX.ABC","P",entries,settings)
        blocks=NamedTuple[]
        drain(rows,checks,rejected)=push!(blocks,(;rows,checks,rejected))
        streamed=M.process_group("XX.ABC","P",entries,settings;emit=drain,batch_size=1)
        @test length(blocks)==3 && isempty(streamed.rows) && isempty(streamed.checks)
        @test streamed.counts==whole.counts && streamed.hist==whole.hist
        for field in (:rows,:checks,:rejected)
            @test isequal(reduce(vcat,[getproperty(b,field) for b in blocks]),getproperty(whole,field))
        end
        @test length(expected)==4
        @test sum(length,values(expected))==24
        # Replay the same content cache into each alternative layout.
        cache=joinpath(root,".ddcorr_cache")
        times=mtime.(readdir(cache;join=true))
        @test length(times)==6
        settings["output"]["dtcc_layout"]="station_phase"
        splitrun=M.run_config(settings,String[])
        @test !isfile(joinpath(splitrun,"dt.cc"))
        for dir in (both,splitrun), sta in ("XX.ABC","XX.DEF","XX.BAD"), ph in ("P","S")
            file=joinpath(dir,"correlations",sta,ph,"dt.cc")
            @test readlines(file)==get(expected,(sta,ph),String[])
        end
        combined=M.run(config)
        @test !isdir(joinpath(combined,"correlations"))
        @test read(joinpath(combined,"dt.cc"))==read(joinpath(both,"dt.cc"))
        @test times==mtime.(readdir(cache;join=true))
        for file in ("group_summary.csv","correlations.csv","coefficient_audit.csv",
                     "rejected_pairs.csv","near_identity.csv","preprocessing_issues.csv","matrices/index.csv")
            @test read(joinpath(both,file))==read(joinpath(splitrun,file))==read(joinpath(combined,file))
        end
        summary=TOML.parsefile(joinpath(splitrun,"run_summary.toml"))
        @test (summary["event_pairs"],summary["accepted_P"],summary["accepted_S"])==(3,6,6)
        # A failed group must never publish a partially written dt.cc.
        dest=joinpath(root,"partial","dt.cc")
        @test_throws ErrorException M.atomic_file(dest) do io
            write(io,"# 1 2 0.0\n")
            error("interrupted")
        end
        @test !isfile(dest)
    end
end

@testset "Upper triangle spans and linear row joining" begin
    for n in (2,7,31)
        pairs=[(i,j) for i in 1:n-1 for j in i+1:n]
        @test [M.skip_pairs(1,2,n,k) for k in 0:length(pairs)-1]==pairs
        @test M.skip_pairs(1,2,n,length(pairs))==(n,n+1)
    end
    @test M.skip_pairs(1,2,30_000,65_536)==(3,5543)
    @test M.join_rows(Vector{Int}[])==Int[]
    parts=[collect(1:4) for _ in 1:1000]
    @test M.join_rows(parts)==repeat(1:4,1000)
    @test (@allocated M.join_rows(parts)) < 1_000_000
end
