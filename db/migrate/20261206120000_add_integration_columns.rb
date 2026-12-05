class AddIntegrationColumns < ActiveRecord::Migration[8.1]
  def change
    # Salesforce: remember what we created, so the next submit updates instead of duplicating.
    add_column :users, :salesforce_account_id, :string
    add_column :users, :salesforce_contact_id, :string

    # Odoo: read-only API access to one inventory's aggregated data.
    add_column :inventories, :api_token, :string
    add_index :inventories, :api_token, unique: true
  end
end
