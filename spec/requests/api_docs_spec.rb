require 'rails_helper'

RSpec.describe 'API description', type: :request do
  around do |example|
    enabled = Rails.configuration.x.api_docs_enabled
    example.run
  ensure
    Rails.configuration.x.api_docs_enabled = enabled
    Rails.application.reload_routes!
  end

  { true => :ok, false => :not_found }.each do |enabled, status|
    it "controls route and menu entry together when #{enabled}" do
      Rails.configuration.x.api_docs_enabled = enabled
      Rails.application.reload_routes!
      get '/api-docs/v1/swagger.yaml'
      expect(response).to have_http_status(status)
      get '/about'
      expect(Nokogiri::HTML(response.body).css('a[href="/api-docs"]').any?).to be(enabled)
    end
  end
end
