# Inventory

**Live demo:** https://inventory-app-58wi.onrender.com (free hosting: the first request after a pause can take up to a minute)

A web app for tracking anything: office equipment, library books, HR documents.
An owner creates an inventory (a template with its own fields and ID format), and other users fill it with items.

**Features:** custom item IDs built from parts (text, random numbers, GUID, date, sequence) with a live preview;
up to 3 custom fields of each type; public or per-user write access; real-time discussion; likes;
full-text search; statistics; CSV export; admin panel; Google, GitHub and email sign-in; English/Ukrainian UI; light/dark theme.

**Stack:** Rails 8.1, PostgreSQL, Hotwire, Bootstrap 5, Devise + OmniAuth, pg_search, SortableJS, Tom Select, Cloudinary.

## Integrations

**Salesforce.** On their own profile page (admins can open it for anyone) a user clicks "Add to CRM" and fills in a form. The app creates an Account with a linked Contact in a Salesforce org with one Composite API request (OAuth client credentials flow); sending the form again updates the same records. Code: `app/services/salesforce_sync.rb`. Env: `SALESFORCE_DOMAIN`, `SALESFORCE_CLIENT_ID`, `SALESFORCE_CLIENT_SECRET`.

**Power Automate.** The help icon in the header and "Create support ticket" in the footer open a form (summary and priority). The app builds a JSON file (reported by, inventory, page link, priority, admin e-mails) and uploads it to Dropbox. A Power Automate cloud flow picks up the new file, parses the JSON, e-mails the admins and posts a Microsoft Teams message, which arrives as a push notification on the phone. Code: `app/services/dropbox_upload.rb`. Env: `DROPBOX_APP_KEY`, `DROPBOX_APP_SECRET`, `DROPBOX_REFRESH_TOKEN`.

**Odoo.** The owner generates an API token in the inventory settings. `GET /api/inventory` with `Authorization: Bearer <token>` returns that inventory only: title, fields with types and aggregated values (min, max and average for numbers, the most popular values for text). The Odoo 18 module in `integrations/odoo/addons/inventory_viewer` imports an inventory by token and shows the imported inventories as a read-only list with a detail view. Run it with `docker compose up -d` in `integrations/odoo` (Odoo on http://localhost:8069).

## Run locally

```bash
bundle install
cp .env.example .env    # optional: OAuth and Cloudinary keys
bin/rails db:prepare
bin/rails server        # http://localhost:3000
```

Make a user an admin:

```bash
bin/rails runner 'User.find_by(email: "you@example.com").update!(admin: true)'
```

## Tests

```bash
bin/rails test
bundle exec rubocop
```

## Deploy

`render.yaml` describes the Render setup (web service + free Postgres). Set `RAILS_MASTER_KEY` and the keys from `.env.example` in the Render dashboard.
