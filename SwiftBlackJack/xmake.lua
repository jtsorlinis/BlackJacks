target("SwiftBlackJack")
set_kind("binary")
set_targetdir("./build/bin")

on_build(function (target)
    local sources = os.files(path.join(os.scriptdir(), "src", "*.swift"))
    os.mkdir(target:targetdir())
    os.vrunv("swiftc", table.join({"-O", "-wmo", "-module-name", "SwiftBlackJack", "-o", target:targetfile()}, sources))
end)
