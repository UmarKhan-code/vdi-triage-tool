$tickets = Import-Csv "$PSScriptRoot\tickets.csv"
$engineers = Import-Csv "$PSScriptRoot\engineers.csv"
$score = @{ High = 3; Medium = 2; Low = 1 }

$rules = [ordered]@{
    Profile      = 'profile', 'FSLogix'
    Access       = 'sign.?in', 'log.?in', 'password', 'MFA', 'locked'
    Session      = 'frozen', 'hung', 'stuck', 'session'
    Performance  = 'slow', '\blag'
    Connectivity = 'connect', 'black screen', 'network'
    Application  = 'outlook', 'teams', 'crash'
}

$results = foreach ($t in $tickets) {
    $users = [int]$t.Users
    $impact = if ($users -ge 10) {3} elseif ($users -ge 3) {2} else {1}
    $total = $impact + $score[$t.Urgency]
    $priority = if ($total -ge 6) {'P1'} elseif ($total -eq 5) {'P2'} elseif ($total -eq 4) {'P3'} else {'P4'}

    # Count keyword matches for each category
    $hits = @(foreach ($name in $rules.Keys) {
        $count = @($rules[$name] | Where-Object { $t.Title -match $_ }).Count
        if ($count -gt 0) { [pscustomobject]@{ Name = $name; Count = $count } }
    })

    $category = 'Unclassified'
    $review = $true
    if ($hits.Count -gt 0) {
        $max = ($hits | Measure-Object Count -Maximum).Maximum
        $best = @($hits | Where-Object { $_.Count -eq $max })
        $category = $best[0].Name
        $review = $best.Count -gt 1
    }

    [pscustomobject]@{
        Id = $t.Id; Priority = $priority; Category = $category
        Platform = $t.Platform; Pool = $t.Pool; Users = $users
        Opened = [datetime]$t.Opened; Review = $review
        QuickWin = ($users -eq 1 -and $category -in 'Session','Connectivity')
        AssignedTo = ''
    }
}

# Assign by platform skill, then lowest workload
$results = $results | Sort-Object Priority, Id
foreach ($r in $results) {
    $eligible = @($engineers | Where-Object { ($_.Skills -split ';') -contains $r.Platform })
    if ($eligible.Count -eq 0) { $eligible = $engineers; $r.Review = $true }
    $pick = $eligible | Sort-Object { [int]$_.OpenTickets }, Name | Select-Object -First 1
    $r.AssignedTo = $pick.Name
    $pick.OpenTickets = [int]$pick.OpenTickets + 1
}

$results | Format-Table Id, Priority, Category, Users, QuickWin, Review, AssignedTo -AutoSize
$results | Export-Csv "$PSScriptRoot\triaged.csv" -NoTypeInformation

# Possible major incident: 10+ users, same pool and category, within 30 minutes
foreach ($g in ($results | Group-Object Pool, Category)) {
    foreach ($start in ($g.Group | Sort-Object Opened)) {
        $end = $start.Opened.AddMinutes(30)
        $window = @($g.Group | Where-Object { $_.Opened -ge $start.Opened -and $_.Opened -le $end })
        $sum = ($window | Measure-Object Users -Sum).Sum
        if ($sum -ge 10) {
            "POSSIBLE MAJOR INCIDENT"
            "Impact: $sum users in $($start.Pool), issue type: $($start.Category)"
            "Related tickets: $($window.Id -join ', ')"
            "Action: Investigation started. Next update in 30 minutes."
            break
        }
    }
}