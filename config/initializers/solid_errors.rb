# The gem e-mails every occurrence; ErrorAlerts decides which ones are worth an e-mail.
Rails.application.config.to_prepare do
  SolidErrors::Occurrence.prepend(ErrorAlerts::OccurrenceEmail)
end
