@testset "Explicit P/S selection reaches inventory, processing and exports" begin
    mktempdir() do root
        cfgfile=joinpath(root,"run.toml")
        write(cfgfile,"[S]\nenabled=false\n")
        @test M.enabled_phases(M.load_config(cfgfile)) == ("P",)
        write(cfgfile,"[P]\nenabled=false\n")
        @test M.enabled_phases(M.load_config(cfgfile)) == ("S",)
        write(cfgfile,"[P]\nenabled=false\n[S]\nenabled=false\n")
        @test_throws ErrorException M.load_config(cfgfile)
        write(joinpath(root,"advanced.toml"),"[phase.S]\nenabled=false\n")
        write(cfgfile,"[advanced]\nfile=\"advanced.toml\"\n")
        @test M.enabled_phases(M.load_config(cfgfile)) == ("P",)
        write(cfgfile,"[advanced]\nfile=\"advanced.toml\"\n[S]\nenabled=true\n")
        @test M.enabled_phases(M.load_config(cfgfile)) == ("P","S")
        # Synthetic SAC files in both orientations. A disabled phase must generate no group,
        # readiness row, trace exclusion or matrix even when its header has a usable pick.
        sac=joinpath(root,"sac")
        for event in ("one","two"), channel in ("HHZ","HHN")
            dir=joinpath(sac,event);mkpath(dir);path=joinpath(dir,"$channel.sac")
            write_synthetic_sac(path)
            open(path,"r+") do io
                seek(io,232);write(io,Float32(channel=="HHZ" ? 0 : 90))
                seek(io,600);write(io,channel)
            end
        end
        for phase in ("P","S")
            disabled=phase=="P" ? "S" : "P"
            write(cfgfile,"[input]\nsac_dir=\"sac\"\n[$disabled]\nenabled=false\n[plots]\nenabled=false\n[output]\ndirectory=\"$phase\"\n")
            out=M.run(cfgfile)
            ready=read(joinpath(out,"phase_readiness.csv"),String)
            @test occursin("\"$phase\"",ready)
            @test !occursin("\"$disabled\"",ready)
            @test !occursin("\"$disabled\"",read(joinpath(out,"preprocessing_issues.csv"),String))
            @test occursin("\"$phase\"",read(joinpath(out,"preprocessing_issues.csv"),String))
        end
    end
end
