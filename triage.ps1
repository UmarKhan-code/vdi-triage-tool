$tickets = Import-Csv "$PSScriptRoot\tickets.csv"
$load = @{ 'Engineer-A' = 0; 'Engineer-B' = 0; 'Engineer-C' = 0 }
$score = @{ High = 3; Medium = 2; Low = 1 }

$results = foreach ($t in $tickets) {
    $users = [int]$t.Users
    $impact = if ($users -ge 10) {3} elseif ($users -ge 3) {2} else {1}
    $total = $impact + $score[$t.Urgency]
    $priority = if ($total -ge 6) {'P1'} elseif ($total -eq 5) {'P2'} elseif ($total -eq 4) {'P3'} else {'P4'}

    $category = switch -Regex ($t.Title) {
        'profile|FSLogix'              {'Profile'; break}
        'sign.?in|log.?in|password|MFA' {'Access'; break}
        'frozen|hung|stuck|session'    {'Session'; break}
        'slow|lag'                     {'Performance'; break}
        'connect|black screen|network' {'Connectivity'; break}
        default                        {'Application'}
    }

    $quick = $users -eq 1 -and $category -in 'Session','Connectivity'

    [pscustomobject]@{
        Id = $t.Id; Priority = $priority; Category = $category
        Platform = $t.Platform; Pool = $t.Pool; Users = $users
        QuickWin = $quick; AssignedTo = ''
    }
}

$results = $results | Sort-Object Priority, Id
foreach ($r in $results) {
    $next = ($load.GetEnumerator() | Sort-Object Value, Name | Select-Object -First 1).Name
    $r.AssignedTo = $next
    $load[$next]++
}

$results | Format-Table -AutoSize
$results | Export-Csv "$PSScriptRoot\triaged.csv" -NoTypeInformation

# Possible major incident: same pool and category, 10+ users in total
$results | Group-Object Pool, Category | ForEach-Object {
    $sum = ($_.Group | Measure-Object Users -Sum).Sum
    if ($sum -ge 10) {
        $first = $_.Group[0]
        "POSSIBLE MAJOR INCIDENT"
        "Impact: $sum users in $($first.Pool), issue type: $($first.Category)"
        "Related tickets: $($_.Group.Id -join ', ')"
        "Action: Investigation started. Next update in 30 minutes."
    }
}