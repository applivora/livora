# Cloud Functions

Node.js 22, 2nd generation, `us-central1`. There are three functions, one secret and one scheduled job, to stay within Google's free limits and the limit of 20 CPUs per region. `functions/test/emulator/api.test.js` fails if more are added.

| Function | Called by | Notes |
| :--- | :--- | :--- |
| `api` | The app, through `callServer` in `lib/services/server.dart` | Takes `{name, data}`. The actions are in [API.md](API.md) |
| `handleRazorpayWebhookV2` | Razorpay | Its address is saved in Razorpay, so do not rename it |
| `scheduledMaintenance` | Cloud Scheduler, every 15 minutes | Finds missed payments, ends expired listings, archives old chat messages once a month |

## Adding an action

Write an `async (request) => ...` function that checks who is calling (`requireActiveUser` or `requireAdmin` in `accounts.js`), then add it to `ACTIONS` in `functions/index.js`. Do not export a new function for it.

## Staying free

- **Secrets:** six stored versions are free across all projects of the billing account. All values share `APP_SECRETS`. Change one with `node scripts/set-secret.js staging <NAME>`, deploy the functions, then run `firebase functions:secrets:prune --project <id>`.
- **Scheduled jobs:** three are free per billing account, which is one for each environment.
- **Never set `minInstances`:** it keeps a server running all day.
- **SMS codes** are the one thing charged from low use: ten a day are free.

## Deploying

`node scripts/deploy.js staging functions:api,functions:handleRazorpayWebhookV2,functions:scheduledMaintenance`
