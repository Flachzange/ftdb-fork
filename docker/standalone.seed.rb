# PartsController#index uses the latest category (HTML) and part (JSON)
# for cache validation. Both must exist before the first request.
ActiveRecord::Base.transaction do
  unless Category.exists? || PartGroup.exists? || Part.exists?
    category = Category.create!(title: "Lokale Testdaten")
    group = PartGroup.create!(category: category, title: "Demoartikel (lokal)")
    part = Part.new(part_group: group, bio: false)
    part.hist_numbers.build(number: "DEMO-1", year: 2020)
    part.save!
    puts "Lokaler Demoartikel angelegt."
  end
end
