# frozen_string_literal: true

# Furstodon: mails to moderators about stories. Never quotes the story or the
# report: for illegal content, details do not belong in a mailbox.
class StoriesAdminMailer < AdminMailer
  after_action :set_important_headers!, only: :urgent_report

  # A story was reported as illegal content
  def urgent_report(report, story)
    @report = report
    @story = story

    mail subject: I18n.t('furstodon.stories.mailer.urgent_report.subject', instance: @instance, id: report.id)
  end

  # Enough different accounts reported a story for it to be frozen
  def story_frozen(story)
    @story = story

    mail subject: I18n.t('furstodon.stories.mailer.story_frozen.subject', instance: @instance, id: story.id)
  end
end
