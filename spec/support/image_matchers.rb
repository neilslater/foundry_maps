# frozen_string_literal: true

# Namespace documenting the custom image-matcher support loaded below.
module ImageMatcherSupport; end

RSpec::Matchers.define :be_image_like do |expected|
  match do |actual|
    @threshold = @threshold.nil? ? 0.01 : validated_threshold(@threshold)
    @actual_img = normalized_image(actual)
    @expected_img = normalized_image(expected)

    if @actual_img.columns != @expected_img.columns || @actual_img.rows != @expected_img.rows
      @size_mismatch = true
      next false
    end

    calculate_rmse
    pass = @rmse.values.all? { |difference| difference <= @threshold }
    write_diagnostic_diff if !pass && @write_diff_to
    pass
  end

  chain :with_threshold do |value|
    @threshold = value
  end

  chain :write_diff_to do |path|
    @write_diff_to = path
  end

  failure_message do
    if @size_mismatch
      "image sizes differ: expected #{@expected_img.columns}x#{@expected_img.rows}, " \
        "got #{@actual_img.columns}x#{@actual_img.rows}"
    else
      message = "expected decoded images to be similar (all normalized RMSE values <= #{@threshold}), " \
                "but differences were #{formatted_rmse}"
      message += " (diff written to #{@write_diff_to})" if @write_diff_to && !@diff_write_error
      message += " (failed to write diff: #{@diff_write_error.message})" if @write_diff_to && @diff_write_error
      message
    end
  end

  failure_message_when_negated do
    "expected decoded images not to be similar (all normalized RMSE values <= #{@threshold}), " \
      "but differences were #{formatted_rmse}"
  end

  description do
    "be image-like (all normalized RGBA RMSE values <= #{@threshold || 0.01})"
  end

  def validated_threshold(value)
    unless value.is_a?(Numeric) && !value.is_a?(Complex)
      raise ArgumentError, 'image threshold must be a finite number in 0.0..1.0'
    end

    threshold = value.to_f
    return threshold if threshold.finite? && threshold.between?(0.0, 1.0)

    raise ArgumentError, 'image threshold must be a finite number in 0.0..1.0'
  end

  def normalized_image(value)
    image = coerce_to_image(value).copy
    image.colorspace = Magick::SRGBColorspace
    image
  end

  def coerce_to_image(value)
    case value
    when Magick::Image then value
    when FoundryMap::Graphic then value.image
    when String then Magick::Image.read(value).first
    else
      raise ArgumentError, "Unsupported image type for comparison: #{value.class}"
    end
  end

  def calculate_rmse
    pixel_count = @actual_img.columns * @actual_img.rows
    squared_sums = squared_channel_sums(rgba_channels(@actual_img), rgba_channels(@expected_img))
    channel_names = %i[red green blue alpha]
    channel_values = squared_sums.map { |sum| normalized_rmse(sum, pixel_count) }
    @rmse = channel_names.zip(channel_values).to_h
    @rmse[:total] = normalized_rmse(squared_sums.sum, pixel_count * 4)
  end

  def squared_channel_sums(actual_channels, expected_channels)
    actual_channels.zip(expected_channels).map do |actual, expected_values|
      actual.zip(expected_values).sum { |left, right| (left - right)**2 }
    end
  end

  def rgba_channels(image)
    rgb = image.export_pixels(0, 0, image.columns, image.rows, 'RGB')
    rgb_channels(rgb) << alpha_channel(image)
  end

  def rgb_channels(rgb)
    channels = [[], [], []]
    rgb.each_slice(3) do |red_sample, green_sample, blue_sample|
      channels[0] << red_sample
      channels[1] << green_sample
      channels[2] << blue_sample
    end
    channels
  end

  def alpha_channel(image)
    return image.export_pixels(0, 0, image.columns, image.rows, 'A') if image.alpha?

    Array.new(image.columns * image.rows, Magick::QuantumRange)
  end

  def normalized_rmse(squared_sum, sample_count)
    Math.sqrt(squared_sum.to_f / sample_count) / Magick::QuantumRange
  end

  def write_diagnostic_diff
    difference, = @expected_img.compare_channel(@actual_img, Magick::RootMeanSquaredErrorMetric)
    difference.write(@write_diff_to)
  rescue StandardError => e
    @diff_write_error = e
  end

  def formatted_rmse
    %i[total red green blue alpha].map { |name| "#{name}=#{@rmse.fetch(name).round(6)}" }.join(', ')
  end
end
