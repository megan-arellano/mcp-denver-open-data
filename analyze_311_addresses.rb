#!/usr/bin/env ruby
require 'csv'

# Script to analyze Denver 311 data and find the address with the most calls
puts "Analyzing Denver 311 data from 2023..."

address_counts = Hash.new(0)
total_records = 0
skipped_records = 0

begin
  CSV.foreach('/Users/megan-arellano/Code/agent/denver_311_2023.csv', headers: true) do |row|
    total_records += 1
    
    # Get the incident address (column 10: "Incident Address 1")
    address = row['Incident Address 1']
    
    if address && !address.strip.empty?
      # Clean up the address - remove extra whitespace and standardize case
      clean_address = address.strip.upcase
      address_counts[clean_address] += 1
    else
      skipped_records += 1
    end
    
    # Progress indicator for large dataset
    if total_records % 50000 == 0
      puts "Processed #{total_records} records..."
    end
  end
  
  puts "\nAnalysis complete!"
  puts "Total records processed: #{total_records}"
  puts "Records with valid addresses: #{total_records - skipped_records}"
  puts "Records skipped (no address): #{skipped_records}"
  puts "Unique addresses found: #{address_counts.size}"
  
  # Sort addresses by count (descending) and show top 20
  top_addresses = address_counts.sort_by { |address, count| -count }.first(20)
  
  puts "\nTop 20 addresses with the most 311 calls in 2023:"
  puts "=" * 80
  
  top_addresses.each_with_index do |(address, count), index|
    puts "#{index + 1}. #{address} - #{count} calls"
  end
  
  # Show the winner
  if top_addresses.any?
    winner_address, winner_count = top_addresses.first
    puts "\n" + "=" * 80
    puts "🏆 ADDRESS WITH THE MOST 311 CALLS:"
    puts "#{winner_address}"
    puts "Total calls: #{winner_count}"
    puts "=" * 80
  end
  
rescue => e
  puts "Error processing file: #{e.message}"
  puts e.backtrace
end
