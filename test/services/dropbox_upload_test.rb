require "test_helper"

class DropboxUploadTest < ActiveSupport::TestCase
  ENV_VARS = { "DROPBOX_APP_KEY" => "key", "DROPBOX_APP_SECRET" => "secret", "DROPBOX_REFRESH_TOKEN" => "refresh" }.freeze

  test "gets a fresh access token and uploads into the tickets folder" do
    http = FakeHttp.new(FakeHttp.response(200, access_token: "short"),
                        FakeHttp.response(200, path_display: "/SupportTickets/t.json"))

    assert_equal "/SupportTickets/t.json", DropboxUpload.new(http:, env: ENV_VARS).call("t.json", "{}")

    assert_equal "refresh_token", http.requests.first[:params][:grant_type]
    upload = http.requests.last
    assert_equal "Bearer short", upload[:headers]["Authorization"]
    assert_equal "/SupportTickets/t.json", JSON.parse(upload[:headers]["Dropbox-API-Arg"])["path"]
  end

  test "raises when Dropbox is not configured or refuses the upload" do
    assert_raises(DropboxUpload::Error) { DropboxUpload.new(http: FakeHttp.new, env: {}).call("t.json", "{}") }

    http = FakeHttp.new(FakeHttp.response(200, access_token: "short"), FakeHttp.response(409, error_summary: "path/conflict"))
    assert_raises(DropboxUpload::Error) { DropboxUpload.new(http:, env: ENV_VARS).call("t.json", "{}") }
  end
end
