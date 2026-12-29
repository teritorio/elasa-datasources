# frozen_string_literal: true
# typed: true

require 'jsonpath'

require_relative 'transformer'


class RefsByDistanceTransformer < Transformer
  extend T::Sig

  class Settings < Transformer::TransformerSettings
    const :destination_as_ref, String
    const :distance, Integer, default: 1000
  end

  extend T::Generic

  SettingsType = type_member{ { upper: Settings } } # Generic param

  sig { params(settings: SettingsType).void }
  def initialize(settings)
    super
    @bases = T.let([], T::Array[Row])
    @base_geom_cache = T.let({}, T::Hash[String, RGeo::Feature::Geometry])
    @ref_geom_cache = T.let({}, T::Hash[String, RGeo::Feature::Geometry])

    @factory = RGeo::Geographic.simple_mercator_factory
  end

  sig { override.params(row: Row).returns(T.untyped) }
  def process_data(row)
    if row[:destination_id] == @settings.destination_as_ref
      @bases.each { |base|
        base_geos = @base_geom_cache[base[:properties][:id]]
        next if T.unsafe(base_geos).nil?

        geos = @ref_geom_cache[row[:properties][:id]] ||= RGeo::GeoJSON.decode(row[:geometry].to_json, geo_factory: @factory)
        if !T.unsafe(geos).nil? && T.unsafe(base_geos).distance(geos) <= @settings.distance
          base[:properties][:refs] ||= []
          base[:properties][:refs] << row[:properties][:id]
        end
      }
    else
      geos = RGeo::GeoJSON.decode(row[:geometry].to_json, geo_factory: @factory)
      if !geos.nil?
        @base_geom_cache[row[:properties][:id]] = geos
      end
      @bases << row
    end

    nil
  end

  def close_data(&block)
    @bases.each(&block)
  end
end
