module Api
  module V1
    class BookmarksController < ApplicationController
      before_action :authorize_attendee!
      before_action :set_event, only: [:create, :destroy]

      def index
        bookmarks = current_user.bookmarks.includes(:event).order(created_at: :desc)

        render json: bookmarks.map { |bookmark| bookmark_payload(bookmark) }
      end

      def create
        bookmark = current_user.bookmarks.build(event: @event)

        if bookmark.save
          render json: bookmark_payload(bookmark), status: :created
        else
          render json: { errors: bookmark.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def destroy
        bookmark = current_user.bookmarks.find_by(event: @event)

        unless bookmark
          render json: { error: "Bookmark not found" }, status: :not_found
          return
        end

        bookmark.destroy
        head :no_content
      end

      private

      def authorize_attendee!
        return if current_user&.attendee?

        render json: { error: "Forbidden" }, status: :forbidden
      end

      def set_event
        @event = Event.find(params[:event_id])
      end

      def bookmark_payload(bookmark)
        {
          id: bookmark.id,
          event_id: bookmark.event_id,
          created_at: bookmark.created_at,
          event: {
            id: bookmark.event.id,
            title: bookmark.event.title,
            description: bookmark.event.description,
            venue: bookmark.event.venue,
            city: bookmark.event.city,
            starts_at: bookmark.event.starts_at,
            ends_at: bookmark.event.ends_at,
            status: bookmark.event.status,
            category: bookmark.event.category
          }
        }
      end
    end
  end
end
