# A support request from any page. It isn't stored here: it becomes a JSON file in Dropbox,
# and a Power Automate flow picks the file up and notifies the admins.
class SupportTicket
  include ActiveModel::Model
  include ActiveModel::Attributes

  PRIORITIES = %w[High Average Low].freeze

  attribute :summary, :string
  attribute :priority, :string
  attribute :link, :string
  attr_accessor :user, :inventory

  validates :summary, presence: true, length: { maximum: 2000 }
  validates :priority, inclusion: { in: PRIORITIES }

  def as_json(*)
    {
      reported_by: user.name,
      reported_by_email: user.email,
      inventory: inventory&.title,
      link:,
      priority:,
      summary:,
      admin_emails: User.where(admin: true, blocked: false).order(:email).pluck(:email),
      created_at: Time.current.iso8601
    }
  end

  def filename
    "ticket-#{Time.current.strftime('%Y%m%d-%H%M%S')}-#{SecureRandom.hex(3)}.json"
  end
end
