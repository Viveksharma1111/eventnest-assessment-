require "rails_helper"

RSpec.describe Api::V1::EventsController, type: :request do
  let(:organizer) { create(:user, :organizer) }
  let(:attendee) { create(:user) }

  def auth_headers(user)
    token = user.generate_jwt
    { "Authorization" => "Bearer #{token}" }
  end

  describe "GET /api/v1/events" do
    it "returns published upcoming events" do
      create(:event, status: "published", starts_at: 1.week.from_now, ends_at: 1.week.from_now + 3.hours)
      create(:event, status: "draft", starts_at: 2.weeks.from_now, ends_at: 2.weeks.from_now + 3.hours)

      get "/api/v1/events"

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)
      expect(data.length).to eq(1)
    end

    it "includes bookmark_count for the owning organizer only" do
      owned_event = create(:event, user: organizer, status: "published", starts_at: 1.week.from_now, ends_at: 1.week.from_now + 3.hours)
      create(:bookmark, event: owned_event)

      get "/api/v1/events", headers: auth_headers(organizer)

      data = JSON.parse(response.body)
      expect(data.first["bookmark_count"]).to eq(1)
    end

    it "does not include bookmark_count for attendees" do
      event = create(:event, user: organizer, status: "published", starts_at: 1.week.from_now, ends_at: 1.week.from_now + 3.hours)
      create(:bookmark, event: event)

      get "/api/v1/events", headers: auth_headers(attendee)

      data = JSON.parse(response.body)
      expect(data.first).not_to have_key("bookmark_count")
    end
  end

  describe "GET /api/v1/events/:id" do
    it "includes bookmark_count for the owning organizer" do
      event = create(:event, user: organizer)
      create_list(:bookmark, 2, event: event)

      get "/api/v1/events/#{event.id}", headers: auth_headers(organizer)

      data = JSON.parse(response.body)
      expect(response).to have_http_status(:ok)
      expect(data["bookmark_count"]).to eq(2)
    end

    it "does not include bookmark_count for attendees" do
      event = create(:event, user: organizer)
      create(:bookmark, event: event)

      get "/api/v1/events/#{event.id}", headers: auth_headers(attendee)

      data = JSON.parse(response.body)
      expect(data).not_to have_key("bookmark_count")
    end
  end

  describe "POST /api/v1/events" do
    let(:event_params) do
      {
        event: {
          title: "Test Event",
          description: "A test event",
          venue: "Test Venue, Mumbai",
          starts_at: 1.week.from_now,
          ends_at: 1.week.from_now + 3.hours,
          category: "conference"
        }
      }
    end

    it "allows an organizer to create an event" do
      post "/api/v1/events", params: event_params, headers: auth_headers(organizer)

      expect(response).to have_http_status(:created)
    end

    it "forbids an attendee from creating an event" do
      post "/api/v1/events", params: event_params, headers: auth_headers(attendee)

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)).to eq("error" => "Forbidden")
    end
  end

  describe "PUT /api/v1/events/:id" do
    it "allows the owning organizer to update an event" do
      event = create(:event, user: organizer)

      put "/api/v1/events/#{event.id}",
        params: { event: { title: "Updated Title" } },
        headers: auth_headers(organizer)

      expect(response).to have_http_status(:ok)
    end

    it "forbids another organizer from updating an event" do
      other_organizer = create(:user, :organizer)
      event = create(:event, user: organizer)

      put "/api/v1/events/#{event.id}",
        params: { event: { title: "Updated Title" } },
        headers: auth_headers(other_organizer)

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)).to eq("error" => "Forbidden")
    end

    it "forbids an attendee from updating an event" do
      event = create(:event, user: organizer)

      put "/api/v1/events/#{event.id}",
        params: { event: { title: "Updated Title" } },
        headers: auth_headers(attendee)

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)).to eq("error" => "Forbidden")
    end
  end

  describe "DELETE /api/v1/events/:id" do
    it "allows the owning organizer to delete an event" do
      event = create(:event, user: organizer)

      delete "/api/v1/events/#{event.id}", headers: auth_headers(organizer)

      expect(response).to have_http_status(:no_content)
    end

    it "forbids an attendee from deleting an event" do
      event = create(:event, user: organizer)

      delete "/api/v1/events/#{event.id}", headers: auth_headers(attendee)

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)).to eq("error" => "Forbidden")
    end
  end
end
