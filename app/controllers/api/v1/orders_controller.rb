module Api
  module V1
    class OrdersController < ApplicationController
      before_action :set_order, only: [:show, :cancel]

      def index
        render json: current_user.orders.includes(:order_items, :payment).recent.as_json(include: [:order_items, :payment])
      end

      def show
        render json: @order.as_json(include: [:order_items, :payment])
      end

      def create
        event = Event.find(order_params[:event_id])
        order = current_user.orders.build(event: event)

        ActiveRecord::Base.transaction do
          Array(params[:items]).each do |item_params|
            tier = event.ticket_tiers.find(item_params[:ticket_tier_id])
            order.order_items.build(
              ticket_tier: tier,
              quantity: item_params[:quantity].to_i,
              unit_price: tier.price
            )
          end

          order.save!
        end

        render json: order.as_json(include: [:order_items, :payment]), status: :created
      rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotFound => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      def cancel
        @order.cancel!
        render json: @order
      end

      private

      def set_order
        @order = current_user.orders.find(params[:id])
      end

      def order_params
        params.require(:order).permit(:event_id)
      end
    end
  end
end
