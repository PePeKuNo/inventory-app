require "test_helper"

class IntegrationsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  # Records what the controller would send to Salesforce / Dropbox.
  class FakeService
    cattr_accessor :calls, default: []
    def initialize(*args) = @args = args
    def call(*args) = calls << (@args + args)
  end

  setup do
    FakeService.calls = []
    SalesforceProfilesController.crm = FakeService
    SupportTicketsController.storage = FakeService
    @inventory = inventories(:laptops)
  end

  teardown do
    SalesforceProfilesController.crm = SalesforceSync
    SupportTicketsController.storage = DropboxUpload
  end

  # Salesforce

  test "the CRM form is only for the user themselves and admins" do
    owner = users(:owner)
    get new_user_salesforce_profile_path(owner)
    assert_redirected_to new_user_session_path

    sign_in users(:stranger)
    get new_user_salesforce_profile_path(owner)
    assert_redirected_to root_path

    sign_in users(:admin)
    get new_user_salesforce_profile_path(owner)
    assert_response :success

    sign_in owner
    get new_user_salesforce_profile_path(owner)
    assert_response :success
    assert_select "input[name='salesforce_profile[email]'][value=?]", owner.email
  end

  test "submitting the CRM form sends the data to Salesforce" do
    owner = users(:owner)
    sign_in owner
    post user_salesforce_profile_path(owner), params: { salesforce_profile: {
      first_name: "Owen", last_name: "Owner", email: owner.email, company: "Owner Ltd", industry: "Technology" } }

    assert_redirected_to user_path(owner)
    user, profile = FakeService.calls.last
    assert_equal owner, user
    assert_equal "Owner Ltd", profile.account_fields[:Name]
  end

  test "an invalid CRM form is shown again without calling Salesforce" do
    owner = users(:owner)
    sign_in owner
    post user_salesforce_profile_path(owner), params: { salesforce_profile: { last_name: "", email: "x", company: "" } }
    assert_response :unprocessable_entity
    assert_empty FakeService.calls
  end

  # Odoo API

  test "only editors can generate an API token" do
    sign_in users(:writer)
    post api_token_inventory_path(@inventory)
    assert_nil @inventory.reload.api_token

    sign_in users(:owner)
    lock_version = @inventory.lock_version
    post api_token_inventory_path(@inventory)
    assert_equal 32, @inventory.reload.api_token.length
    assert_equal lock_version, @inventory.lock_version, "a new token must not break autosave"
  end

  test "the API returns aggregates of the token's inventory only" do
    @inventory.generate_api_token!
    get api_inventory_path, headers: { "Authorization" => "Bearer #{@inventory.api_token}" }

    assert_response :success
    data = response.parsed_body
    assert_equal "Laptops", data["title"]
    assert_equal @inventory.items.count, data["items_count"]
    price = data["fields"].find { |field| field["title"] == "Price" }
    assert_equal "int", price["type"]
    assert_equal @inventory.items.minimum(:custom_int1).to_f, price["min"]
    model = data["fields"].find { |field| field["title"] == "Model" }
    assert_includes model["top_values"].map { |top| top["value"] }, "Dell"
  end

  test "the API rejects a missing or wrong token" do
    get api_inventory_path
    assert_response :unauthorized

    get api_inventory_path, headers: { "Authorization" => "Bearer wrong" }
    assert_response :unauthorized
  end

  # Power Automate (support tickets)

  test "a support ticket becomes a JSON file with the page, inventory and admins" do
    sign_in users(:writer)
    link = inventory_url(@inventory)
    post support_tickets_path, params: { inventory_id: @inventory.id,
                                         support_ticket: { summary: "Can't save", priority: "High", link: } }

    assert_redirected_to root_path
    filename, content = FakeService.calls.last
    assert_match(/\Aticket-.+\.json\z/, filename)
    ticket = JSON.parse(content)
    assert_equal [ "Wendy Writer", "Laptops", link, "High" ], ticket.values_at("reported_by", "inventory", "link", "priority")
    assert_includes ticket["admin_emails"], users(:admin).email
  end

  test "a ticket needs a summary and a known priority, and a signed-in user" do
    post support_tickets_path, params: { support_ticket: { summary: "x", priority: "High" } }
    assert_redirected_to new_user_session_path

    sign_in users(:writer)
    post support_tickets_path, params: { support_ticket: { summary: "", priority: "Urgent" } }
    assert_empty FakeService.calls
  end

  test "every page has the help link for signed-in users" do
    sign_in users(:writer)
    get inventory_path(@inventory)
    assert_select "#support-modal input[name='support_ticket[link]']"
    assert_select "#support-modal input[name='inventory_id'][value=?]", @inventory.id.to_s
  end
end
