class ApplicationController < ActionController::API
  before_action :authenticate_user!

  private

  def authenticate_user!
    header = request.headers["Authorization"]
    token = header&.split(" ")&.last

    begin
      decoded = JWT.decode(token, jwt_secret, true, algorithm: "HS256")
      @current_user = User.find(decoded[0]["user_id"])
    rescue JWT::DecodeError, ActiveRecord::RecordNotFound
      render json: { error: "Unauthorized" }, status: :unauthorized
    end
  end

  def current_user
    @current_user
  end

  def authenticate_user_if_present!
    token = bearer_token
    return unless token.present?

    begin
      decoded = JWT.decode(token, jwt_secret, true, algorithm: "HS256")
      @current_user = User.find(decoded[0]["user_id"])
    rescue JWT::DecodeError, ActiveRecord::RecordNotFound
      render json: { error: "Unauthorized" }, status: :unauthorized
    end
  end

  def jwt_secret
    Rails.application.credentials.secret_key_base.presence ||
      Rails.application.secret_key_base
  end

  def bearer_token
    request.headers["Authorization"]&.split(" ")&.last
  end
end
