# The command line: options parse into the functions' arguments.

@testset "command line" begin
    @test redirect_stdout(() -> G.run_command(["build", "--help"]; testing=true), devnull) == 0
    @test_throws G.ArgParse.ArgParseError G.run_command(["build", "--run", "r"]; testing=true)    # --genx missing
    @test_throws G.ArgParse.ArgParseError G.run_command(["gas", "--genx", "g", "--out", "o", "--method", "newest"];
                                                        testing=true)
    @test G.key_value("G-I=73", v -> parse(Int, v)) == ("G-I" => 73)
    @test throws(() -> G.key_value("G-I", identity), ArgumentError, "KEY=VALUE")
end
