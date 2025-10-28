# frozen_string_literal: true

require "rmagick"

module FoundryMap
  # Wrapper around RMagick that mirrors the original TileComposer::Graphic interface.
  #
  # Notes:
  # - Methods that *alter* the image support `flatten:`. If true, mutate and return self.
  #   Otherwise, return a new FoundryMap::Graphic with the result (original remains unchanged).
  # - Methods that accept a "graphic" input will accept:
  #     - String file path
  #     - Magick::Image
  #     - FoundryMap::Graphic
  #
  class Graphic
    # -- Construction / coercion ------------------------------------------------

    attr_reader :image

    # @param image [String, Magick::Image, FoundryMap::Graphic, nil]
    def initialize(image: nil)
      self.image = (image || Magick::Image.new(1, 1) { |im| im.background_color = "transparent" })
    end

    # Setter with coercion rules (String => read, Graphic => its image, Image => as is)
    # @param value [String, Magick::Image, FoundryMap::Graphic]
    def image=(value)
      @image = coerce_to_image(value)
    end

    # Make a deep copy of the object + image.
    # @return [FoundryMap::Graphic]
    def clone
      self.class.new(image: @image.copy)
    end

    # -- Basic IO ---------------------------------------------------------------

    # Load an image file, discarding the current image.
    # @param file_name [String]
    def load_image(file_name)
      self.image = read_image(file_name)
      nil
    end

    # Write current image to a file.
    # @param file_name [String]
    def save_image(file_name)
      @image.write(file_name)
      nil
    end

    # -- Composition ------------------------------------------------------------

    # Composite another image on top of this image.
    #
    # @param graphic [String, Magick::Image, FoundryMap::Graphic] (required)
    # @param x [Numeric] default 0
    # @param y [Numeric] default 0
    # @param compose [String, Symbol, Integer] default 'Over'
    #   Accepts ImageMagick composite operators by name, e.g. 'Over', 'Multiply', 'CopyOpacity', 'DstOver'
    #   or a Magick::CompositeOperator constant.
    # @param mask [Hash,nil] Mask parameters applied to the source before composing (see #apply_mask)
    # @param opacity [Numeric] 0..100 overall opacity applied after any mask. Defaults to 100.
    # @param flatten [Boolean] If true, mutate self; else return a new Graphic.
    # @param options [Hash] Extra options currently unused (placeholder for parity).
    #
    # @return [FoundryMap::Graphic]
    def composite(graphic:, x: 0, y: 0, compose: "Over", mask: nil, opacity: 100, flatten: false, **_options)
      src = coerce_graphic(graphic).clone

      # Apply mask to the *source* before compositing, if provided.
      if mask.is_a?(Hash)
        # mask keys: graphic:, use_alpha:, negate:, feather:
        src.apply_mask(**mask.merge(flatten: true))
      end

      base = @image.copy
      layer = src.image.copy

      # Compose src over base using chosen operator.
      comp_op = coerce_compose_operator(compose)
      result = base.composite(layer, x.to_i, y.to_i, comp_op)

      # Apply overall opacity, while preserving existing alpha/compose choice:
      # Multiply the layer's opacity and re-composite to respect pre-existing transparency.
      if opacity < 100
        result = apply_overall_opacity(base, layer, x.to_i, y.to_i, comp_op, opacity)
      end

      return flatten ? _flatten(result) : self.class.new(image: result)
    end

    # -- Emboss / bump-map generation ------------------------------------------

    # Turn the image into a bump map suitable for lighting composites.
    #
    # @param theta [Numeric] light direction (deg), 0 = +x to -x, CCW positive. Default 120.
    # @param blur [Numeric] Gaussian blur sigma before shading. Default 2.
    # @param contrast [Numeric] 0..20, tightness of highlights. Default 5.
    # @param mix [Numeric] 0..100, distance from mid grey. Default 90.
    # @param valley_darken [Numeric] 0..100, additional darkening of valleys. Default 0.
    # @param valley_blur [Numeric] blur for valley effect. Default 5.
    # @param flatten [Boolean] mutate if true, else return new object. Default false.
    #
    # @return [FoundryMap::Graphic]
    def emboss(theta: 120, blur: 2, contrast: 5, mix: 90, valley_darken: 0, valley_blur: 5, flatten: false)
      img = @image.copy

      img.virtual_pixel_method = Magick::TileVirtualPixelMethod
      img = img.blur_image(0, blur) if blur && blur > 0

      # Shade: geometry "#{theta}x21.78", gray: true
      img = img.shade(true, theta, 21.78)

      # Contrast stretch to full dynamic range (equivalent to "0%")
      img = img.contrast_stretch_channel(0.0)

      # Sigmoidal contrast around mid-gray (QuantumRange/2)
      midpoint = 0.5 * Magick::QuantumRange
      img = img.sigmoidal_contrast_channel(true, contrast, midpoint)

      # Move towards mid-gray using colorize on 'gray50'
      if mix < 100
        # IM "Colorize" with opacity as string percent. In RMagick, colorize takes fractions 0..1.
        frac = ((100 - mix).to_f / 100.0)
        img = img.colorize(frac, frac, frac, "gray50") # RGB fractions; using gray50 as in Perl
      end

      if valley_darken && valley_darken > 0
        mask = @image.copy
        mask.virtual_pixel_method = Magick::TileVirtualPixelMethod
        mask = mask.negate
        mask = mask.blur_image(0, valley_blur) if valley_blur && valley_blur > 0

        # Darken image (uniform)
        dark = @image.copy
        dark = dark.colorize(1.0, 1.0, 1.0, "black")

        # Reduce darken strength
        frac = (valley_darken.to_f / 100.0)
        dark_masked = composite_with_mask(img, dark, mask, Magick::OverlayCompositeOp, opacity_percent: (valley_darken.to_i))
        img = dark_masked
      end

      flatten ? _flatten(img) : self.class.new(image: img)
    end

    # -- Masking ----------------------------------------------------------------

    # Apply a mask image to current image's alpha (output is always RGBA).
    #
    # @param graphic [String, Magick::Image, FoundryMap::Graphic] mask image
    # @param use_alpha [Boolean] If true, derive mask from mask's alpha channel.
    # @param negate [Boolean] If true, invert mask.
    # @param feather [Numeric] blur (sigma) for mask softening.
    # @param flatten [Boolean] mutate if true, else return new object.
    #
    # @return [FoundryMap::Graphic]
    def apply_mask(graphic:, use_alpha: false, negate: false, feather: 0, flatten: false)
      mask_im = coerce_graphic(graphic).image.copy

      if use_alpha
        mask_im = extract_alpha(mask_im)
        mask_im = mask_im.negate
      else
        # No alpha: ensure fully-opaque alpha baseline (treat mask luminance as given)
        # We purposefully leave color channels as they are and force alpha off to a known state
        # because we'll use CopyOpacity later.
        mask_im = mask_im.alpha(Magick::DeactivateAlphaChannel)
      end

      mask_im = mask_im.negate if negate
      mask_im = mask_im.blur_image(0, feather) if feather && feather > 0

      # Combined mask = existing alpha (inverted to match Perl) MULTIPLY new mask
      existing = extract_alpha(@image).negate
      combined = existing.composite(mask_im, 0, 0, Magick::MultiplyCompositeOp)

      # Copy combined mask into result alpha
      result = @image.copy
      result = result.composite(combined, 0, 0, Magick::CopyOpacityCompositeOp)

      flatten ? _flatten(result) : self.class.new(image: result)
    end

    # -- Drop shadow ------------------------------------------------------------

    # Generate and add a drop shadow from the image's alpha channel.
    #
    # @param blur [Numeric] blur sigma for shadow edge. Default 5.
    # @param enlarge [Numeric] how much to expand the mask before contrast. Default 10.
    # @param offset_x [Numeric] x-offset of the shadow
    # @param offset_y [Numeric] y-offset of the shadow
    # @param opacity [Numeric] 0..100 opacity of the shadow. Default 80.
    # @param shadow_colour [String] color name, default 'black'. Ignored if shadow_graphic provided.
    # @param shadow_graphic [String, Magick::Image, FoundryMap::Graphic, nil] optional texture for shadow
    # @param shadow_only [Boolean] return only shadow, not original
    # @param flatten [Boolean] mutate if true, else return new object
    #
    # @return [FoundryMap::Graphic]
    def drop_shadow(blur: 5, enlarge: 10, offset_x: 0, offset_y: 0, opacity: 80,
                    shadow_colour: "black", shadow_graphic: nil, shadow_only: false, flatten: false)
      orig = @image

      # Shadow graphic (texture) source
      sg =
        if shadow_graphic
          coerce_graphic(shadow_graphic).clone
        else
          sized = orig.copy
          sized = sized.colorize(1.0, 1.0, 1.0, shadow_colour)
          self.class.new(image: sized)
        end

      # Build shadow mask from alpha
      sm = extract_alpha(orig).negate
      sm.virtual_pixel_method = Magick::EdgeVirtualPixelMethod
      sm = sm.blur_image(0, enlarge) if enlarge && enlarge > 0
      sm = sm.sigmoidal_contrast_channel(true, 100, 0.2 * Magick::QuantumRange)

      # Reduce shadow strength (towards transparent)
      if opacity < 100
        # Blend towards black using colorize on the mask (mirroring Perl's Colorize)
        # (Darken = lower mask values -> more transparent when used as alpha)
        frac = ((100 - opacity).to_f / 100.0)
        sm = sm.colorize(frac, frac, frac, "black")
      end

      # Apply mask to shadow texture
      shadow_img = sg.apply_mask(graphic: sm, feather: blur, flatten: true).image

      # If offset, place on a transparent layer of the same size
      if offset_x != 0 || offset_y != 0
        m = _matching_layer
        m = m.composite(graphic: self.class.new(image: shadow_img), x: offset_x, y: offset_y, flatten: false)
        shadow_img = m.image
      end

      if shadow_only
        return flatten ? _flatten(shadow_img) : self.class.new(image: shadow_img)
      end

      # Put the shadow "under" the original (DstOver)
      result = @image.composite(shadow_img, 0, 0, Magick::DstOverCompositeOp)
      flatten ? _flatten(result) : self.class.new(image: result)
    end

    # -- Cut shape --------------------------------------------------------------

    # Create a new textured shape from the current image using Draw primitives.
    #
    # @param primitive [String] ImageMagick primitive name (e.g., 'Polygon', 'RoundRectangle')
    # @param points [Array<Array(Numeric, Numeric)>] control points
    # @param fixed_points [Array<Array(Numeric, Numeric)>] additional points appended (e.g., rx,ry for RoundRectangle)
    # @param border [Numeric] extra border padding (pixels). Default 3.
    # @param edge_colour [String,nil] stroke color for edge; if nil, no stroke.
    # @param flatten [Boolean] mutate if true, else return new object
    #
    # @return [FoundryMap::Graphic]
    def cut_shape(primitive:, points:, fixed_points: [], border: 3, edge_colour: nil, flatten: false)
        _assert_points_array(points)
        raise ArgumentError, "The points array must contain at least one entry." if points.empty?
        _assert_points_array(fixed_points)

        target_pts, normalised_bounds, _offset = _normalised_bounds(points, border)
        texture_bounds = _bounding_rect(points, border)

        tx_crop = @image.copy
        tx_crop.crop!(*_arrayref_to_geom(texture_bounds))

        # normalised_bounds is [[0,0],[w,h]] after normalization
        w = normalised_bounds[1][0].round
        h = normalised_bounds[1][1].round
        shape_im = _image_rect(w, h)

        draw = Magick::Draw.new
        draw.fill_pattern = tx_crop
        draw.stroke(edge_colour) if edge_colour

        prim = primitive.to_s.downcase

        case prim
        when "rectangle"
            if target_pts.length < 2
            raise ArgumentError, "Rectangle requires two points [[x1,y1],[x2,y2]]"
            end
            x1, y1 = target_pts[0]
            x2, y2 = target_pts[1]
            draw.rectangle(x1.to_f, y1.to_f, x2.to_f, y2.to_f)

        when "roundrectangle", "round_rectangle", "round-rectangle"
            if target_pts.length < 2
            raise ArgumentError, "RoundRectangle requires two points [[x1,y1],[x2,y2]]"
            end
            x1, y1 = target_pts[0]
            x2, y2 = target_pts[1]
            rx, ry = (fixed_points.first || [0, 0])
            draw.roundrectangle(x1.to_f, y1.to_f, x2.to_f, y2.to_f, rx.to_f, ry.to_f)

        else
            # Generic path: build a single primitive string like "Polygon x1,y1 x2,y2 ..."
            prim_points = _impoints_string([*target_pts, *fixed_points])
            draw.primitive("#{primitive} #{prim_points}")
        end

        draw.draw(shape_im)

        result = shape_im
        flatten ? _flatten(result) : self.class.new(image: result)
    end

    # -- Private helpers --------------------------------------------------------

    private

    # "x1,y1 x2,y2 ..."
    def _impoints_string(points)
    points.map { |(x, y)| "#{x},#{y}" }.join(" ")
    end


    # Coerce an arbitrary value to a FoundryMap::Graphic
    def coerce_graphic(value)
      return value if value.is_a?(self.class)
      self.class.new(image: value)
    end

    # Coerce to Magick::Image
    def coerce_to_image(value)
      case value
      when String then read_image(value)
      when Magick::Image then value
      when self.class then value.image
      when Magick::ImageList then value.first
      else
        raise ArgumentError, "Unsupported image type: #{value.class}"
      end
    end

    def read_image(path)
      Magick::Image.read(path).first
    rescue => e
      raise ArgumentError, "Failed to read image '#{path}': #{e.message}"
    end

    # Convert string/symbol/const to Magick::CompositeOperator
    def coerce_compose_operator(op)
      return op if op.is_a?(Integer) # assume Magick::XXXCompositeOp
      name = op.to_s
      const = "#{name}CompositeOp"
      if Magick.const_defined?(const)
        Magick.const_get(const)
      else
        raise ArgumentError, "Unknown compose operator: #{op}"
      end
    end

    # Apply *overall* opacity to a layer while preserving its existing alpha and compose it.
    # Approach mirrors your Perl pipeline by constructing a multiplicative mask.
    def apply_overall_opacity(base, layer, x, y, comp_op, opacity_percent)
      # Start with the already-composited result, to respect compose choice,
      # then rebuild alpha via multiplicative mask and re-apply over base.
      result_layer = base.copy
      result_layer = result_layer.composite(layer, x, y, comp_op)

      w = result_layer.columns
      h = result_layer.rows

      # temp mask: uniform gray opacity%
      temp_mask = Magick::Image.new(w, h) { |im| im.background_color = "gray(#{opacity_percent}%)" }
      temp_mask.alpha(Magick::DeactivateAlphaChannel)

      combined_mask = extract_alpha(result_layer).negate
      combined_mask = combined_mask.composite(temp_mask, 0, 0, Magick::MultiplyCompositeOp)
      combined_mask.alpha(Magick::DeactivateAlphaChannel)

      # Copy combined opacity back into result_layer, then over original base.
      result_layer = result_layer.composite(combined_mask, 0, 0, Magick::CopyOpacityCompositeOp)
      base.composite(result_layer, 0, 0, Magick::OverCompositeOp)
    end

    # Composite 'overlay' with 'mask' guiding opacity (like CopyOpacity with pre-blur etc.)
    def composite_with_mask(base_img, overlay_img, mask_img, compose_op, opacity_percent: 100)
      overlay = overlay_img.copy

      if opacity_percent < 100
        # Multiply mask by uniform gray
        w = mask_img.columns
        h = mask_img.rows
        temp_mask = Magick::Image.new(w, h) { |im| im.background_color = "gray(#{opacity_percent}%)" }
        mask2 = mask_img.composite(temp_mask, 0, 0, Magick::MultiplyCompositeOp)
        mask2.alpha(Magick::DeactivateAlphaChannel)
        mask_img = mask2
      end

      # Apply mask as alpha to overlay
      overlay = overlay.composite(mask_img, 0, 0, Magick::CopyOpacityCompositeOp)

      # Compose onto base
      base_img.composite(overlay, 0, 0, compose_op)
    end

    # Extract alpha channel as grayscale image.
    def extract_alpha(img)
      if img.respond_to?(:alpha_extract)
        img.alpha_extract
      else
        # Fallback: separate_channel returns an Image with the specified channel isolated
        # (RMagick 4+) or a new ImageList earlier; coerce to a single Image.
        sep = img.separate_channel(Magick::AlphaChannel)
        sep.is_a?(Magick::ImageList) ? sep.first : sep
      end
    end

    # Ensure alpha exists and is "off" (opaque) — helper to mimic Perl "Set(alpha=>'Off')"
    def matte_reset!(img = nil)
      i = (img || @image).copy
      i.alpha(Magick::DeactivateAlphaChannel)
      i
    end

    # Mutate `self` image to a new one
    def _flatten(new_image)
      self.image = new_image
      self
    end

    # A transparent image the same size as @image
    def _matching_layer
      w = @image.columns
      h = @image.rows
      self.class.new(image: _image_rect(w, h))
    end

    # --- Geometry & conversion utils (ported from Perl) -----------------------

    def _assert_points_array(points)
      raise ArgumentError, "Points must be an array of [x,y] pairs" unless points.is_a?(Array)
      points.each { |pt| _assert_point(pt) }
    end

    def _assert_point(pt)
      ok = pt.is_a?(Array) && pt.size == 2 && pt[0].is_a?(Numeric) && pt[1].is_a?(Numeric)
      raise ArgumentError, "A point must be [x,y] numeric pair, got: #{pt.inspect}" unless ok
    end

    # Returns [centralised_points, bounds_rect, offset_for_rect]
    # bounds_rect is [[minx,miny],[maxx,maxy]] in local coords
    def _normalised_bounds(points, border = 0)
      bounds = _bounding_rect(points, border)
      off_x = bounds[0][0]
      off_y = bounds[0][1]
      [ _offset_points(points, [-off_x, -off_y]),
        _offset_points(bounds,  [-off_x, -off_y]),
        [off_x, off_y] ]
    end

    # Returns bounding rect [[minx,miny],[maxx,maxy]] with optional border
    def _bounding_rect(points, border = 0)
      xs = points.map { |p| p[0] }
      ys = points.map { |p| p[1] }
      min_x, max_x = xs.min, xs.max
      min_y, max_y = ys.min, ys.max
      [[min_x - border, min_y - border], [max_x + border, max_y + border]]
    end

    # Converts [[x1,y1],[x2,y2]] to [x, y, w, h] for crop/new
    def _arrayref_to_geom(rect)
      x = rect[0][0].round
      y = rect[0][1].round
      w = (rect[1][0] - rect[0][0]).round
      h = (rect[1][1] - rect[0][1]).round
      [x, y, w, h]
    end

    def _offset_points(points, offset)
      ox, oy = offset
      points.map { |(x, y)| [x + ox, y + oy] }
    end

    # Turn [[x,y], ...] + any trailing fixed points into Draw#points args
    def _points_to_draw_args(points)
      points.flatten.map(&:to_f)
    end

    # Create a transparent image of size (w,h)
    def _image_rect(w, h, fill = "transparent")
    Magick::Image.new(w.to_i, h.to_i) { |im| im.background_color = fill }
                .tap { |im| im.alpha(Magick::ActivateAlphaChannel) }
    end
  end
end
