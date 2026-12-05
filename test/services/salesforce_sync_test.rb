require "test_helper"

class SalesforceSyncTest < ActiveSupport::TestCase
  ENV_VARS = { "SALESFORCE_DOMAIN" => "https://example.my.salesforce.com/",
               "SALESFORCE_CLIENT_ID" => "id", "SALESFORCE_CLIENT_SECRET" => "secret" }.freeze
  TOKEN = { access_token: "token", instance_url: "https://example.my.salesforce.com" }.freeze

  setup do
    @user = users(:owner)
    @profile = SalesforceProfile.new(first_name: "Owen", last_name: "Owner", email: "owner@example.com",
                                     company: "Owner Ltd", industry: "Technology", phone: "+48 123")
  end

  test "creates an account and a linked contact in one composite request" do
    http = FakeHttp.new(FakeHttp.response(200, TOKEN), FakeHttp.response(200, compositeResponse: [
      { referenceId: "account", httpStatusCode: 201, body: { id: "001A", success: true } },
      { referenceId: "contact", httpStatusCode: 201, body: { id: "003C", success: true } }
    ]))

    SalesforceSync.new(@user, @profile, http:, env: ENV_VARS).call

    assert_equal "https://example.my.salesforce.com/services/oauth2/token", http.requests.first[:uri]
    assert_equal "client_credentials", http.requests.first[:params][:grant_type]
    composite = JSON.parse(http.requests.last[:body])
    assert composite["allOrNone"]
    account, contact = composite["compositeRequest"]
    assert_equal [ "POST", "Owner Ltd" ], [ account["method"], account["body"]["Name"] ]
    assert_equal "@{account.id}", contact["body"]["AccountId"]
    assert_equal "Bearer token", http.requests.last[:headers]["Authorization"]
    assert_equal [ "001A", "003C" ], [ @user.reload.salesforce_account_id, @user.salesforce_contact_id ]
  end

  test "updates the same records on the next submit" do
    @user.update!(salesforce_account_id: "001A", salesforce_contact_id: "003C")
    http = FakeHttp.new(FakeHttp.response(200, TOKEN), FakeHttp.response(200, compositeResponse: [
      { referenceId: "account", httpStatusCode: 204, body: nil },
      { referenceId: "contact", httpStatusCode: 204, body: nil }
    ]))

    SalesforceSync.new(@user, @profile, http:, env: ENV_VARS).call

    account, contact = JSON.parse(http.requests.last[:body])["compositeRequest"]
    assert_equal [ "PATCH", "/services/data/v62.0/sobjects/Account/001A" ], [ account["method"], account["url"] ]
    assert_equal [ "PATCH", "/services/data/v62.0/sobjects/Contact/003C" ], [ contact["method"], contact["url"] ]
    assert_equal "003C", @user.reload.salesforce_contact_id
  end

  test "reports Salesforce validation errors and saves nothing" do
    http = FakeHttp.new(FakeHttp.response(200, TOKEN), FakeHttp.response(200, compositeResponse: [
      { referenceId: "account", httpStatusCode: 400, body: [ { errorCode: "PROCESSING_HALTED", message: "Invalid phone" } ] },
      { referenceId: "contact", httpStatusCode: 400, body: [ { errorCode: "PROCESSING_HALTED", message: "Invalid phone" } ] }
    ]))

    error = assert_raises(SalesforceSync::Error) { SalesforceSync.new(@user, @profile, http:, env: ENV_VARS).call }
    assert_equal "Invalid phone", error.message
    assert_nil @user.reload.salesforce_account_id
  end

  test "fails clearly when login is rejected or not configured" do
    http = FakeHttp.new(FakeHttp.response(400, error: "invalid_client", error_description: "invalid client credentials"))
    error = assert_raises(SalesforceSync::Error) { SalesforceSync.new(@user, @profile, http:, env: ENV_VARS).call }
    assert_equal "invalid client credentials", error.message

    assert_raises(SalesforceSync::Error) { SalesforceSync.new(@user, @profile, http: FakeHttp.new, env: {}).call }
  end
end
