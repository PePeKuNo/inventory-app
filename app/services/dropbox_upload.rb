require "net/http"

# Uploads one file to Dropbox. Short-lived access tokens expire after a few hours,
# so each upload first exchanges the long-lived refresh token for a fresh one.
class DropboxUpload
  Error = Class.new(StandardError)
  FOLDER = "/SupportTickets".freeze

  def initialize(http: Net::HTTP, env: ENV)
    @http, @env = http, env
  end

  def call(filename, content)
    response = @http.post(URI("https://content.dropboxapi.com/2/files/upload"), content,
                          "Authorization" => "Bearer #{access_token}",
                          "Content-Type" => "application/octet-stream",
                          "Dropbox-API-Arg" => { path: "#{FOLDER}/#{filename}", mode: "add", autorename: true }.to_json)
    raise Error, "Dropbox answered #{response.code}: #{response.body}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)["path_display"]
  end

  private
    def access_token
      raise Error, "Dropbox is not configured" if @env["DROPBOX_REFRESH_TOKEN"].blank?

      response = @http.post_form(URI("https://api.dropboxapi.com/oauth2/token"),
                                 grant_type: "refresh_token",
                                 refresh_token: @env["DROPBOX_REFRESH_TOKEN"],
                                 client_id: @env["DROPBOX_APP_KEY"],
                                 client_secret: @env["DROPBOX_APP_SECRET"])
      raise Error, "Dropbox login failed: #{response.body}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body).fetch("access_token")
    end
end
