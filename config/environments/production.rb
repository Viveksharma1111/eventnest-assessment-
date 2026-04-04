require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.cache_classes = true
  config.eager_load = true
  config.consider_all_requests_local = false
  config.action_controller.perform_caching = true
  config.cache_store = :memory_store
  config.active_job.queue_adapter = :async

  config.action_mailer.perform_caching = false
  config.action_mailer.delivery_method = :test

  config.log_level = :info
end
