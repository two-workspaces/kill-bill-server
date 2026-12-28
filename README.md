# Deploy and Host Kill Bill on Railway

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/kill-bill-server?referralCode=sLjDXb&utm_medium=integration&utm_source=button&utm_campaign=kill-bill-server)

[Kill Bill](https://github.com/killbill/killbill) is an open-source platform for subscription billing and payments. Your app creates accounts and subscriptions over its API, and Kill Bill makes the invoices, follows trials and renewals, and takes the payments. This template runs the official images of Kill Bill 0.24.22 and Kaui 4.0.36, its admin site, with their own MariaDB.

## About Hosting Kill Bill

- **No default logins.** The usual `admin` / `password` doesn't work here. There is one user, `admin`, with a generated password, and nobody can sign up.
- **Ready to use.** The tables are loaded and a first tenant exists, with a generated key and secret. Kaui opens straight into it.
- **The API is private.** Kaui has a public address. Kill Bill and MariaDB can be reached only inside the project until you decide otherwise.
- **Payment plugins with one variable.** Stripe, Adyen, Braintree and GoCardless are in the image. Name the ones you want and they are set up with their tables.
- **Settings for real use.** Kill Bill's image starts as a test server, with a clock that can be moved and open debugging ports. Here test mode is off and those ports are closed.
- **A clear page instead of a crash loop.** If a variable is wrong, a volume is missing or the database doesn't answer, Kaui's address says what to fix.

## Common Use Cases

- Monthly and yearly plans with trials for a SaaS product
- Invoices, credits and refunds for customers who pay by card or bank transfer
- One billing service behind several products, each with its own tenant
- Trying out plans and prices before you connect a payment provider

## Dependencies for Kill Bill Hosting

- Kaui 4.0 (included)
- MariaDB 11.8 (included)

### Deployment Dependencies

- [Kill Bill on GitHub](https://github.com/killbill/killbill)
- [Kill Bill documentation](https://docs.killbill.io)
- [Kaui on GitHub](https://github.com/killbill/killbill-admin-ui-standalone)
- [Template source on GitHub](https://github.com/two-workspaces/kill-bill-server)

### Implementation Details

**Sign in.** When the deploy is done, open the Kaui service's domain. Sign in as `admin` with `ADMIN_PASSWORD` from the KillBill service's **Variables** tab.

**First steps.** Kill Bill needs a catalog: the list of your products, plans and prices. Add one in Kaui under your tenant, or upload it as XML to `/1.0/kb/catalog/xml`. The [subscription guide](https://docs.killbill.io/latest/userguide_subscription.html) explains the format.

**Call the API from your app.** An app in the same Railway project uses `http://${{KillBill.RAILWAY_PRIVATE_DOMAIN}}:8080`. Every request needs the user and the tenant:

```
curl -u "admin:$ADMIN_PASSWORD" \
  -H "X-Killbill-ApiKey: $KILLBILL_API_KEY" \
  -H "X-Killbill-ApiSecret: $KILLBILL_API_SECRET" \
  "$KILLBILL_URL/1.0/kb/accounts/pagination"
```

An app somewhere else needs a public address: in the KillBill service open **Settings → Networking**, generate a domain and choose port 8080. From outside, only the API under `/1.0/kb/` and the plugins' own addresses under `/plugins/` answer. Metrics, health details, the API browser, the server log and the plugin installer stay private.

**Payment plugins.** Set `KILLBILL_PLUGINS` in the KillBill service, such as `stripe` or `stripe,analytics`, and redeploy it. The names are `stripe`, `adyen`, `braintree`, `gocardless` and `analytics`. Then give the tenant your provider's keys, in Kaui or over the API; [each plugin's page](https://github.com/killbill/killbill-stripe-plugin) lists them. Plugins stay on the volume. Taking a name out removes the plugin and keeps its tables.

**Change the password.** Set a new `ADMIN_PASSWORD` in the KillBill service, redeploy it, then redeploy Kaui. Everybody who was signed in has to sign in again. You can add more users with their own roles in Kaui.

**Tenants.** A tenant keeps the secret it was made with. A new `KILLBILL_API_KEY` with a new `KILLBILL_API_SECRET` makes another tenant and leaves the first one alone.

**Kill Bill's own settings.** Any [Kill Bill property](https://docs.killbill.io/latest/userguide_configuration.html) can be a variable of the KillBill service: write `KB_` and put `_` for each dot, such as `KB_org_killbill_payment_retry_days`. Failed payments are tried again after 8, 16 and 24 days unless you change that.

**Backups.** Use [volume backups](https://docs.railway.com/volumes/backups) for the MariaDB volume, which holds all accounts and invoices. Take one before an update.

**Memory.** MEMORY

**Speed.** SPEED

## Why Deploy Kill Bill on Railway?

Railway gives Kaui an HTTPS address, keeps Kill Bill and its database on a private network and redeploys without losing invoices. There is no fee per invoice or customer: you pay for the memory and storage the three services use, and your payment provider's own fee.

This is an independent community template, not affiliated with The Billing Project, LLC or the Kill Bill project. The wrapper is MIT licensed. Kill Bill and Kaui are licensed under the [Apache License 2.0](https://github.com/killbill/killbill/blob/master/LICENSE).
