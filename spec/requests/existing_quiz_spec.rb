require 'rails_helper'

RSpec.describe "Creating a quiz", type: :request do
  let(:teacher) { create(:user, role: "teacher", confirmed_at: Time.current) }
  let(:course) { create(:course, teacher: teacher) }

  def log_in(user)
    post attempt_login_sessions_path, params: { email: user.email, password: "password" }
  end

  before { log_in(teacher) }

  context "when the course already has a quiz" do
    let!(:quiz) { create(:quiz, course: course, title: "Original") }

    before do
      create(:question, quiz: quiz)
      create(:quiz_participation, quiz: quiz)
    end

    def expect_quiz_untouched
      expect(response).to redirect_to(dashboard_course_quizzes_path(course))
      expect(flash[:alert]).to eq(I18n.t("quizzes.create.already_exists"))
      expect(Quiz.where(course: course)).to contain_exactly(quiz)
      expect(quiz.questions.count).to eq(1)
      expect(quiz.quiz_participations.count).to eq(1)
    end

    it "keeps the quiz when the new page is opened" do
      get new_course_quiz_path(course)
      expect_quiz_untouched
    end

    it "keeps the quiz when another one is submitted" do
      post course_quizzes_path(course), params: { quiz: { title: "Replacement" } }
      expect_quiz_untouched
    end
  end

  it "still creates the first quiz" do
    get new_course_quiz_path(course)
    expect(response).to have_http_status(:success)

    post course_quizzes_path(course), params: { quiz: { title: "First" } }
    expect(course.reload.quiz.title).to eq("First")
  end
end
