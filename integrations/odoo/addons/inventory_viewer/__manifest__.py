{
    "name": "Inventory Viewer",
    "summary": "Read-only import of inventories and their aggregated values from the Inventory app",
    "version": "18.0.1.0.0",
    "category": "Inventory",
    "license": "LGPL-3",
    "depends": ["base", "web"],
    "data": [
        "security/ir.model.access.csv",
        "views/inventory_views.xml",
    ],
    "application": True,
    "installable": True,
}
