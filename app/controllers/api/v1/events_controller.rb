module Api
  module V1
    class EventsController < ApplicationController
      skip_before_action :authenticate_user!, only: [:index, :show]
      before_action :set_event, only: [:show, :update, :destroy]
      before_action :authorize_event_creation!, only: [:create]
      before_action :authorize_event_management!, only: [:update, :destroy]

      def index
        render json: Event.published.upcoming.order(:starts_at)
      end

      def show
        render json: @event
      end

      def create
        event = current_user.events.build(event_params)

        if event.save
          render json: event, status: :created
        else
          render json: { errors: event.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def update
        if @event.update(event_params)
          render json: @event
        else
          render json: { errors: @event.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def destroy
        @event.destroy
        head :no_content
      end

      private

      def set_event
        @event = Event.find(params[:id])
      end

      def authorize_event_creation!
        return if current_user&.organizer? || current_user&.admin?

        render json: { error: "Forbidden" }, status: :forbidden
      end

      def authorize_event_management!
        return if current_user&.admin?
        return if current_user&.organizer? && @event.user_id == current_user.id

        render json: { error: "Forbidden" }, status: :forbidden
      end

      def event_params
        params.require(:event).permit(:title, :description, :venue, :city, :starts_at, :ends_at, :status, :category, :max_capacity)
      end
    end
  end
end
