// Less Money's staging backend, in one
// resource group: a Flex Consumption
// Function app (fake data and Plaid
// Sandbox), its storage, logs and Key
// Vault, the identity GitHub deploys
// with, and a monthly budget alert.
// setup.sh deploys it from Cloud Shell;
// docs/BACKEND.md explains it.

@description('Hex SHA-256 of the app token.')
param tokenHash string

@description('Who gets budget alerts.')
param alertEmail string

@description('Monthly budget, in the billing currency.')
param budget int = 5

@description('False once the budget exists.')
param createBudget bool = true

@description('First day of this month.')
param budgetStart string = utcNow('yyyy-MM-01')

param location string = resourceGroup().location

@description('Object ID of who runs setup.sh: may set the Plaid keys in Key Vault.')
param adminId string

// The Plaid setup page (site/link.html)
// on GitHub Pages: the one origin the
// app answers CORS for, and where Plaid
// returns after a bank's own sign-in.
// Register linkRedirect in Plaid's
// dashboard (Allowed redirect URIs).
@description('Origin of the Plaid setup page.')
param linkOrigin string = 'https://gastly92.github.io'
@description('The setup page: where Plaid returns after an OAuth sign-in.')
param linkRedirect string = '${linkOrigin}/less-money/link.html'

// GitHub's OIDC subject names the repo by
// owner and repo name with their fixed
// IDs, so a renamed or re-created repo
// of the same name can't deploy.
@description('GitHub repo (owner@id/name@id) and environment that may deploy.')
param repo string = 'Gastly92@262681076/less-money@1491552998'
param githubEnv string = 'staging'

var suffix = uniqueString(resourceGroup().id)
var appName = 'func-lessmoney-${suffix}'
var container = 'app-package'

// Built-in role IDs.
var roles = {
  blobOwner: 'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
  secretsOfficer: 'b86a8fe4-44ce-4948-aee5-eccb2c155cd7'
  metricsPublisher: '3913510d-42f4-4e42-8a64-420c390055eb'
  websiteContributor: 'de139f84-1756-47ae-9be6-808fbbe84772'
}

// Logs: 30 days kept. The 0.1 GB daily
// cap is a brake, not a ceiling: Azure
// stops ingesting late and bills what
// overshoots, and it doesn't limit
// executions or storage transactions.
resource logs 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-lessmoney-${suffix}'
  location: location
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
    workspaceCapping: { dailyQuotaGb: json('0.1') }
  }
}

// Only Entra-authenticated telemetry: the
// app's identity, not a key.
resource insights 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-lessmoney-${suffix}'
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logs.id
    DisableLocalAuth: true
  }
}

// The Functions host's storage and the
// deployment packages. No account keys:
// only Entra identities get in.
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'stlessmoney${take(suffix, 11)}'
  location: location
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: {
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storage
  name: 'default'
}

resource packages 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobs
  name: container
}

// Plaid's Sandbox keys (plaid.sh) and each
// linked Item's access token, which only
// the app reads. Access by Entra role
// only (no access policies); deleted
// secrets are kept 7 days, then purged.
// Billed per operation: cents a month.
resource vault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: 'kv-lessmoney-${take(suffix, 10)}'
  location: location
  properties: {
    tenantId: tenant().tenantId
    sku: { family: 'A', name: 'standard' }
    enableRbacAuthorization: true
    softDeleteRetentionInDays: 7
    publicNetworkAccess: 'Enabled'
  }
}

resource plan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: 'plan-lessmoney-${suffix}'
  location: location
  kind: 'functionapp'
  sku: { name: 'FC1', tier: 'FlexConsumption' }
  properties: { reserved: true }
}

