import requests

from odoo import Command, api, fields, models
from odoo.exceptions import UserError

DEFAULT_API_URL = "https://inventory-app-58wi.onrender.com/api/inventory"
FIELD_TYPES = [
    ("string", "Single-line text"),
    ("text", "Multi-line text"),
    ("int", "Number"),
    ("link", "Link"),
    ("bool", "Checkbox"),
]


class InventoryImport(models.Model):
    """One inventory imported from the Inventory app. Everything except the token is read-only:
    the data only changes when it is imported again."""

    _name = "inventory.import"
    _description = "Imported inventory"
    _order = "imported_at desc, id desc"

    name = fields.Char("Title", readonly=True)
    description = fields.Text(readonly=True)
    category = fields.Char(readonly=True)
    items_count = fields.Integer("Items", readonly=True)
    source_url = fields.Char("Open in Inventory app", readonly=True)
    source_updated_at = fields.Char("Changed in app", readonly=True)
    imported_at = fields.Datetime("Imported", readonly=True)
    api_url = fields.Char("API URL", required=True, default=DEFAULT_API_URL)
    api_token = fields.Char("API token", required=True, groups="base.group_user")
    field_ids = fields.One2many("inventory.import.field", "inventory_id", "Fields", readonly=True)
    field_count = fields.Integer("Fields", compute="_compute_field_count")

    _sql_constraints = [
        ("api_token_unique", "unique(api_token)", "This inventory has already been imported: open it and press Import again."),
    ]

    @api.depends("field_ids")
    def _compute_field_count(self):
        for record in self:
            record.field_count = len(record.field_ids)

    def action_import(self):
        for record in self:
            data = record._fetch()
            record.write({
                "name": data.get("title"),
                "description": data.get("description"),
                "category": data.get("category"),
                "items_count": data.get("items_count") or 0,
                "source_url": data.get("url"),
                "source_updated_at": data.get("updated_at"),
                "imported_at": fields.Datetime.now(),
                "field_ids": [Command.clear()] + [
                    Command.create(self.env["inventory.import.field"]._values_from_api(field, position))
                    for position, field in enumerate(data.get("fields") or [])
                ],
            })
        return True

    def _fetch(self):
        self.ensure_one()
        try:
            response = requests.get(
                self.api_url.strip(),
                headers={"Authorization": f"Bearer {self.api_token.strip()}", "Accept": "application/json"},
                timeout=60,  # the free Render instance may need ~50s to wake up
            )
        except requests.RequestException as error:
            raise UserError(f"Could not reach the Inventory app: {error}") from error
        if response.status_code == 401:
            raise UserError("The API token is wrong or was replaced by a new one.")
        if not response.ok:
            raise UserError(f"The Inventory app answered with HTTP {response.status_code}.")
        try:
            return response.json()
        except ValueError as error:
            raise UserError("The Inventory app did not return JSON. Check the API URL.") from error


class InventoryImportField(models.Model):
    """A custom field of an imported inventory with its aggregated values."""

    _name = "inventory.import.field"
    _description = "Imported inventory field"
    _order = "sequence, id"

    inventory_id = fields.Many2one("inventory.import", required=True, ondelete="cascade")
    sequence = fields.Integer()
    name = fields.Char("Field", readonly=True)
    field_type = fields.Selection(FIELD_TYPES, "Type", readonly=True)
    description = fields.Char(readonly=True)
    min_value = fields.Float("Min", readonly=True)
    max_value = fields.Float("Max", readonly=True)
    avg_value = fields.Float("Average", readonly=True)
    true_count = fields.Integer("Checked", readonly=True)
    false_count = fields.Integer("Unchecked", readonly=True)
    top_values = fields.Text("Most popular values", readonly=True)
    summary = fields.Char("Summary", compute="_compute_summary")

    @api.model
    def _values_from_api(self, field, position):
        top = field.get("top_values") or []
        return {
            "sequence": position,
            "name": field.get("title"),
            "field_type": field.get("type"),
            "description": field.get("description"),
            "min_value": field.get("min") or 0.0,
            "max_value": field.get("max") or 0.0,
            "avg_value": field.get("avg") or 0.0,
            "true_count": field.get("true_count") or 0,
            "false_count": field.get("false_count") or 0,
            "top_values": "\n".join(f"{value['value']} ({value['count']})" for value in top),
        }

    @api.depends("field_type", "min_value", "max_value", "avg_value", "true_count", "false_count", "top_values")
    def _compute_summary(self):
        for record in self:
            if record.field_type == "int":
                record.summary = f"min {record.min_value:g} · max {record.max_value:g} · avg {record.avg_value:g}"
            elif record.field_type == "bool":
                record.summary = f"checked {record.true_count} · unchecked {record.false_count}"
            else:
                record.summary = ", ".join((record.top_values or "").splitlines()) or "no values yet"
