require "rails_helper"

RSpec.describe Api::V1::BookmarksController, type: :request do
  let(:organizer) { create(:user, :organizer) }
  let(:attendee) { create(:user) }
  let(:other_attendee) { create(:user) }
  let(:event) { create(:event, user: organizer) }

  def auth_headers(user)
    token = user.generate_jwt
    { "Authorization" => "Bearer #{token}" }
  end

  describe "POST /api/v1/events/:event_id/bookmark" do
    it "allows an attendee to bookmark an event" do
      post "/api/v1/events/#{event.id}/bookmark", headers: auth_headers(attendee)

      expect(response).to have_http_status(:created)
      expect(attendee.bookmarks.where(event: event)).to exist
    end

    it "rejects duplicate bookmarks" do
      create(:bookmark, user: attendee, event: event)

      post "/api/v1/events/#{event.id}/bookmark", headers: auth_headers(attendee)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["errors"]).to include("Event has already been taken")
    end

    it "forbids an organizer from bookmarking an event" do
      post "/api/v1/events/#{event.id}/bookmark", headers: auth_headers(organizer)

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)).to eq("error" => "Forbidden")
    end

    it "rejects unauthenticated requests" do
      post "/api/v1/events/#{event.id}/bookmark"

      expect(response).to have_http_status(:unauthorized)
      expect(JSON.parse(response.body)).to eq("error" => "Unauthorized")
    end
  end

  describe "DELETE /api/v1/events/:event_id/bookmark" do
    it "allows an attendee to remove a bookmark" do
      create(:bookmark, user: attendee, event: event)

      delete "/api/v1/events/#{event.id}/bookmark", headers: auth_headers(attendee)

      expect(response).to have_http_status(:no_content)
      expect(attendee.bookmarks.where(event: event)).not_to exist
    end

    it "returns not found when the bookmark does not exist" do
      delete "/api/v1/events/#{event.id}/bookmark", headers: auth_headers(attendee)

      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)).to eq("error" => "Bookmark not found")
    end
  end

  describe "GET /api/v1/bookmarks" do
    it "lists the current attendee bookmarks" do
      create(:bookmark, user: attendee, event: event)
      other_event = create(:event, user: organizer, title: "Other Event")
      create(:bookmark, user: other_attendee, event: other_event)

      get "/api/v1/bookmarks", headers: auth_headers(attendee)

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)
      expect(data.length).to eq(1)
      expect(data.first["event"]["id"]).to eq(event.id)
    end

    it "forbids organizers from listing bookmarks" do
      get "/api/v1/bookmarks", headers: auth_headers(organizer)

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)).to eq("error" => "Forbidden")
    end
  end
end
