# CSharpBlackJack

Run with .NET 11 from this directory.

```sh
dotnet run -c Release -- 1000000 42
```

For Native AOT on Apple silicon, run the following commands.

```sh
dotnet publish -c Release -r osx-arm64
./bin/Release/net11.0/osx-arm64/publish/CSharpBlackJack 1000000 42
```

The round count and seed are optional. See the [benchmark README](../README.md).
