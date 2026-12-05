# "Add to CRM" on the profile page: only the user themselves or an admin.
class SalesforceProfilesController < ApplicationController
  # Swapped for a fake in tests, so they never call the real Salesforce.
  class_attribute :crm, default: SalesforceSync

  before_action :authenticate_user!
  before_action :set_user

  def new
    @profile = SalesforceProfile.for(@user)
  end

  def create
    @profile = SalesforceProfile.new(profile_params)
    if @profile.invalid?
      render :new, status: :unprocessable_entity
    else
      crm.new(@user, @profile).call
      redirect_to user_path(@user), notice: t("salesforce.synced")
    end
  rescue SalesforceSync::Error => error
    flash.now[:alert] = t("salesforce.failed", error: error.message)
    render :new, status: :unprocessable_entity
  end

  private
    def set_user
      @user = User.find(params[:user_id])
      deny_access unless current_user == @user || current_user.admin?
    end

    def profile_params
      params.expect(salesforce_profile: SalesforceProfile.attribute_names.map(&:to_sym))
    end
end
