require "json"

module Paperclip
  module Meta
    module Attachment
      def assign_attributes
        super
        assign_meta
      end

      def save
        if @queued_for_delete.any? && @queued_for_write.empty?
          instance_write(:meta, meta_encode({}))
        end
        super
      end

      def post_process_styles(*styles)
        super(*styles)
        assign_meta
      end

      # Use meta info for style if required
      def size(style = nil)
        style ? read_meta(style, :size) : super()
      end

      def height(style = default_style)
        read_meta style, :height
      end

      def width(style = default_style)
        read_meta style, :width
      end

      def aspect_ratio(style = default_style)
        width(style).to_f / height(style).to_f
      end

      # Return image dimesions ("WxH") for given style name. If style name not given,
      # return dimesions for default_style.
      def image_size(style = default_style)
        "#{width(style)}x#{height(style)}"
      end

      private

      def assign_meta
        return unless instance.respond_to?(:"#{name}_meta=")
        meta = populate_meta(@queued_for_write)
        return if meta == {}

        write_meta(meta)
      end

      def populate_meta(queue)
        meta = {}
        queue.each do |style, file|
          begin
            geo = Geometry.from_file file
            meta[style] = { width: geo.width.to_i, height: geo.height.to_i, size: file.size }
          rescue Paperclip::Errors::NotIdentifiedByImageMagickError
            meta[style] = {}
          end
        end
        meta
      end

      def write_meta(meta)
        merge_existing_meta_hash meta
        instance.send("#{name}_meta=", meta_encode(meta))
      end

      # Return meta data for given style
      def read_meta(style, item)
        if instance.respond_to?(:"#{name}_meta") && instance_read(:meta)
          if (meta = meta_decode(instance_read(:meta)))
            meta[style].is_a?(Hash) ? meta[style][item] : nil
          end
        end
      end

      # Return encoded metadata as a JSON String
      def meta_encode(meta)
        JSON.generate(meta)
      end

      # Return decoded metadata as a Hash with symbol keys. A stored value that
      # is not a JSON object, such as one written by Marshal in older versions,
      # reads as empty: it is never passed to Marshal.load.
      def meta_decode(meta)
        return {} if meta.blank?

        decoded = JSON.parse(meta, symbolize_names: true, create_additions: false)
        decoded.is_a?(Hash) ? decoded : {}
      rescue JSON::ParserError
        {}
      end

      # Retain existing meta values that will not be recalculated when
      # reprocessing a subset of styles
      def merge_existing_meta_hash(meta)
        return unless (original_meta = instance.send("#{name}_meta"))
        meta.reverse_merge! meta_decode(original_meta)
      end
    end
  end
end
