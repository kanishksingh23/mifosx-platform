/**
 * Copyright since 2025 Mifos Initiative
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at http://mozilla.org/MPL/2.0/.
 */

(function (window) {
  window['env'] = window['env'] || {};

  // BackEnd Environment variables
  window["env"]["fineractApiUrls"] = 'http://localhost:8080';
  window["env"]["fineractApiUrl"]  = 'http://localhost:8080';

  window['env']['apiProvider'] = '/fineract-provider/api';

  window['env']['apiVersion'] = '/v1';

  window['env']['apiActuator'] = '';

  window['env']['fineractPlatformTenantId'] = 'default';

  window['env']['fineractPlatformTenantIds'] = 'default';

  window['env']['tenantLogoUrl'] = '';

  // Language Environment variables
  window["env"]["defaultLanguage"] = 'en-US';
  
  window["env"]["supportedLanguages"] = 'cs-CS,de-DE,en-US,es-MX,fr-FR,it-IT,ko-KO,li-LI,lv-LV,ne-NE,pt-PT,sw-SW';

  window['env']['preloadClients'] = 'true';

  // Char delimiter to Export CSV options: ',' ';' '|' ' '
  window['env']['defaultCharDelimiter'] = ',';

  // Display or not the Server Selector
  window['env']['allowServerSwitch'] = '';

  // Display or not the BackEnd Info
  window['env']['displayBackEndInfo'] = '';

  // Display or not the Tenant Selector
  window['env']['displayTenantSelector'] = '';

  // Documentation base URL for in-app help links
  window['env']['documentationBaseUrl'] = '';

  // Time in seconds for Notifications, default 60 seconds
  window['env']['waitTimeForNotifications'] = '';

  // Time in seconds for COB Catch-Up, default 30 seconds
  window['env']['waitTimeForCOBCatchUp'] = '';

  // Time in milliseconds for Session idle timeout, default 300000 seconds
  window['env']['sessionIdleTimeout'] = '';

  // OAuth Server Enabled
  window['env']['oauthServerEnabled'] = '';

  // OAuth Server URL
  window['env']['oauthServerUrl'] = '';

  // OAuth Client Id
  window['env']['oauthAppId'] = '';

  // Min Password length
  window['env']['minPasswordLength'] = '';

  // Enable or Disable HTTP Cache
  window['env']['httpCacheEnabled'] = '';

  // Hide client data (mask names)
  window['env']['complianceHideClientData'] = 'true';

  window['env']['mifosInterbankTransfersApiUrl'] = '';
  window['env']['mifosInterbankTransfersApiProvider'] = '';
  window['env']['mifosInterbankTransfersApiVersion'] = '';
  window['env']['mifosInterbankTransfersEnabled'] = '';

  // OIDC Plugin Environment variables
  window['env']['oidcServerEnabled'] = '';
  window['env']['oidcBaseUrl'] = '';
  window['env']['oidcClientId'] = '';
  window['env']['oidcApiUrl'] = '';
  window['env']['oidcFrontUrl'] = '';
})(this);
