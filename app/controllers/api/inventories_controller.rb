# GET /api/inventory with "Authorization: Bearer <token>".
# The token belongs to one inventory, so it can only ever read that inventory's aggregates.
class Api::InventoriesController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods

  before_action :authenticate

  def show
    render json: {
      title: @inventory.title,
      description: @inventory.description,
      category: @inventory.category&.name,
      url: inventory_url(@inventory),
      items_count: @inventory.items.count,
      updated_at: @inventory.updated_at,
      fields: @inventory.field_summaries
    }
  end

  private
    def authenticate
      @inventory = authenticate_with_http_token { |token| Inventory.find_by(api_token: token) if token.present? }
      render json: { error: "Invalid API token" }, status: :unauthorized unless @inventory
    end
end
