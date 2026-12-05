require "net/http"

# Creates (or, on the next submit, updates) an Account with a linked Contact in Salesforce.
#
# Auth is the OAuth 2.0 client credentials flow of a Salesforce External Client App,
# so no user has to log in to Salesforce. Both records go in one Composite API request
# with allOrNone, so we never end up with an Account without its Contact.
class SalesforceSync
  Error = Class.new(StandardError)
  API = "/services/data/v62.0".freeze

  def initialize(user, profile, http: Net::HTTP, env: ENV)
    @user, @profile, @http, @env = user, profile, http, env
  end

  def call
    token, instance_url = authenticate
    response = @http.post(URI("#{instance_url}#{API}/composite"), composite_request.to_json,
                          "Authorization" => "Bearer #{token}", "Content-Type" => "application/json")
    raise Error, "Salesforce answered #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    save_ids(JSON.parse(response.body).fetch("compositeResponse"))
  end

  private
    def authenticate
      domain = @env["SALESFORCE_DOMAIN"].to_s.chomp("/")
      raise Error, "Salesforce is not configured" if domain.blank?

      response = @http.post_form(URI("#{domain}/services/oauth2/token"),
                                 grant_type: "client_credentials",
                                 client_id: @env["SALESFORCE_CLIENT_ID"],
                                 client_secret: @env["SALESFORCE_CLIENT_SECRET"])
      data = JSON.parse(response.body)
      raise Error, data["error_description"] || "Salesforce login failed" unless response.is_a?(Net::HTTPSuccess)

      [ data.fetch("access_token"), data.fetch("instance_url") ]
    end

    def composite_request
      account_id = @user.salesforce_account_id
      contact_id = @user.salesforce_contact_id

      { allOrNone: true, compositeRequest: [
        if account_id
          { method: "PATCH", url: "#{API}/sobjects/Account/#{account_id}", referenceId: "account", body: @profile.account_fields }
        else
          { method: "POST", url: "#{API}/sobjects/Account", referenceId: "account", body: @profile.account_fields }
        end,
        if contact_id
          { method: "PATCH", url: "#{API}/sobjects/Contact/#{contact_id}", referenceId: "contact", body: @profile.contact_fields }
        else
          # "@{account.id}" is the id returned by the first sub-request.
          { method: "POST", url: "#{API}/sobjects/Contact", referenceId: "contact",
            body: @profile.contact_fields.merge(AccountId: account_id || "@{account.id}") }
        end
      ] }
    end

    # A successful POST returns { "id": ... }; a PATCH returns 204 without a body.
    def save_ids(results)
      failed = results.find { |result| result["httpStatusCode"] >= 400 }
      if failed
        messages = Array(failed["body"]).filter_map { |error| error["message"] if error.is_a?(Hash) }
        raise Error, messages.uniq.join(", ").presence || "Salesforce rejected the data"
      end

      by_ref = results.index_by { |result| result["referenceId"] }
      @user.update!(
        salesforce_account_id: by_ref.dig("account", "body", "id") || @user.salesforce_account_id,
        salesforce_contact_id: by_ref.dig("contact", "body", "id") || @user.salesforce_contact_id
      )
    end
end
