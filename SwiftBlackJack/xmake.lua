add_requires("mimalloc v3.3.2", {configs = {override = true}})

target("SwiftBlackJack")
set_kind("binary")
set_targetdir("./build/bin")
add_packages("mimalloc")

on_build(function (target)
    local mimalloc = path.join(target:pkg("mimalloc"):installdir(), "lib", "libmimalloc.a")
    local sources = os.files(path.join(os.scriptdir(), "src", "*.swift"))
    os.mkdir(target:targetdir())
    os.vrunv("swiftc", table.join({"-O", "-wmo", "-module-name", "SwiftBlackJack", "-o", target:targetfile()}, sources, {"-Xlinker", "-force_load", "-Xlinker", mimalloc}))
end)
