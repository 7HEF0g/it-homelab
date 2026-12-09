<#
.SYNOPSIS
    Creates Active Directory users from a CSV file (lab.local).

.DESCRIPTION
    Reads users from a CSV and runs New-ADUser for each row.
    Expected columns: Firstname, Lastname, SamAccountName, UserPrincipalName,
    Department, Title, Password.
    Copy scripts/users.sample.csv to the path below and edit it. Do not commit
    the real users.csv.

.EXAMPLE
    .\create-users-from-csv.ps1 -CsvPath "C:\Scripts\users.csv"
#>
param(
    [string]$CsvPath = "C:\Scripts\users.csv",
    [string]$OuPath  = "OU=LabUsers,DC=lab,DC=local"
)

Import-Module ActiveDirectory

$Users = Import-Csv -Path $CsvPath

foreach ($User in $Users) {
    if (Get-ADUser -Filter "SamAccountName -eq '$($User.SamAccountName)'") {
        Write-Warning "User $($User.SamAccountName) already exists. Skipping..."
        continue
    }

    $SecurePassword = ConvertTo-SecureString $User.Password -AsPlainText -Force

    $UserParams = @{
        Name                  = "$($User.Firstname) $($User.Lastname)"
        GivenName             = $User.Firstname
        Surname               = $User.Lastname
        SamAccountName        = $User.SamAccountName
        UserPrincipalName     = $User.UserPrincipalName
        Department            = $User.Department
        Title                 = $User.Title
        AccountPassword       = $SecurePassword
        Enabled               = $true
        ChangePasswordAtLogon = $true
        Path                  = $OuPath
    }

    try {
        New-ADUser @UserParams
        Write-Host "Successfully created user: $($User.SamAccountName)" -ForegroundColor Green
    }
    catch {
        Write-Error "Failed to create user $($User.SamAccountName): $_"
    }
}
