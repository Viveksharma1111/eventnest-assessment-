class CrmSyncJob < ApplicationJob
  queue_as :default

  def perform(order_id)
    Rails.logger.info("CRM sync requested for order #{order_id}")
  end
end
