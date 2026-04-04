module Api
  module V1
    class TicketTiersController < ApplicationController
      skip_before_action :authenticate_user!, only: [:index]
      before_action :set_event
      before_action :set_ticket_tier, only: [:update, :destroy]

      def index
        render json: @event.ticket_tiers.order(:price)
      end

      def create
        ticket_tier = @event.ticket_tiers.build(ticket_tier_params)

        if ticket_tier.save
          render json: ticket_tier, status: :created
        else
          render json: { errors: ticket_tier.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def update
        if @ticket_tier.update(ticket_tier_params)
          render json: @ticket_tier
        else
          render json: { errors: @ticket_tier.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def destroy
        @ticket_tier.destroy
        head :no_content
      end

      private

      def set_event
        @event = Event.find(params[:event_id])
      end

      def set_ticket_tier
        @ticket_tier = @event.ticket_tiers.find(params[:id])
      end

      def ticket_tier_params
        params.require(:ticket_tier).permit(:name, :price, :quantity, :sold_count, :sales_start, :sales_end)
      end
    end
  end
end
