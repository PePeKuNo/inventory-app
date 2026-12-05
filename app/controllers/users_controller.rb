class UsersController < ApplicationController
  # Profiles are public, but the autocomplete exposes emails, so only signed-in users get it.
  before_action :authenticate_user!, only: :index

  # JSON autocomplete for the "Access" tab: matches by name or email prefix.
  def index
    users = User.matching(params[:q]).order(:name).limit(10)
    render json: users.map { |user| { id: user.id, name: user.name, email: user.email } }
  end

  def show
    @user = User.find(params[:id])
    @owned = @user.inventories.includes(:user, :category).latest
    @writable = @user.writable_inventories.includes(:user, :category).latest
  end
end
