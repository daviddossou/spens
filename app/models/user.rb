# == Schema Information
#
# Table name: users
#
#  id                                 :uuid             not null, primary key
#  acquisition                        :jsonb            not null
#  admin                              :boolean          default(FALSE), not null
#  confirmed_at                       :datetime
#  current_sign_in_at                 :datetime
#  current_sign_in_ip                 :string
#  email                              :string           default(""), not null, indexed
#  encrypted_password                 :string           default(""), not null
#  first_name                         :string
#  internal                           :boolean          default(FALSE), not null
#  last_active_at                     :datetime
#  last_name                          :string
#  last_sign_in_at                    :datetime
#  last_sign_in_ip                    :string
#  lifecycle_emails_unsubscribed_at   :datetime
#  otp_code                           :string
#  otp_sent_at                        :datetime
#  phone_number                       :string
#  remember_created_at                :datetime
#  reset_password_sent_at             :datetime
#  reset_password_token               :string           indexed
#  sign_in_count                      :integer          default(0), not null
#  statement_import_hint_dismissed_at :datetime
#  time_zone                          :string
#  tracking_before                    :string
#  tracking_stop_reason               :string
#  welcome_email_sent_at              :datetime
#  whatsapp_invite_last_shown_at      :datetime
#  whatsapp_invite_state              :string           default("pending"), not null
#  whatsapp_invites_shown             :integer          default(0), not null
#  created_at                         :datetime         not null
#  updated_at                         :datetime         not null
#
# Indexes
#
#  index_users_on_email                 (email) UNIQUE
#  index_users_on_reset_password_token  (reset_password_token) UNIQUE
#
class User < ApplicationRecord
  ##
  # Devise modules
  devise :database_authenticatable, :trackable

  ##
  # Associations
  has_many :owned_spaces, class_name: "Space", dependent: :destroy
  has_many :memberships, dependent: :destroy
  has_many :push_subscriptions, dependent: :delete_all
  has_many :user_sessions, dependent: :delete_all
  has_many :spaces, through: :memberships
  has_many :accounts, through: :spaces
  has_many :transaction_types, through: :spaces
  has_many :transactions, through: :spaces
  has_many :debts, through: :spaces
  has_many :invitations, foreign_key: :invited_by_id, dependent: :destroy
  has_many :meta_conversions, dependent: :destroy
  has_many :activation_milestones, dependent: :destroy
  has_many :activity_events, dependent: :delete_all
  has_many :statement_imports, dependent: :destroy

  ##
  # Constants
  OTP_VALIDITY = 10.minutes
  TRACKING_BEFORE = %w[notebook spreadsheet other_app envelopes never_tried skipped].freeze
  # Ways of tracking people stop; envelopes and never_tried skip the "why did you stop" question.
  TRACKING_TRIED = %w[notebook spreadsheet other_app].freeze
  TRACKING_STOP_REASONS = %w[too_long forgot no_point other].freeze
  WHATSAPP_INVITE_STATES = %w[pending joined_via_link already_joined never_ask].freeze

  normalizes :tracking_before, :tracking_stop_reason, with: ->(value) { value.presence }

  ##
  # Validations
  validates :tracking_before, inclusion: { in: TRACKING_BEFORE }, allow_nil: true
  validates :tracking_stop_reason, inclusion: { in: TRACKING_STOP_REASONS }, allow_nil: true
  validates :whatsapp_invite_state, inclusion: { in: WHATSAPP_INVITE_STATES }
  validates :email, presence: true, uniqueness: { case_sensitive: false },
                    format: { with: Devise.email_regexp }
  # Last name is optional; it can be filled later in the profile settings.
  validates :first_name, presence: true
  validates :phone_number, format: { with: /\A[\+]?[1-9]?[0-9]{7,15}\z/, message: "must be a valid phone number" }, allow_blank: true

  ##
  # Scopes
  # Real users only: team and test accounts are flagged internal and kept out of admin metrics.
  scope :external, -> { where(internal: false) }

  ##
  # Instance Methods

  # Email ownership is proven the first time the user enters an OTP: at sign-in,
  # or in the confirmation gate that opens their second session (see
  # EmailConfirmation). Sign-up itself no longer asks for a code.
  def confirmed?
    confirmed_at.present?
  end

  def confirm!
    update!(confirmed_at: Time.current) unless confirmed?
  end

  def generate_otp!
    update!(
      otp_code: SecureRandom.random_number(10**6).to_s.rjust(6, "0"),
      otp_sent_at: Time.current
    )
  end

  def verify_otp(code)
    return false if otp_code.blank? || otp_sent_at.blank?
    return false if otp_expired?
    return false unless ActiveSupport::SecurityUtils.secure_compare(otp_code, code.to_s)

    clear_otp!
    true
  end

  def otp_expired?
    otp_sent_at.nil? || otp_sent_at < OTP_VALIDITY.ago
  end

  # Welcome and other accompaniment e-mails; OTP, invitations and reminders are not concerned.
  def lifecycle_emails?
    lifecycle_emails_unsubscribed_at.nil?
  end

  def lifecycle_emails=(value)
    wanted = ActiveModel::Type::Boolean.new.cast(value)
    self.lifecycle_emails_unsubscribed_at = wanted ? nil : (lifecycle_emails_unsubscribed_at || Time.current)
  end

  # Marketing consent captured at registration (acquisition["consent"]); gates
  # every server-side Meta send for this user — CAPI is not a consent bypass.
  def meta_consented?
    acquisition["consent"] == true
  end

  # Single gate for the first Pro feature; free for everyone at launch. The day it turns paid,
  # only this changes.
  def can_use_statement_import?
    true
  end

  def tracking_tried?
    TRACKING_TRIED.include?(tracking_before)
  end

  private

    def clear_otp!
      update!(otp_code: nil, otp_sent_at: nil)
    end
end
