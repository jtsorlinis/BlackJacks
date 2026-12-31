set_languages("gnu23")

target("CBlackJack")
set_kind("binary")
add_files("src/*.c")
set_targetdir("./build/bin")

set_optimize("fastest")
add_cflags("-mcpu=native", "-mllvm -enable-misched=false", "-mllvm -disable-lsr", {force = true})

target("CBlackJack-gcc")
set_kind("binary")
set_default(false)
add_files("src/*.c")
set_targetdir("./build/bin")
set_toolchains("gcc-16")
set_toolset("ld", "gcc-16")

set_optimize("fastest")
add_cflags("-mcpu=apple-m4+sha3+dotprod+fp16", "-fno-schedule-insns", {force = true})
set_policy("build.optimization.lto", true)
add_ldflags("-fwhole-program")
