class SupportTicketsController < ApplicationController
  # Swapped for a fake in tests, so they never upload to the real Dropbox.
  class_attribute :storage, default: DropboxUpload

  before_action :authenticate_user!

  def create
    ticket = SupportTicket.new(params.expect(support_ticket: %i[summary priority link]))
    ticket.user = current_user
    ticket.inventory = Inventory.find_by(id: params[:inventory_id])

    if ticket.valid?
      storage.new.call(ticket.filename, JSON.pretty_generate(ticket.as_json))
      redirect_back_or_to root_path, notice: t("support.sent")
    else
      redirect_back_or_to root_path, alert: ticket.errors.full_messages.to_sentence
    end
  rescue DropboxUpload::Error => error
    Rails.logger.error("Support ticket upload failed: #{error.message}")
    redirect_back_or_to root_path, alert: t("support.failed")
  end
end
