
require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = true

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = false

  # Full error reports are disabled.
  config.consider_all_requests_local = true

  # Turn on fragment caching in view templates.
  config.action_controller.perform_caching = true

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :amazon

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  config.assume_ssl = false

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = false

  # Skip http-to-https redirect for the default health check endpoint.
  # config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [
    ->(_req) { Time.current.strftime("%Y-%m-%d %H:%M:%S") } # 日時
  ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!)
  config.log_level = :debug
  config.active_storage.logger = Logger.new(STDOUT)
  config.active_storage.logger.level = Logger::DEBUG

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  config.cache_store = :solid_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  config.active_job.queue_adapter = :solid_queue
  config.solid_queue.connects_to = { database: { writing: :queue } }

  # メール送信設定
  config.action_mailer.perform_deliveries = true
  config.action_mailer.raise_delivery_errors = true

  # AWS SESを使用する場合
  config.action_mailer.delivery_method = :ses

  # Set host to be used by links generated in mailer templates.
  config.action_mailer.default_url_options = {
    host: "localhost:3000",
    protocol: "http"
  }

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # Enable DNS rebinding protection and other `Host` header attacks.
  # config.hosts = [
  #   "example.com",     # Allow requests from example.com
  #   /.*\.example\.com/ # Allow requests from subdomains like `www.example.com`
  # ]
  #
  # Skip DNS rebinding protection for the default health check endpoint.
  # config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
  config.active_job.queue_adapter = :async

  # CORS configuration for development (matching production pattern)
  config.middleware.insert_before 0, Rack::Cors do
    allow do
      origins "http://localhost:3000", "http://127.0.0.1:3000"
      resource "*",
               headers: :any,
               methods: [ :get, :post, :put, :patch, :delete, :options, :head ],
               credentials: true
    end
  end if defined?(Rack::Cors)

  config.assets.js_compressor = :uglifier
  config.assets.compile = true
  config.assets.digest = true

  config.active_storage.variant_processor = :mini_magick
  config.active_storage.video_preview_arguments = {
    input_options: [ "-ss", "00:00:01.000" ],
    output_options: [ "-vframes", "1" ]
  }

  config.public_file_server.enabled = true
end
