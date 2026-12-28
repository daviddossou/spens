# frozen_string_literal: true

require "rails_helper"

RSpec.describe Middleware::RejectMalformedForm, type: :request do
  it "answers 400 to a multipart part tagged with a UTF-16 charset" do
    body = [
      "--b", "Content-Disposition: form-data; name=\"a[b]\"", "Content-Type: text/plain; charset=utf-16le", "", "x", "--b--", ""
    ].join("\r\n")

    post "/users/sign_in", params: body, headers: { "CONTENT_TYPE" => "multipart/form-data; boundary=b" }

    expect(response).to have_http_status(:bad_request)
  end

  it "answers 400 to a multipart request with an empty body and no content length" do
    env = Rack::MockRequest.env_for("/users/sign_in", method: "POST", input: "",
                                                      "CONTENT_TYPE" => "multipart/form-data; boundary=b")
    env.delete("CONTENT_LENGTH")

    status, = described_class.new(->(_env) { [ 200, {}, [] ] }).call(env)

    expect(status).to eq(400)
  end
end
