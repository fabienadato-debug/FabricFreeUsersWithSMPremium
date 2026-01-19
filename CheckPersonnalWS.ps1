# install-module MicrosoftPowerBIMgmt
import-module MicrosoftPowerBIMgmt
Connect-PowerBIServiceAccount   # or use aliases: Login-PowerBIServiceAccount, Login-PowerBI

Write-Host "Getting Personal Workspaces with reports..."
$url = "https://api.powerbi.com/v1.0/myorg/admin/groups?%24top=1&%24filter=type%20eq%20%27PersonalGroup%27%20and%20reports%2Fany(t%3A%20true)&%24expand=reports"
$out = Invoke-PowerBIRestMethod -Url $url -Method Get
$PersonalWSCount = ($out | ConvertFrom-Json).'@odata.count'
Write-Host "Number of Personal Workspaces with reports: $PersonalWSCount"

$stepPWS = 5000
$wsNbPWS = $PersonalWSCount
$loopsPWS = $wsNbPWS / $stepPWS
$wspersonal = @()
For($i=0; $i -lt $loopsPWS ; $i++) { 
    $start = $i * $stepPWS
    $end = (($i+1) * $stepPWS - 1)  
    write-Host "Retrieving Personal Workspaces batch $($i+1) of $loopsPWS ..."
    write-Host "From $start to $end"
    $url = "https://api.powerbi.com/v1.0/myorg/admin/groups?%24top=$stepPWS&%24skip=$start&%24filter=type%20eq%20%27PersonalGroup%27%20and%20reports%2Fany(t%3A%20true)&%24expand=reports"
    Write-Host "URL: $url"
    $out = Invoke-PowerBIRestMethod -Url $url -Method Get
    
    $wspersonal += ($out | ConvertFrom-Json).value
}
# $wspersonal

# $wspersonal
function ScanWorkspaces {
    param (
        [array]$workspacesId
    )
    
    $step = 100
    $wsNb = $workspacesId.Count
    $loops = $wsNb / $step

    $wsScan = @()
    For($i=0; $i -lt $loops ; $i++) 
    { 
        $start = $i * $step
        $end = (($i+1) * $step - 1)
      
        $scanbody = @{
            "workspaces" =  $workspacesId[$start..$end]
        }

        $scanbody | ConvertTo-Json

        #Post Scan
        $outScan = Invoke-PowerBIRestMethod -Method Post -Url "https://api.powerbi.com/v1.0/myorg/admin/workspaces/getInfo?getArtifactUsers=True" -Body ($scanbody | ConvertTo-Json)

        $scanID = ($outScan | ConvertFrom-Json).Id
        #Test Scan Status
        $scanStatus = ""
        while ($scanStatus -ne "Succeeded") {
            Start-Sleep -Seconds 1
            $outScanStatus = Invoke-PowerBIRestMethod -Method Get -Url "https://api.powerbi.com/v1.0/myorg/admin/workspaces/scanStatus/$scanID"
            $scanStatus = ($outScanStatus | ConvertFrom-Json).status
            Write-Host "Scan Status: $scanStatus"
        }

        #Get Scan Result
        $outScanResult = Invoke-PowerBIRestMethod -Method Get -Url "https://api.powerbi.com/v1.0/myorg/admin/workspaces/scanResult/$scanID"

        $wsScan += $outScanResult | ConvertFrom-Json
    }
    return $wsScan.workspaces
}

Write-Host "Scanning Personal Workspaces..."
$wsScan = ScanWorkspaces -workspacesId $wspersonal.id

Write-Host "Checking for external datasets in Personal Workspaces..."
$wsWithExternalDatasets = @()
foreach ($ws in $wsScan) {
    foreach ($rp in $ws.reports) {
        if ($rp.datasetWorkspaceId) {
            $dsExternal = @{
                "workspaceId" = $ws.id
                "workspaceName" = $ws.name
                "reportId" = $rp.id
                "reportName" = $rp.name
                "datasetId" = $rp.datasetId
                "datasetWorkspaceId" = $rp.datasetWorkspaceId
                "users" = $ws.users
            }
            $wsWithExternalDatasets += $dsExternal
        }
    }
}

Write-Host "Checking external datasets workspace capacity status..."
$wsScanExternal = ScanWorkspaces -workspacesId ($wsWithExternalDatasets.datasetWorkspaceId | Select-Object -Unique)
# $wsScanExternal | where-object {$_.isOnDedicatedCapacity} | select id, isOnDedicatedCapacity 

$wsInfo = @()

foreach ($ws in $wsWithExternalDatasets) {
    $wsDetail = $wsScanExternal | where-object {$_.id -eq $ws.datasetWorkspaceId}
    $wsInfo += @{
        "workspaceId" = $ws.workspaceId
        "workspaceName" = $ws.workspaceName
        "reportId" = $ws.reportId
        "reportName" = $ws.reportName
        "datasetId" = $ws.datasetId
        "datasetWorkspaceId" = $ws.datasetWorkspaceId
        "datasetWorkspaceIsOnDedicatedCapacity" = $wsDetail.isOnDedicatedCapacity
        "users" = $ws.users
    }
}

$FinalResult = $wsInfo | where-object {$_.datasetWorkspaceIsOnDedicatedCapacity} 

($FinalResult.users.emailAddress) | Select-Object -Unique
 
# Output free users to CSV
Write-Host "Export of personal reports connected to Premium SM to CSV format"
# $FinalResult | Select-Object workspaceId, workspaceName, reportId, reportName, datasetId, datasetWorkspaceId, datasetWorkspaceIsOnDedicatedCapacity,@{Name="emailAddress";Expression={$_.users.emailAddress -join ';'}} | Export-Csv -Path "PersonalReportsConnectedToPremiumSM.csv" -NoTypeInformation -Encoding UTF8  
$FinalResult | Select-Object @{Name="workspaceId";Expression={$_.workspaceId}}, @{Name="workspaceName";Expression={$_.workspaceName}}, @{Name="reportId";Expression={$_.reportId}}, @{Name="reportName";Expression={$_.reportName}}, @{Name="datasetId";Expression={$_.datasetId}}, @{Name="datasetWorkspaceId";Expression={$_.datasetWorkspaceId}}, @{Name="datasetWorkspacesOnDedicatedCapacity";Expression={$_.datasetWorkspaceIsOnDedicatedCapacity}}, @{Name="emailAddress";Expression={$_.users.emailAddress -join ';'}} | Export-Csv -Path "PersonalReportsConnectedToPremiumSM.csv" -NoTypeInformation -Encoding UTF8  
