param(
    [int]$Port = 18181,
    [string]$Java = 'java'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Net.Http
$projectRoot = $PSScriptRoot
$jarPath = Join-Path $projectRoot 'target/habit-tracker-1.0.0.jar'
if (-not (Test-Path -LiteralPath $jarPath)) {
    throw 'Сначала соберите JAR: mvn package'
}
$runId = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
$runDirectory = Join-Path $projectRoot "verification/runs/$runId"
New-Item -ItemType Directory -Path $runDirectory -Force | Out-Null
$databasePath = (Join-Path $runDirectory 'habit-tracker').Replace('\', '/')
$baseUrl = "http://127.0.0.1:$Port"
$client = [System.Net.Http.HttpClient]::new()
$client.Timeout = [TimeSpan]::FromSeconds(10)
$checks = [System.Collections.Generic.List[object]]::new()
$applicationProcess = $null
$launchCount = 0
$verificationError = $null
$startedAt = (Get-Date).ToString('o')
$utf8 = [System.Text.UTF8Encoding]::new($false)

function Invoke-Api([string]$Method, [string]$Path, [string]$Body = $null) {
    $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::new($Method), "$baseUrl$Path")
    try {
        if ($PSBoundParameters.ContainsKey('Body')) {
            $request.Content = [System.Net.Http.StringContent]::new($Body, [System.Text.Encoding]::UTF8, 'application/json')
        }
        $response = $client.SendAsync($request).GetAwaiter().GetResult()
        try {
            return @{
                method = $Method
                path = $Path
                status = [int]$response.StatusCode
                body = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
            }
        } finally {
            $response.Dispose()
        }
    } finally {
        $request.Dispose()
    }
}

function Add-Check([string]$Name, $Response, [int]$ExpectedStatus, [bool]$ContentMatches = $true) {
    $passed = $Response.status -eq $ExpectedStatus -and $ContentMatches
    $checks.Add([ordered]@{
        name = $Name
        method = $Response.method
        path = $Response.path
        expectedStatus = $ExpectedStatus
        actualStatus = $Response.status
        responseBody = $Response.body
        passed = $passed
    })
    if (-not $passed) {
        throw "Проверка не пройдена: $Name; HTTP $($Response.status); $($Response.body)"
    }
}

function Start-Application {
    $script:launchCount++
    $arguments = @(
        '-jar', ('"' + $jarPath + '"'),
        "--server.port=$Port",
        ('"--spring.datasource.url=jdbc:h2:file:' + $databasePath + ';WRITE_DELAY=0"')
    )
    $script:applicationProcess = Start-Process -FilePath $Java -ArgumentList $arguments -WorkingDirectory $projectRoot `
        -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $runDirectory "application-$launchCount.log") `
        -RedirectStandardError (Join-Path $runDirectory "application-$launchCount.err.log")
    $deadline = (Get-Date).AddSeconds(90)
    while ((Get-Date) -lt $deadline) {
        if ($script:applicationProcess.HasExited) {
            throw "Приложение завершилось при запуске. См. verification/runs/$runId/application-$launchCount.log"
        }
        try {
            $probe = Invoke-Api 'GET' '/api/habits'
            if ($probe.status -eq 200) { return }
        } catch { }
        Start-Sleep -Milliseconds 500
    }
    throw 'Приложение не ответило за 90 секунд'
}

function Stop-Application {
    if ($null -ne $script:applicationProcess -and -not $script:applicationProcess.HasExited) {
        Stop-Process -Id $script:applicationProcess.Id
        $script:applicationProcess.WaitForExit()
    }
}

try {
    $connection = [System.Net.Sockets.TcpClient]::new()
    try {
        $connectTask = $connection.ConnectAsync('127.0.0.1', $Port)
        if ($connectTask.Wait(500) -and $connection.Connected) {
            throw "Порт $Port уже занят. Укажите другой -Port"
        }
    } catch [System.AggregateException] {
        # Отказ соединения означает, что выбранный тестовый порт свободен.
    } finally {
        $connection.Dispose()
    }

    Start-Application
    $response = Invoke-Api 'GET' '/api/habits'
    Add-Check 'Пустая новая база' $response 200 ($response.body -eq '[]')

    $response = Invoke-Api 'POST' '/api/habits' '{"name":"  Читать книгу  "}'
    $createdHabit = $response.body | ConvertFrom-Json
    $habitId = $createdHabit.id
    Add-Check 'Создание и удаление пробелов по краям' $response 201 ($createdHabit.name -eq 'Читать книгу' -and $habitId -gt 0)

    $response = Invoke-Api 'GET' '/api/habits'
    $habits = @($response.body | ConvertFrom-Json)
    Add-Check 'Получение списка привычек' $response 200 ($habits.Count -eq 1 -and $habits[0].id -eq $habitId)

    $response = Invoke-Api 'PUT' "/api/habits/$habitId" '{"name":"Читать 20 минут"}'
    $renamedHabit = $response.body | ConvertFrom-Json
    Add-Check 'Изменение названия' $response 200 ($renamedHabit.id -eq $habitId -and $renamedHabit.name -eq 'Читать 20 минут')

    $response = Invoke-Api 'PUT' "/api/habits/$habitId/completions/2026-12-04"
    Add-Check 'Новая отметка выполнения' $response 201
    $response = Invoke-Api 'PUT' "/api/habits/$habitId/completions/2026-12-03"
    Add-Check 'Добавление более ранней даты' $response 201

    $response = Invoke-Api 'GET' "/api/habits/$habitId/completions"
    Add-Check 'История упорядочена по возрастанию дат' $response 200 ($response.body -eq '["2026-12-03","2026-12-04"]')

    $response = Invoke-Api 'PUT' "/api/habits/$habitId/completions/2026-12-04"
    Add-Check 'Повторная отметка возвращает 200' $response 200
    $response = Invoke-Api 'GET' "/api/habits/$habitId/completions"
    Add-Check 'Повторная отметка не создала дубликат' $response 200 ($response.body -eq '["2026-12-03","2026-12-04"]')

    $response = Invoke-Api 'POST' '/api/habits' '{"name":"   "}'
    Add-Check 'Пустое название отклонено' $response 400
    $response = Invoke-Api 'POST' '/api/habits' '{}'
    Add-Check 'Отсутствующее название отклонено' $response 400
    $response = Invoke-Api 'POST' '/api/habits' ('{"name":"' + ('a' * 201) + '"}')
    Add-Check 'Название длиннее 200 символов отклонено' $response 400
    $response = Invoke-Api 'POST' '/api/habits' '{broken'
    Add-Check 'Поврежденный JSON отклонен' $response 400
    $response = Invoke-Api 'PUT' "/api/habits/$habitId/completions/2026-02-30"
    Add-Check 'Несуществующая календарная дата отклонена' $response 400
    $response = Invoke-Api 'GET' '/api/habits/999999/completions'
    Add-Check 'Отсутствующая привычка возвращает 404' $response 404
    $response = Invoke-Api 'GET' '/api/habits'
    Add-Check 'После ошибок приложение продолжает отвечать' $response 200

    Stop-Application
    Start-Application
    $response = Invoke-Api 'GET' '/api/habits'
    $savedHabits = @($response.body | ConvertFrom-Json)
    Add-Check 'Название и идентификатор сохранены после перезапуска JAR' $response 200 `
        ($savedHabits.Count -eq 1 -and $savedHabits[0].id -eq $habitId -and $savedHabits[0].name -eq 'Читать 20 минут')
    $response = Invoke-Api 'GET' "/api/habits/$habitId/completions"
    Add-Check 'История сохранена после перезапуска JAR' $response 200 ($response.body -eq '["2026-12-03","2026-12-04"]')
} catch {
    $verificationError = $_.Exception.Message
} finally {
    Stop-Application
    $client.Dispose()
    $result = [ordered]@{
        startedAt = $startedAt
        finishedAt = (Get-Date).ToString('o')
        command = "powershell -NoProfile -File .\verify.ps1 -Port $Port"
        launchCommand = "java -jar target/habit-tracker-1.0.0.jar --server.port=$Port --spring.datasource.url=jdbc:h2:file:<isolated-run>/habit-tracker;WRITE_DELAY=0"
        jarSha256 = (Get-FileHash -LiteralPath $jarPath -Algorithm SHA256).Hash
        java = (& $Java --version | Out-String).Trim()
        springBoot = '4.1.3'
        targetJavaRelease = 17
        launches = $launchCount
        runDirectory = $runDirectory
        checks = $checks
        passed = ($null -eq $verificationError -and $checks.Count -gt 0)
        error = $verificationError
    }
    $json = $result | ConvertTo-Json -Depth 8
    [System.IO.File]::WriteAllText((Join-Path $runDirectory 'results.json'), $json, $utf8)
    [System.IO.File]::WriteAllText((Join-Path $projectRoot 'verification-results.json'), $json, $utf8)
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add('# Результаты проверки исполняемого JAR')
    $lines.Add('')
    $lines.Add("Дата: $($result.finishedAt). Запусков JAR: $launchCount. Spring Boot: 4.1.3. Компиляция: Java 17; фактическая среда ниже.")
    $lines.Add('')
    $lines.Add('```text')
    $lines.Add($result.java)
    $lines.Add('```')
    $lines.Add('')
    $lines.Add('| Проверка | Ожидалось HTTP | Получено HTTP | Результат |')
    $lines.Add('|---|---:|---:|---|')
    foreach ($check in $checks) {
        $status = if ($check.passed) { 'Пройдено' } else { 'Ошибка' }
        $lines.Add("| $($check.name) | $($check.expectedStatus) | $($check.actualStatus) | $status |")
    }
    $lines.Add('')
    $lines.Add("SHA-256 JAR: $($result.jarSha256)")
    $lines.Add('')
    $lines.Add('Каждый запуск использует отдельную файловую базу. Пользовательский каталог data не изменяется. Между двумя запусками процесс остановлен средствами Windows; затем тот же JAR открыл ту же тестовую базу.')
    if ($verificationError) { $lines.Add("Ошибка: $verificationError") }
    [System.IO.File]::WriteAllLines((Join-Path $projectRoot 'verification-results.md'), $lines, $utf8)
}
if ($verificationError) { throw $verificationError }
Write-Output "Пройдено проверок: $($checks.Count). Результаты: verification-results.json"
