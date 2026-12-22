@testset "Sparse/dense matrix conventions and limits" begin
    events = [(id=1,name="event_90"),(id=2,name="event_007"),(id=3,name="isolated")]
    rows = [DDCorr.Observation(1,2,"XX.A","P",0.25,-0.03,-0.8,0.1,0.7,4.0,1,1.0,"HHZ")]
    cfg = Dict("matrices"=>Dict("enabled"=>true,"dense"=>true,"max_dense_events"=>10,"max_dense_cells"=>100),
               "output"=>Dict("weight"=>"cc_squared"))
    mktempdir() do root
        dir=DDCorr.write_matrices(root,events,rows,cfg)
        cc=readlines(joinpath(dir,"group_0001_cc.csv"))
        dt=readlines(joinpath(dir,"group_0001_dt.csv"))
        lag=readlines(joinpath(dir,"group_0001_lag.csv"))
        @test cc[2]=="1,\"NA\",\"-0.8\",\"NA\""
        @test cc[3]=="2,\"-0.8\",\"NA\",\"NA\""
        @test cc[4]=="3,\"NA\",\"NA\",\"NA\""
        @test dt[2]=="1,\"NA\",\"0.25\",\"NA\""
        @test dt[3]=="2,\"-0.25\",\"NA\",\"NA\""
        @test lag[3]=="2,\"0.03\",\"NA\",\"NA\""
        weight=parse(Float64,split(readlines(joinpath(dir,"group_0001_edges.csv"))[2],',')[6])
        @test weight≈0.64
        @test occursin("3,3,\"isolated\"",read(joinpath(dir,"event_order.csv"),String))
        @test_throws ErrorException DDCorr.write_matrices(root,events,rows,cfg)
    end
    mktempdir() do root
        limited=deepcopy(cfg);limited["matrices"]["max_dense_cells"]=26
        @test_throws ErrorException DDCorr.write_matrices(root,events,rows,limited)
        @test !ispath(joinpath(root,"matrices"))
        @test_throws ErrorException DDCorr.write_matrices(root,events,vcat(rows,rows),cfg)
    end
    mktempdir() do root
        sparse=deepcopy(cfg);sparse["matrices"]["dense"]=false
        dir=DDCorr.write_matrices(root,events,rows,sparse)
        @test isfile(joinpath(dir,"group_0001_edges.csv"))
        @test !isfile(joinpath(dir,"group_0001_cc.csv"))
    end
end

@testset "Matrix batches preserve ordering, guard duplicates and enforce cumulative limits" begin
    events = [(id=i,name="event$i") for i in 3:-1:1]
    edge(i,j,sta) = DDCorr.Observation(i,j,sta,"P",0.2142345,-0.038394,-0.8,0.1,0.7,4.0,1,1.0,"HHZ")
    a,b,c = edge(1,2,"XX.A"),edge(1,3,"XX.A"),edge(1,2,"XX.B")
    for dense in (false,true)
        opts = Dict("matrices"=>Dict("enabled"=>true,"dense"=>dense,"max_dense_events"=>10,"max_dense_cells"=>54),
                    "output"=>Dict("weight"=>"cc","dt_decimals"=>5))
        mktempdir() do root
            ref = DDCorr.write_matrices(joinpath(root,"ref"),events,[c,b,a],opts)
            m = DDCorr.start_matrices(root,events,opts)
            try
                DDCorr.matrix_batch!(m,[a])
                DDCorr.matrix_batch!(m,[b])
                @test dense || isempty(m.lookup)
                DDCorr.finish_matrix_group!(m)
                DDCorr.finish_matrix_group!(m) # A group with no accepted edges.
                DDCorr.matrix_batch!(m,[c])
                DDCorr.finish_matrix_group!(m)
                target = DDCorr.finish_matrices!(m)
                @test readdir(target) == readdir(ref)
                @test all(f->read(joinpath(target,f)) == read(joinpath(ref,f)),readdir(ref))
            finally
                DDCorr.close_matrices!(m)
            end
        end
        mktempdir() do root
            opts["matrices"]["max_dense_cells"]=53
            m = DDCorr.start_matrices(root,events,opts)
            try
                DDCorr.matrix_batch!(m,[a])
                if dense
                    DDCorr.finish_matrix_group!(m)
                    @test_throws ErrorException DDCorr.matrix_batch!(m,[c])
                else
                    @test_throws ErrorException DDCorr.matrix_batch!(m,[a])
                end
            finally
                DDCorr.close_matrices!(m)
            end
            @test isempty(readdir(root))
        end
    end
end
