# The extra CRM details a user fills in before we send them to Salesforce.
# Nothing here is stored in our database: it goes straight to an Account + Contact.
class SalesforceProfile
  include ActiveModel::Model
  include ActiveModel::Attributes

  # Standard values of the Account "Industry" picklist in a new Salesforce org.
  INDUSTRIES = %w[Agriculture Apparel Banking Biotechnology Chemicals Communications Construction Consulting
                  Education Electronics Energy Engineering Entertainment Environmental Finance Healthcare
                  Hospitality Insurance Machinery Manufacturing Media Recreation Retail Shipping Technology
                  Telecommunications Transportation Utilities Other].freeze

  attribute :first_name, :string
  attribute :last_name, :string
  attribute :email, :string
  attribute :phone, :string
  attribute :job_title, :string
  attribute :company, :string
  attribute :industry, :string
  attribute :website, :string
  attribute :city, :string
  attribute :country, :string

  validates :last_name, :company, presence: true
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :industry, inclusion: { in: INDUSTRIES }, allow_blank: true

  def self.for(user)
    first, last = user.name.to_s.split(" ", 2)
    new(first_name: last ? first : nil, last_name: last || first, email: user.email, company: user.name)
  end

  def account_fields
    { Name: company, Phone: phone, Industry: industry, Website: website, BillingCity: city, BillingCountry: country }.compact_blank
  end

  def contact_fields
    { FirstName: first_name, LastName: last_name, Email: email, Phone: phone, Title: job_title,
      MailingCity: city, MailingCountry: country }.compact_blank
  end
end
