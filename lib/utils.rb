# frozen_string_literal: true

require 'date'

module DenverGeospatial
  # Utility functions for extracting and parsing DCAT-AP data
  module Utils
    # Extract title from DCAT dataset
    def self.extract_title(data)
      title = data['dct:title'] || data['title']
      title.is_a?(Hash) ? title['@value'] || title.values.first : title.to_s
    end

    # Extract description from DCAT dataset
    def self.extract_description(data)
      desc = data['dct:description'] || data['description']
      desc.is_a?(Hash) ? desc['@value'] || desc.values.first : desc.to_s
    end

    # Extract and parse date from DCAT dataset
    def self.extract_date(date_data)
      return nil unless date_data

      date_str = date_data.is_a?(Hash) ? date_data['@value'] : date_data
      Date.parse(date_str) rescue nil
    end

    # Extract publisher information from DCAT dataset
    def self.extract_publisher(data)
      publisher = data['dct:publisher'] || data['publisher']
      return 'Unknown' unless publisher

      if publisher.is_a?(Hash)
        publisher['foaf:name'] || publisher['name'] || publisher['@id'] || 'Unknown'
      else
        publisher.to_s
      end
    end

    # Extract themes from DCAT dataset
    def self.extract_themes(data)
      themes = data['dcat:theme'] || data['theme'] || []
      themes = [themes] unless themes.is_a?(Array)
      themes.map { |t| t.is_a?(Hash) ? t['@id'] || t.to_s : t.to_s }
    end

    # Extract keywords from DCAT dataset
    def self.extract_keywords(data)
      keywords = data['dcat:keyword'] || data['keyword'] || []
      keywords = [keywords] unless keywords.is_a?(Array)
      keywords.map(&:to_s)
    end

    # Extract spatial information from DCAT dataset
    def self.extract_spatial(data)
      spatial = data['dct:spatial'] || data['spatial']
      return nil unless spatial

      spatial.is_a?(Hash) ? spatial['@id'] || spatial.to_s : spatial.to_s
    end

    # Extract distributions from DCAT dataset
    def self.extract_distributions(data)
      distributions = data['dcat:distribution'] || data['distribution'] || []
      distributions = [distributions] unless distributions.is_a?(Array)

      distributions.map do |dist|
        next unless dist.is_a?(Hash)

        format = self.extract_format(dist)
        url = self.extract_download_url(dist)

        next unless url

        {
          format: format,
          download_url: url,
          file_size: self.extract_file_size(dist),
          media_type: dist['dcat:mediaType'] || dist['mediaType']
        }
      end.compact
    end

    # Extract format from distribution
    def self.extract_format(dist)
      format = dist['dct:format'] || dist['format'] || dist['dcat:mediaType'] || dist['mediaType']

      if format.is_a?(Hash)
        format['@value'] || format['@id'] || format.to_s
      else
        format.to_s.upcase
      end
    end

    # Extract download URL from distribution
    def self.extract_download_url(dist)
      url = dist['dcat:downloadURL'] || dist['downloadURL'] ||
            dist['dcat:accessURL'] || dist['accessURL'] ||
            dist['@id']

      url.is_a?(Hash) ? url['@id'] || url['@value'] : url
    end

    # Extract file size from distribution
    def self.extract_file_size(dist)
      size = dist['dcat:byteSize'] || dist['byteSize']
      size.is_a?(Hash) ? size['@value'] : size
    end
  end
end
