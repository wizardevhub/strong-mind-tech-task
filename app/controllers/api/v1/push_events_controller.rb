module Api
  module V1
    class PushEventsController < ApplicationController
      def index
        rel = PushEvent.order(event_created_at: :desc)
        total = rel.count
        pages = total_pages_for(total)
        current = requested_page.clamp(1, [pages, 1].max)
        scoped = rel.offset((current - 1) * per_page).limit(per_page)
        items = scoped.map { |event| PushEventSerializer.render(event) }

        render json: {
          items: items,
          page: current,
          per_page: per_page,
          total_count: total,
          total_pages: pages
        }
      end

      private

      def requested_page
        p = params.fetch(:page, 1).to_i
        p < 1 ? 1 : p
      end

      def per_page
        raw =
          if params[:per_page].present?
            params[:per_page].to_i
          elsif params[:limit].present?
            params[:limit].to_i
          else
            25
          end
        raw = 25 if raw <= 0
        [raw, 100].min
      end

      def total_pages_for(total)
        return 1 if total.zero?

        (total + per_page - 1) / per_page
      end
    end
  end
end
