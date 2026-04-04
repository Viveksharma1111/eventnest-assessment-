class UserMailer < ApplicationMailer
  def event_cancelled(user, event)
    @event = event
    mail(to: user.email, subject: "Event cancelled: #{event.title}") do |format|
      format.text { render plain: "Your event #{event.title} has been cancelled." }
    end
  end

  def event_created(user, event)
    @event = event
    mail(to: user.email, subject: "Event created: #{event.title}") do |format|
      format.text { render plain: "Your event #{event.title} was created." }
    end
  end

  def order_confirmation(user, order)
    @order = order
    mail(to: user.email, subject: "Order received: #{order.confirmation_number}") do |format|
      format.text { render plain: "We received your order #{order.confirmation_number}." }
    end
  end

  def order_cancelled(user, order)
    @order = order
    mail(to: user.email, subject: "Order cancelled: #{order.confirmation_number}") do |format|
      format.text { render plain: "Your order #{order.confirmation_number} was cancelled." }
    end
  end

  def order_confirmed(user, order)
    @order = order
    mail(to: user.email, subject: "Order confirmed: #{order.confirmation_number}") do |format|
      format.text { render plain: "Your order #{order.confirmation_number} is confirmed." }
    end
  end
end
