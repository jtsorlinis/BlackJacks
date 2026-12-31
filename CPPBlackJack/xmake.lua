set_languages("gnuxx23")

target("CPPBlackJack")
set_kind("binary")
add_files("src/*.cpp")
set_targetdir("./build/bin")

set_optimize("fastest")
add_cxxflags("-mcpu=native", "-mllvm -enable-misched=false", "-mllvm -disable-lsr", {force = true})

target("CPPBlackJack-gcc")
set_kind("binary")
set_default(false)
add_files("src/*.cpp")
set_targetdir("./build/bin")
set_toolchains("gcc-16")
add_ldflags("-static-libstdc++", "-Wl,-no_exported_symbols")

set_optimize("fastest")
add_cxxflags("-mcpu=apple-m4+sha3+dotprod+fp16", "-fno-schedule-insns", {force = true})
set_policy("build.optimization.lto", true)
