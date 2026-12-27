require 'rails_helper'

RSpec.describe "Sidekiq dashboard", type: :request do
  def log_in(user)
    post attempt_login_sessions_path, params: { email: user.email, password: "password" }
  end

  it "is hidden from guests" do
    [ "/sidekiq", "/sidekiq/queues", "/sidekiq/retries" ].each do |path|
      get path
      expect(response).to have_http_status(:not_found)
    end
  end

  %w[student teacher].each do |role|
    it "is hidden from a #{role}" do
      log_in(create(:user, role: role, confirmed_at: Time.current))

      get "/sidekiq"

      expect(response).to have_http_status(:not_found)
    end
  end

  it "is reachable by an admin until they sign out" do
    # Stand in for the dashboard itself, which needs a live Redis.
    allow(Sidekiq::Web).to receive(:call).and_return([ 200, {}, [ "dashboard" ] ])
    log_in(create(:user, :admin, confirmed_at: Time.current))

    get "/sidekiq"
    expect(response.body).to eq("dashboard")

    get attempt_logout_sessions_path
    get "/sidekiq"
    expect(response).to have_http_status(:not_found)
  end
end
