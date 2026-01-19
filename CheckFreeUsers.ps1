# Install-Module -Name Az -Repository PSGallery -Force 
Import-Module Az.Accounts 
# $TenantIdSource = "056461d8-f0e2-4150-8cda-2ed11bc018b4"
Write-Host "Connect With your account from SOURCE tenant"
Connect-AzAccount #-Tenant $TenantIdSource
Start-Sleep -Seconds 2

Write-Host "Get Token and generate header for SOURCE Graph API..."
$AccTokenSourceGraph = Get-AzAccessToken -ResourceUrl "https://graph.microsoft.com"

# convert from secure string to string
$Token = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto([System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($AccTokenSourceGraph.Token))


$ReqHeaders = @{
Authorization = "Bearer $($Token)"
"ContentType" = "application\json"
}

$usersUrl = "https://graph.microsoft.com/v1.0/users?&`$select=UserPrincipalName,id,mail,assignedLicenses"

$userslist = @()
$i = 1 
$x = 0 
$Listiterator = 0 

Write-Host "Retrieving Users from Graph API ..." 

$booloo = 1

while($booloo -eq 1){

    $usersData = Invoke-RestMethod -Headers $ReqHeaders -Uri $usersUrl -Method Get

    $userslist += $usersData.value | Select-Object UserPrincipalName, id, mail, assignedLicenses

    if($usersData.'@odata.nextLink'){
        $usersUrl = $usersData.'@odata.nextLink'
    } else {
        "All users have been parsed"
        $booloo = 0 
    }
    $Listiterator = $Listiterator + 1 

    if(($Listiterator -eq 100) -or ($booloo -eq 0) ){

        $userFileName = "usersAD_{0}.json" -f $x

        # WriteFileToBlob -obj $userslist -filename $userFileName -type "json"

        # $userslist = @()
        $x = $x + 1 
        $Listiterator = 0 
    }
}

Write-Host "Retrieving Licenses for users ..."
$usersSkulist = @()
# $userslist | select UserPrincipalName, assignedLicenses 
foreach ($user in $userslist) {
    # Write-Host "UserPrincipalName: $($user.UserPrincipalName)"
    foreach ($license in $user.assignedLicenses) {
        # Write-Host "  Assigned License SKU ID: $($license.skuId)"
        $usersSkulist += [PSCustomObject]@{
            UserPrincipalName = $user.UserPrincipalName
            SkuId = $license.skuId
        }
    }   
}

Write-Host "Retrieving SKUs from Graph API ..."

$skuListUrl = "https://graph.microsoft.com/v1.0/subscribedSkus"
$outsku = Invoke-RestMethod -Headers $ReqHeaders -Uri $skuListUrl -Method Get
$skulist = $outsku.value

Write-Host "Matching Users with their SKUs ..."
$usersSkulistName = @()
foreach ($userSku in $usersSkulist) {
    $skuInfo = $skulist | Where-Object { $_.skuId -eq $userSku.SkuId }
    if ($skuInfo) {
        $usersSkulistName += [PSCustomObject]@{
            UserPrincipalName = $userSku.UserPrincipalName
            SkuId = $userSku.SkuId
            SkuPartNumber = $skuInfo.skuPartNumber
        }
    }
}

Write-Host "Identifying Free Users ..."
$freeUsers = $usersSkulistName | Select-Object UserPrincipalName, SkuPartNumber | Group-Object -Property UserPrincipalName | Select-Object name, @{Name="SkuPartNumbers";Expression={$_.Group.SkuPartNumber}} | Select-Object name, SkuPartNumbers, @{Name="test";Expression={if($_.SkuPartNumbers -contains "POWER_BI_STANDARD" -and -not ($_.SkuPartNumbers -like   "Microsoft_365_E5*" -or $_.SkuPartNumbers -like "POWER_BI_PRO*") ){"Free"} else {"notFree"}}} | where-object {$_.test -eq "Free"}

# Output free users to CSV
Write-Host "Export of Free Users to CSV format"
$freeUsers | Export-Csv -Path "FreeUsers.csv" -NoTypeInformation -Encoding UTF8  