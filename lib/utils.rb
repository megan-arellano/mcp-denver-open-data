# frozen_string_literal: true

require 'date'
require 'json'

module DenverGeospatial
  module Utils
    def extract_title(data)
      title = data['dct:title'] || data['title']
      title.is_a?(Hash) ? title['@value'] || title.values.first : title.to_s
    end

    def extract_description(data)
      desc = data['dct:description'] || data['description']
      desc.is_a?(Hash) ? desc['@value'] || desc.values.first : desc.to_s
    end

    def extract_date(date_data)
      return nil unless date_data

      date_str = date_data.is_a?(Hash) ? date_data['@value'] : date_data
      Date.parse(date_str) rescue nil
    end

    def extract_publisher(data)
      publisher = data['dct:publisher'] || data['publisher']
      return 'Unknown' unless publisher

      if publisher.is_a?(Hash)
        publisher['foaf:name'] || publisher['name'] || publisher['@id'] || 'Unknown'
      else
        publisher.to_s
      end
    end

    # Extract themes from DCAT dataset
    def extract_themes(data)
      themes = data['dcat:theme'] || data['theme'] || []
      themes = [themes] unless themes.is_a?(Array)
      themes.map { |t| t.is_a?(Hash) ? t['@id'] || t.to_s : t.to_s }
    end

    def extract_keywords(data)
      keywords = data['dcat:keyword'] || data['keyword'] || []
      keywords = [keywords] unless keywords.is_a?(Array)
      keywords.map(&:to_s)
    end

    def extract_spatial(data)
      spatial = data['dct:spatial'] || data['spatial']
      return nil unless spatial

      spatial.is_a?(Hash) ? spatial['@id'] || spatial.to_s : spatial.to_s
    end

    def extract_distributions(data)
      distributions = data['dcat:distribution'] || data['distribution'] || []
      distributions = [distributions] unless distributions.is_a?(Array)

      distributions.map do |dist|
        next unless dist.is_a?(Hash)

        format = extract_format(dist)
        url = extract_download_url(dist)

        next unless url

        {
          format: format,
          download_url: url,
          file_size: extract_file_size(dist),
          media_type: dist['dcat:mediaType'] || dist['mediaType']
        }
      end.compact
    end

    def extract_format(dist)
      format = dist['dct:format'] || dist['format'] || dist['dcat:mediaType'] || dist['mediaType']

      if format.is_a?(Hash)
        format['@value'] || format['@id'] || format.to_s
      else
        format.to_s.upcase
      end
    end

    def extract_download_url(dist)
      url = dist['dcat:downloadURL'] || dist['downloadURL'] ||
            dist['dcat:accessURL'] || dist['accessURL'] ||
            dist['@id']

      url.is_a?(Hash) ? url['@id'] || url['@value'] : url
    end

    # Extract file size from distribution
    def extract_file_size(dist)
      size = dist['dcat:byteSize'] || dist['byteSize']
      size.is_a?(Hash) ? size['@value'] : size
    end

    # Parse DCAT-AP response data into dataset objects
    def parse_dcat_response(response_data)
      datasets = []

      data = response_data.is_a?(Hash) ? response_data["dcat:dataset"] : JSON.parse(response_data)["dcat:dataset"]

      data.each do |item|
        next unless item.is_a?(Hash)
        next unless item['@type']&.include?('dcat:Dataset') || item['@type'] == 'Dataset'

        datasets << parse_dataset(item)
      end

      datasets
    end

    def parse_id(dataset_data)
      dataset_data['dct:identifier'].gsub(/.*[?&]id=([^&]+).*/, '\1')
    end

    # Parse individual dataset from DCAT-AP format
    def parse_dataset(dataset_data)
      title = extract_title(dataset_data)
      description = extract_description(dataset_data)

      {
        id: parse_id(dataset_data),
        title: title,
        description: description,
        modified: extract_date(dataset_data['dct:modified'] || dataset_data['modified']),
        publisher: extract_publisher(dataset_data),
        themes: extract_themes(dataset_data),
        keywords: extract_keywords(dataset_data),
        spatial: extract_spatial(dataset_data),
        distributions: extract_distributions(dataset_data)
      }
    end

    # Filter datasets by format
    def filter_by_format(datasets, format)
      format_upper = format.upcase
      datasets.select do |dataset|
        dataset[:distributions].any? { |dist| dist[:format].include?(format_upper) }
      end
    end

    # Filter datasets by updated date
    def filter_by_updated_date(datasets, days)
      cutoff_date = Date.today - days
      datasets.select do |dataset|
        dataset[:modified] && dataset[:modified] >= cutoff_date
      end
    end

    # Format datasets for search results
    def format_search_results(datasets)
      datasets.map do |dataset|
        formats = dataset[:distributions].map { |d| d[:format] }.uniq.sort

        {
          id: dataset[:id],
          title: dataset[:title],
          description: truncate_description(dataset[:description]),
          modified: dataset[:modified]&.strftime('%Y-%m-%d'),
          publisher: dataset[:publisher],
          available_formats: formats,
          download_count: dataset[:distributions].size,
          themes: dataset[:themes].first(3), # Limit for readability
          keywords: dataset[:keywords].first(5) # Limit for readability
        }
      end
    end

    # Find the best distribution format for download
    def find_best_distribution(dataset, requested_format)
      distributions = dataset["dcat:distribution"]

      if requested_format
        # Find exact match
        exact_match = distributions.find { |d| d["dcat:accessURL"]["@id"].upcase == requested_format.upcase }
        return exact_match if exact_match

        # Find partial match
        partial_match = distributions.find { |d| d["dcat:accessURL"]["@id"].upcase.include?(requested_format.upcase) }
        return partial_match if partial_match

        return nil # Requested format not found
      end

      # Use priority fallback: CSV -> GeoJSON -> JSON -> Shapefile -> Excel -> first available
      priority_formats = ['CSV', 'GEOJSON', 'JSON', 'SHAPEFILE', 'SHP', 'EXCEL', 'XLSX']

      priority_formats.each do |format|
        match = distributions.find { |d| d["dcat:accessURL"]["@id"].upcase.include?(format) }
        return match if match
      end

      # Return first available if no priority match
      distributions.first
    end

    # Truncate description to specified length
    def truncate_description(description, max_length = 200)
      return description if description.length <= max_length

      "#{description[0, max_length]}..."
    end
  end
end
