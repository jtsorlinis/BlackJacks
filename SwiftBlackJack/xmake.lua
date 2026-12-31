target("SwiftBlackJack")
set_kind("binary")
set_targetdir("./build/bin")

on_build(function (target)
    local sources = os.files(path.join(os.scriptdir(), "src", "*.swift"))
    os.mkdir(target:targetdir())
    local flags = {"-Ounchecked", "-wmo", "-module-name", "SwiftBlackJack",
        "-Xllvm", "-enable-misched=false", "-Xllvm", "-disable-lsr",
        "-Xfrontend", "-disable-force-load-symbols", "-Xlinker", "-dead_strip_dylibs"}
    os.vrunv("swiftc", table.join(flags, {"-o", target:targetfile()}, sources))
end)
