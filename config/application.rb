require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_mailer/railtie"
require "rails/test_unit/railtie"

Bundler.require(*Rails.groups)

module EventnestAssessment
  class Application < Rails::Application
    config.load_defaults 7.1
    config.api_only = true
    config.generators.system_tests = nil
    config.active_job.queue_adapter = :async

    config.autoload_paths << Rails.root.join("app", "jobs")
    config.autoload_paths << Rails.root.join("app", "mailers")
  end
end
