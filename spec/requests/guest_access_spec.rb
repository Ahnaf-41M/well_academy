require 'rails_helper'

RSpec.describe "Guest access", type: :request do
  let(:applicant) { create(:user, role: "student") }
  let(:course) do
    create(:course).tap do |course|
      course.display_picture.attach(io: StringIO.new("image"), filename: "picture.png", content_type: "image/png")
    end
  end

  before do
    %i[grad_certificate postgrad_certificate].each do |name|
      applicant.public_send(name).attach(io: StringIO.new("pdf"), filename: "#{name}.pdf", content_type: "application/pdf")
    end
  end

  it "does not expose the user list or teacher applications" do
    [ users_path, pending_users_path, user_path(id: applicant.id) ].each do |path|
      get path
      expect(response).to redirect_to(unauthorized_path)
      expect(response.body).not_to include(applicant.email)
    end
  end

  it "keeps public pages open" do
    [ root_path, course_path(id: course.id), course_reviews_path(course_id: course.id), new_user_path ].each do |path|
      get path
      expect(response).to have_http_status(:success)
    end
  end

  it "still allows signing up and confirming the account" do
    post users_path, params: { user: { name: "New", email: "new@example.com", password: "password", password_confirmation: "password" } }
    user = User.find_by!(email: "new@example.com")

    get confirmation_user_path(id: user.id, token: user.confirmation_token)

    expect(user.reload.confirmed_at).to be_present
  end
end
