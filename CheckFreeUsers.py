# pip install azure-identity msal requests pandas

import requests
import pandas as pd
from azure.identity import InteractiveBrowserCredential

# Authenticate with Azure AD
print("Connect with your account from SOURCE tenant")
credential = InteractiveBrowserCredential()

# Get access token for Microsoft Graph API
print("Get Token and generate header for SOURCE Graph API...")
token = credential.get_token("https://graph.microsoft.com/.default")

headers = {
    "Authorization": f"Bearer {token.token}",
    "Content-Type": "application/json"
}

users_url = "https://graph.microsoft.com/v1.0/users?$select=UserPrincipalName,id,mail,assignedLicenses"

users_list = []
x = 0
list_iterator = 0

print("Retrieving Users from Graph API ...")

while True:
    response = requests.get(users_url, headers=headers)
    response.raise_for_status()
    users_data = response.json()

    for user in users_data.get("value", []):
        users_list.append({
            "UserPrincipalName": user.get("userPrincipalName"),
            "id": user.get("id"),
            "mail": user.get("mail"),
            "assignedLicenses": user.get("assignedLicenses", [])
        })

    if "@odata.nextLink" in users_data:
        users_url = users_data["@odata.nextLink"]
    else:
        print("All users have been parsed")
        break

    list_iterator += 1

    if list_iterator == 100:
        user_file_name = f"usersAD_{x}.json"
        # WriteFileToBlob logic can be added here if needed
        x += 1
        list_iterator = 0

print("Retrieving Licenses for users ...")
users_sku_list = []

for user in users_list:
    for license in user.get("assignedLicenses", []):
        users_sku_list.append({
            "UserPrincipalName": user["UserPrincipalName"],
            "SkuId": license.get("skuId")
        })

print("Retrieving SKUs from Graph API ...")
sku_list_url = "https://graph.microsoft.com/v1.0/subscribedSkus"
sku_response = requests.get(sku_list_url, headers=headers)
sku_response.raise_for_status()
sku_list = sku_response.json().get("value", [])

print("Matching Users with their SKUs ...")
users_sku_list_name = []

for user_sku in users_sku_list:
    sku_info = next((sku for sku in sku_list if sku.get("skuId") == user_sku["SkuId"]), None)
    if sku_info:
        users_sku_list_name.append({
            "UserPrincipalName": user_sku["UserPrincipalName"],
            "SkuId": user_sku["SkuId"],
            "SkuPartNumber": sku_info.get("skuPartNumber")
        })

print("Identifying Free Users ...")

# Group by UserPrincipalName and aggregate SkuPartNumbers
df = pd.DataFrame(users_sku_list_name)
grouped = df.groupby("UserPrincipalName")["SkuPartNumber"].apply(list).reset_index()
grouped.columns = ["name", "SkuPartNumbers"]


def is_free_user(sku_part_numbers):
    """
    Check if user is a Free user:
    - Has POWER_BI_STANDARD license
    - Does NOT have Microsoft_365_E5* or POWER_BI_PRO* licenses
    """
    has_power_bi_standard = "POWER_BI_STANDARD" in sku_part_numbers
    has_e5_or_pro = any(
        sku.startswith("Microsoft_365_E5") or sku.startswith("POWER_BI_PRO")
        for sku in sku_part_numbers
    )
    return "Free" if has_power_bi_standard and not has_e5_or_pro else "notFree"


grouped["test"] = grouped["SkuPartNumbers"].apply(is_free_user)
free_users = grouped[grouped["test"] == "Free"][["name", "SkuPartNumbers"]]

# Output free users to CSV
print("Export of Free Users to CSV format")
free_users.to_csv("FreeUsers.csv", index=False, encoding="utf-8")

print(f"Found {len(free_users)} free users")
