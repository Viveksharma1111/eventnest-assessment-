class SearchIndexJob < ApplicationJob
  queue_as :default

  def perform(event_id)
    Rails.logger.info("Search index update requested for event #{event_id}")
  end
end
