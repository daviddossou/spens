# frozen_string_literal: true

module Middleware
  # Rack parses form bodies lazily and raises on ones it can't handle (a multipart
  # part tagged charset=utf-16le, an empty multipart body...), which would otherwise
  # surface as a 500. Parse eagerly and answer 400 instead.
  class RejectMalformedForm
    def initialize(app)
      @app = app
    end

    def call(env)
      request = Rack::Request.new(env)
      request.POST if request.form_data? || request.parseable_data?
      @app.call(env)
    rescue Encoding::CompatibilityError, Rack::BadRequest
      [ 400, { "content-type" => "text/plain" }, [ "Bad Request" ] ]
    end
  end
end
