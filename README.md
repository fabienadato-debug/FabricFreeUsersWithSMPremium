# Power BI / Fabric - User License & Personal Workspace Analysis Scripts

This repository contains PowerShell scripts to help identify and audit Power BI Free users and Personal Workspaces connected to Premium/Fabric capacities in your organization.

## 📋 Overview

| Script | Purpose |
|--------|---------|
| `CheckFreeUsers.ps1` | Identifies users with only Power BI Free licenses |
| `CheckPersonnalWS.ps1` | Finds Personal Workspaces with reports connected to Premium/Fabric semantic models |

---

## 🔧 Prerequisites

### Required PowerShell Modules

```powershell
# For CheckFreeUsers.ps1
Install-Module -Name Az -Repository PSGallery -Force

# For CheckPersonnalWS.ps1
Install-Module -Name MicrosoftPowerBIMgmt -Repository PSGallery -Force
```

### Required Permissions

| Script | Required Permissions |
|--------|---------------------|
| `CheckFreeUsers.ps1` | Microsoft Graph API: `User.Read.All`, `Directory.Read.All` |
| `CheckPersonnalWS.ps1` | Power BI Service Admin or Fabric Administrator role |

---

## 📄 Script Details

### 1. CheckFreeUsers.ps1

#### Purpose
Identifies all users in your Azure AD tenant who have **only** the Power BI Free license (`POWER_BI_STANDARD`) without any Pro or Premium licenses.

#### How it works
1. Connects to Azure using `Connect-AzAccount`
2. Retrieves all users from Microsoft Graph API with their assigned licenses
3. Gets the list of subscribed SKUs in the tenant
4. Matches users with their license SKU names
5. Filters users who have `POWER_BI_STANDARD` but **not** `Microsoft_365_E5*` or `POWER_BI_PRO*`
6. Exports results to `FreeUsers.csv`


#### Running the script
```powershell
.\CheckFreeUsers.ps1
```

#### Output
Creates `FreeUsers.csv` with the following columns:
- `Name` - User Principal Name
- `SkuPartNumbers` - Assigned license SKUs
- `test` - Status indicator ("Free")

---

### 2. CheckPersonnalWS.ps1

#### Purpose
Identifies Personal Workspaces that contain reports connected to semantic models (datasets) hosted on **Premium or Fabric capacities**. This helps identify potential licensing compliance issues where Free users might be accessing Premium content through their Personal Workspace.

#### How it works
1. Connects to Power BI Service using `Connect-PowerBIServiceAccount`
2. Retrieves all Personal Workspaces that contain reports
3. Scans each workspace to get detailed artifact information
4. Identifies reports that reference datasets from external workspaces
5. Checks if those external workspaces are on dedicated (Premium/Fabric) capacity
6. Exports results to `PersonalReportsConnectedToPremiumSM.csv`

#### Running the script
```powershell
.\CheckPersonnalWS.ps1
```

#### Output
Creates `PersonalReportsConnectedToPremiumSM.csv` with the following columns:
- `workspaceId` - Personal Workspace ID
- `workspaceName` - Personal Workspace name
- `reportId` - Report ID
- `reportName` - Report name
- `datasetId` - Connected dataset ID
- `datasetWorkspaceId` - Workspace ID where the dataset is hosted
- `datasetWorkspacesOnDedicatedCapacity` - Whether the dataset workspace is on Premium/Fabric capacity
- `emailAddress` - User email address(es)

---

## 📊 Output Files

| File | Description |
|------|-------------|
| `FreeUsers.csv` | List of users with only Power BI Free license |
| `PersonalReportsConnectedToPremiumSM.csv` | Personal Workspace reports connected to Premium/Fabric semantic models |

---

## ⚠️ Important Notes

1. **Authentication**: Both scripts require interactive authentication. Ensure you have the appropriate credentials ready.

2. **Large tenants**: For tenants with many users/workspaces, the scripts may take several minutes to complete due to API pagination.

3. **API Rate Limits**: The scripts include built-in pagination to handle large datasets, but very large tenants may experience throttling.

4. **Permissions**: Ensure you have the necessary admin permissions before running these scripts.

---

## 🔍 Troubleshooting

### Common Issues

| Issue | Solution |
|-------|----------|
| "Connect-AzAccount: The term 'Connect-AzAccount' is not recognized" | Run `Install-Module -Name Az -Force` |
| "Connect-PowerBIServiceAccount: The term is not recognized" | Run `Install-Module -Name MicrosoftPowerBIMgmt -Force` |
| "Insufficient privileges" | Ensure you have Graph API permissions or Power BI Admin role |
| "Token expired" | Re-run the script to refresh authentication |

---

## 📈 Power BI Report for Analysis

A Power BI report is provided to visualize and analyze the results from both scripts.

### Using the Report

1. **Open the report**: Open `FreeUserWithReportsConnectedToPremiumSMAnlalysis.pbix` in Power BI Desktop

2. **Configure the data source path**:
   - Go to **Home** → **Transform data** → **Edit Parameters**
   - Update the `path` parameter with the full folder path where your CSV files are located
   - Example: `C:\Users\YourName\Documents\CAF`
   
   > ⚠️ **Important**: Make sure the path doesn't ends with a backslash (`\`)

3. **Refresh the data**: Click **Refresh** to load the latest data from your CSV files

### What the report provides

- Visual cross-reference between Free users and Personal Workspaces connected to Premium semantic models
- Identification of licensing compliance risks
- Summary dashboards for quick insights

---

## 📝 License

Internal use only - Microsoft Cloud Adoption Framework (CAF) tools.
