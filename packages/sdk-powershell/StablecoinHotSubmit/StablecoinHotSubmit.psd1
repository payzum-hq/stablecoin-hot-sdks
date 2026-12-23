@{
    RootModule        = 'StablecoinHotSubmit.psm1'
    ModuleVersion     = '0.1.0'
    GUID              = 'd4a4f4e2-6d5f-4c1a-9b2e-8e7a2f1c3b90'
    Author            = 'stablecoin.hot'
    CompanyName       = 'stablecoin.hot'
    Copyright         = '(c) 2026 stablecoin.hot. MIT License.'
    Description       = 'Submit stablecoin businesses and products to the stablecoin.hot directory using an API token.'
    PowerShellVersion = '7.0'
    FunctionsToExport = @('New-StablecoinHotClient', 'Submit-StablecoinHotListing')
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
    PrivateData       = @{
        PSData = @{
            Tags         = @('stablecoin', 'directory', 'payments', 'submit', 'sdk')
            ProjectUri   = 'https://stablecoin.hot'
            LicenseUri   = 'https://opensource.org/licenses/MIT'
            ReleaseNotes = 'https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot'
        }
    }
}