// One instance at most and none kept
// running (no always-ready), on the
// smallest size: it costs nothing while
// idle, and abuse can't scale it out.
// That instance takes up to 16 requests
// at once. Python apps default to one,
// and one at a time on one instance left
// a request soon after another waiting
// about a minute (docs/STATUS.md). More
// at once costs nothing: same instance.
resource app 'Microsoft.Web/sites@2024-04-01' = {
  name: appName
  location: location
  kind: 'functionapp,linux'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      // No platform CORS. A new app allows
      // the Azure portal's origin, and then
      // the host answers every preflight
      // itself (204, no CORS headers for
      // any other origin) before the code
      // runs. The code answers for the
      // setup page alone (LINK_ORIGIN).
      cors: { allowedOrigins: [] }
      appSettings: [
        {
          name: 'AzureWebJobsStorage__accountName'
          value: storage.name
        }
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: insights.properties.ConnectionString
        }
        {
          name: 'APPLICATIONINSIGHTS_AUTHENTICATION_STRING'
          value: 'Authorization=AAD'
        }
        {
          name: 'TOKEN_SHA256'
          value: tokenHash
        }
        {
          name: 'KEY_VAULT_URL'
          value: vault.properties.vaultUri
        }
        {
          name: 'LINK_ORIGIN'
          value: linkOrigin
        }
        {
          name: 'LINK_REDIRECT'
          value: linkRedirect
        }
      ]
    }
    functionAppConfig: {
      deployment: {
        storage: {
          type: 'blobContainer'
          value: '${storage.properties.primaryEndpoints.blob}${packages.name}'
          authentication: {
            type: 'SystemAssignedIdentity'
          }
        }
      }
      scaleAndConcurrency: {
        maximumInstanceCount: 1
        instanceMemoryMB: 512
        triggers: {
          http: { perInstanceConcurrency: 16 }
        }
      }
      runtime: { name: 'python', version: '3.13' }
    }
  }
}

// What the app's own identity may do: run
// on its storage, send telemetry, and
// read and write its Key Vault's secrets.
resource appBlobs 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, app.id, roles.blobOwner)
  scope: storage
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      roles.blobOwner)
    principalId: app.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource appTelemetry 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(insights.id, app.id, roles.metricsPublisher)
  scope: insights
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      roles.metricsPublisher)
    principalId: app.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource appSecrets 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(vault.id, app.id, roles.secretsOfficer)
  scope: vault
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      roles.secretsOfficer)
    principalId: app.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// The maintainer sets the Plaid keys
// (plaid.sh). Nothing else gets in.
resource adminSecrets 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(vault.id, adminId, roles.secretsOfficer)
  scope: vault
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      roles.secretsOfficer)
    principalId: adminId
    principalType: 'User'
  }
}

// GitHub deploys as this identity, with a
// short-lived OIDC token that only the
// repo's staging environment can get, and
// may change only this one app.
resource deployer 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-lessmoney-deploy'
  location: location
}

resource github 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  parent: deployer
  name: 'github-${githubEnv}'
  properties: {
    issuer: 'https://token.actions.githubusercontent.com'
    subject: 'repo:${repo}:environment:${githubEnv}'
    audiences: ['api://AzureADTokenExchange']
  }
}

resource deployerApp 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(app.id, deployer.id, roles.websiteContributor)
  scope: app
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      roles.websiteContributor)
    principalId: deployer.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// An alert, not a cap: Azure emails when
// the month's cost passes 80% of the
// budget, or is forecast to pass it.
resource alert 'Microsoft.Consumption/budgets@2023-05-01' = if (createBudget) {
  name: 'lessmoney-monthly'
  properties: {
    category: 'Cost'
    amount: budget
    timeGrain: 'Monthly'
    timePeriod: { startDate: budgetStart }
    notifications: {
      actual80: {
        enabled: true
        operator: 'GreaterThan'
        threshold: 80
        thresholdType: 'Actual'
        contactEmails: [alertEmail]
      }
      forecast100: {
        enabled: true
        operator: 'GreaterThan'
        threshold: 100
        thresholdType: 'Forecasted'
        contactEmails: [alertEmail]
      }
    }
  }
}

output appName string = app.name
output url string = 'https://${app.properties.defaultHostName}'
output workspace string = logs.name
output vault string = vault.name
// GitHub's AZURE_STAGING variable: the
// deploy identity's client ID, its tenant
// and subscription, and the app.
output github object = {
  client: deployer.properties.clientId
  tenant: tenant().tenantId
  sub: subscription().subscriptionId
  app: app.name
  url: 'https://${app.properties.defaultHostName}'
}
