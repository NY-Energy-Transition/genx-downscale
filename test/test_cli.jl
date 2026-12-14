# The command line: options parse into the functions' arguments.

@testset "command line" begin
    @test redirect_stdout(() -> G.run_command(["build", "--help"]; testing=true), devnull) == 0
    @test_throws G.ArgParse.ArgParseError G.run_command(["build", "--run", "r"]; testing=true)    # --genx missing
    @test_throws G.ArgParse.ArgParseError G.run_command(["gas", "--genx", "g", "--out", "o", "--method", "newest"];
                                                        testing=true)
    @test G.key_value("G-I=73", v -> parse(Int, v)) == ("G-I" => 73)
    @test throws(() -> G.key_value("G-I", identity), ArgumentError, "KEY=VALUE")
    @test G.year_range("2012-2019") == 2012:2019 && G.year_range("1983") == 1983:1983
    @test throws(() -> G.year_range("2019-2012"), ArgumentError, "comes before")
    @test throws(() -> G.year_range("2012:2019"), ArgumentError, "FIRST-LAST")
    @test_throws G.ArgParse.ArgParseError G.run_command(["neighbors", "--genx", "g", "--run", "r", "--years",
                                                         "2012-2019"]; testing=true)          # --load-dir missing
end
