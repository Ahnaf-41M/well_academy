require 'rails_helper'

# Signs in for real instead of stubbing current_user, so abilities are exercised.
RSpec.describe "User role permissions", type: :request do
  def log_in(user)
    post attempt_login_sessions_path, params: { email: user.email, password: "password" }
  end

  %w[student teacher].each do |role|
    context "when signed in as a #{role}" do
      let(:user) { create(:user, role: role, confirmed_at: Time.current) }
      let(:other) { create(:user, role: "student", confirmed_at: Time.current) }

      before { log_in(user) }

      it "cannot approve themselves as a teacher" do
        expect { post approve_teacher_user_path(user) }.not_to(change { user.reload.role })
        expect(response).to redirect_to(unauthorized_path)
      end

      it "cannot change their own role through the profile form" do
        expect { patch user_path(user), params: { user: { role: "admin" } } }.not_to(change { user.reload.role })
      end

      it "cannot approve someone else as a teacher" do
        expect { post approve_teacher_user_path(other) }.not_to(change { other.reload.role })
        expect(response).to redirect_to(unauthorized_path)
      end

      it "cannot reject teacher applications" do
        post reject_teacher_user_path(user)
        expect(response).to redirect_to(unauthorized_path)
      end

      it "cannot list users or pending teachers" do
        [ users_path, pending_users_path ].each do |path|
          get path
          expect(response).to redirect_to(unauthorized_path)
        end
      end

      it "can still view, edit and update their own account" do
        [ user_path(user), edit_user_path(user), become_teacher_user_path(user) ].each do |path|
          get path
          expect(response).to have_http_status(:success)
        end

        patch user_path(user), params: { user: { bio: "Updated" } }
        expect(user.reload.bio).to eq("Updated")
      end
    end
  end

  it "ignores a role chosen at sign-up" do
    details = { name: "New", email: "new@example.com", password: "password", password_confirmation: "password", role: "admin" }

    post users_path, params: { user: details }

    expect(User.find_by!(email: "new@example.com")).to be_student
  end

  it "lets an admin change a role, and keeps their own when the form has no role" do
    admin = create(:user, :admin, confirmed_at: Time.current)
    student = create(:user, role: "student")
    log_in(admin)

    patch user_path(student), params: { user: { role: "teacher" } }
    patch user_path(admin), params: { user: { bio: "Updated" } }

    expect(student.reload).to be_teacher
    expect(admin.reload).to be_admin
  end

  it "still lets a visitor sign up" do
    get new_user_path
    expect(response).to have_http_status(:success)

    details = { name: "New", email: "new@example.com", password: "password", password_confirmation: "password" }
    expect { post users_path, params: { user: details } }.to change(User, :count).by(1)
  end

  it "lets an admin approve a teacher" do
    student = create(:user, role: "student")
    log_in(create(:user, :admin, confirmed_at: Time.current))

    post approve_teacher_user_path(student)

    expect(student.reload).to be_teacher
  end
end
