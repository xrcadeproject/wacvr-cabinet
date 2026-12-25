param(
    [string]$Exe = "touch-late-test.exe",
    [string]$Result = ""
)

$ErrorActionPreference = "Stop"
$failures = [System.Collections.Generic.List[string]]::new()

function Add-Failure([string]$text) {
    $failures.Add($text)
}

$steps = @(
    @{ Name = "A0"; Send = [byte[]](0xA0, 0, 0, 0xA0); Size = 8 },
    @{ Name = "72 30"; Send = [byte[]](0x72, 0, 0, 0x30); Size = 81 },
    @{ Name = "72 31"; Send = [byte[]](0x72, 0, 0, 0x31); Size = 81 },
    @{ Name = "72 33"; Send = [byte[]](0x72, 0, 0, 0x33); Size = 81 },
    @{ Name = "A8"; Send = [byte[]](0xA8, 0, 0, 0xA8); Size = 45 },
    @{ Name = "A2"; Send = [byte[]](0xA2, 0, 0, 0xA2); Size = 3 },
    @{ Name = "94"; Send = [byte[]](0x94, 0, 0, 0x94); Size = 3 },
    @{ Name = "C9"; Send = [byte[]](0xC9, 0, 0, 0, 0, 0, 0, 0, 0, 0); Size = 3 }
)

foreach ($port in @("COM3", "COM4")) {
    $pipe = [System.IO.Pipes.NamedPipeClientStream]::new(".", "xrcade-serial-$Exe-$port", [System.IO.Pipes.PipeDirection]::InOut)
    try {
        $pipe.Connect(5000)
    }
    catch {
        Add-Failure "$port`: no pipe within 5 s"
        $pipe.Dispose()
        continue
    }

    try {
        foreach ($step in $steps) {
            $pipe.Write($step.Send, 0, $step.Send.Length)
            $pipe.Flush()

            $got = [System.Collections.Generic.List[byte]]::new()
            $deadline = [DateTime]::UtcNow.AddMilliseconds(100)
            while ($got.Count -lt $step.Size) {
                $remaining = [int](($deadline - [DateTime]::UtcNow).TotalMilliseconds)
                if ($remaining -le 0) { break }
                $want = $step.Size - $got.Count
                $buffer = [byte[]]::new($want)
                $pending = $pipe.ReadAsync($buffer, 0, $want)
                if (-not $pending.Wait($remaining)) { break }
                $read = $pending.GetAwaiter().GetResult()
                if ($read -le 0) { break }
                for ($i = 0; $i -lt $read; $i++) { $got.Add($buffer[$i]) }
            }

            if ($got.Count -ne $step.Size) {
                Add-Failure "$port $($step.Name): $($got.Count) of $($step.Size) bytes within 100 ms"
                break
            }

            $sum = 0
            for ($i = 0; $i -lt $got.Count - 1; $i++) { $sum = $sum -bxor $got[$i] }
            if (($sum -band 0x7F) -ne $got[$got.Count - 1]) {
                Add-Failure "$port $($step.Name): checksum"
                break
            }
        }
    }
    catch {
        Add-Failure "$port`: $($_.Exception.Message)"
    }
    $pipe.Dispose()
}

$text = if ($failures.Count -eq 0) { "OK`n" } else { "FAIL`n" + ($failures -join "`n") + "`n" }
if ($Result.Length -gt 0) {
    [System.IO.File]::WriteAllText($Result, $text, [System.Text.UTF8Encoding]::new($false))
}
Write-Output $text
if ($failures.Count -gt 0) { exit 1 }
