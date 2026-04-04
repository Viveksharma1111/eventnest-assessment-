module Api
  module V1
    class EventsController < ApplicationController
      skip_before_action :authenticate_user!, only: [:index, :show]
      before_action :authenticate_user_if_present!, only: [:index, :show]
      before_action :set_event, only: [:show, :update, :destroy]
      before_action :authorize_event_creation!, only: [:create]
      before_action :authorize_event_management!, only: [:update, :destroy]

      def index
        render json: Event.published.upcoming.order(:starts_at).map { |event| event_payload(event) }
      end

      def show
        render json: event_payload(@event)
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

      def event_payload(event)
        payload = {
          id: event.id,
          title: event.title,
          description: event.description,
          venue: event.venue,
          city: event.city,
          starts_at: event.starts_at,
          ends_at: event.ends_at,
          status: event.status,
          user_id: event.user_id,
          category: event.category,
          max_capacity: event.max_capacity,
          created_at: event.created_at,
          updated_at: event.updated_at
        }

        if current_user&.organizer? && event.user_id == current_user.id
          payload[:bookmark_count] = event.bookmark_count
        end

        payload
      end
    end
  end
end
