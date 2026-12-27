class QuizzesController < ApplicationController
  before_action :set_course
  before_action :set_quiz, except: %i[dashboard index new create]
  before_action :set_question, only: %i[show submit]
  before_action :set_exam_quiz, only: %i[start]
  before_action :keep_existing_quiz, only: %i[new create]
  before_action :update_quiz_marks, only: %i[show create update destroy]

  load_and_authorize_resource :course, except: [ :dashboard, :start, :submit ]
  load_and_authorize_resource :quizzes, through: :course, except: [ :dashboard, :start, :submit ]

  def dashboard
    authorize! :dashboard, @course
  end

  def start
    payment = Payment.find_by(user_id: current_user.id, course_id: @course.id)
    if payment.nil?
      redirect_to unauthorized_path
    end
  end

  def submit
    authorize! :submit, @quiz

    @quiz_submission = params[:exam_quiz_questions]
    @marks = Hash.new
    @selected_answers = Hash.new
    @correct_answers = Hash.new
    @obtained_marks = 0

    @quiz_submission.each do |key, val|
      @selected_answers[val["id"]] = val["options"].values
                                                   .select { |option| option["is_correct"] == "1" }
                                                   .map { |option| option["option_text"] }
    end

    @questions.each do |question|
      @marks[question.id.to_s] = question.marks
      question.options.each do |hash|
        if hash["is_correct"] == "1"
          @correct_answers[question.id.to_s] ||= []
          @correct_answers[question.id.to_s] << hash["option_text"]
        end
      end
    end

    @selected_answers.each do |id, answers|
      if @correct_answers[id] == answers
        @obtained_marks += @marks[id].to_i
      end
    end

    @quiz_participation = QuizParticipation.new(
      student_id: current_user.id,
      quiz_id: @quiz.id,
      marks_obtained: @obtained_marks,
      total_marks: @quiz.total_marks,
      submitted_at: Time.now
    )

    if @quiz_participation.save
      redirect_to course_path(@course), notice: t("quizzes.submit.success")
    else
      # flash.now[:alert] = @quiz_participation.errors.full_messages
      flash.now[:alert] = t("quizzes.submit.error")
      render :start, status: :unprocessable_entity
    end
  end

  def index
    @quizzes = @course.quiz
    flash.now[:notice] = t("quizzes.index.no_quizzes") if @quizzes.blank?
  end

  def show
  end

  def new
    @quiz = @course.build_quiz
  end

  def create
    @quiz = @course.build_quiz(quiz_params)

    @quiz.total_marks ||= 0
    if @quiz.save
      redirect_to dashboard_course_quizzes_path(@course), notice: t("quizzes.create.success")
    else
      flash.now[:alert] = t("quizzes.create.failure")
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    authorize! :edit, @course
  end

  def update
    if @quiz.update(quiz_params)
      redirect_to course_quiz_path(@course), notice: t("quizzes.update.success")
    else
      # flash.now[:alert] = @quiz.errors.full_messages.join(", ")
      flash.now[:alert] = t("quizzes.create.failure")
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    if @quiz.destroy
      redirect_to dashboard_course_quizzes_path(@course), notice: t("quizzes.destroy.success")
    else
      flash.now[:alert] = t("quizzes.destroy.failure")
      render :show, status: :unprocessable_entity
    end
  end

  private

  def set_quiz
    @quiz = Quiz.find(params[:id])
    @quiz.save
  end

  def set_course
    @course = Course.find(params[:course_id])
  end

  # A course has one quiz, and build_quiz deletes the current one (with its
  # questions and results) as soon as it is called, even on GET /new.
  def keep_existing_quiz
    return if @course.quiz.nil?

    redirect_to dashboard_course_quizzes_path(@course), alert: t("quizzes.create.already_exists")
  end

  def set_question
    @questions = @quiz.questions
  end

  def set_exam_quiz
    @exam_quiz_questions = nil
    if @course.quiz.present?
      @exam_quiz_questions = @course.quiz.questions
      @exam_quiz_questions.each do |question|
        question.options.each do |option|
          option["is_correct"] = "0"
        end
      end
    end
  end

  def update_quiz_marks
    total_marks = 0
    @quiz && @quiz.questions.each do |question|
      total_marks += question.marks
    end
    @quiz&.total_marks = total_marks
  end

  def quiz_params
    params.require(:quiz).permit(:title, :total_marks)
  end
end
