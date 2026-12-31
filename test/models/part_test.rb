# == Schema Information
#
# Table name: parts
#
#  id                 :integer          not null, primary key
#  part_group_id      :integer
#  year               :integer
#  color1             :integer
#  color2             :integer
#  language           :integer
#  remarks            :text
#  current_number     :string
#  sfpartsid          :string
#  ftdb30TicketNumber :integer
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  image_id           :integer
#  color3             :integer
#  bio                :boolean          default(FALSE)
#  model_count        :integer
#  price_cents        :integer
#  price_currency     :string
#  base_price         :decimal(30, 10)
#  alternative_title  :string
#
require "test_helper"

class PartTest < ActiveSupport::TestCase
	test "title" do
		assert_equal "Aluprofil 300", Part.create({part_group_attributes: {title: "Aluprofil 300"}}).title
		assert_equal "Start 100 (30141, 1981)", Part.create({part_group_attributes: {title: "Start 100"}, hist_numbers_attributes: [{number: "30141", year: 1981}]}).title
		assert_equal "Baustein 30 schwarz", Part.create({part_group_attributes: {title: "Baustein 30"}, color1: :black}).title
		assert_equal "Baustein 30 schwarz (32879, 1989)", Part.create({part_group_attributes: {title: "Baustein 30"}, color1: :black, hist_numbers_attributes: [{number: "32879", year: 1989}]}).title
		assert_equal "Figur weiß/blau/schwarz (191509, 2022)", Part.create({part_group_attributes: {title: "Figur"}, color1: :white, color2: :blue, color3: :black, hist_numbers_attributes: [{number: "191509", year: 2022}]}).title
		assert_equal "Computing Experimental IBM deutsch (39510, 1989)", Part.create({part_group_attributes: {title: "Computing Experimental IBM"}, language: :de, hist_numbers_attributes: [{number: "39510", year: 1989}]}).title
		assert_equal "Baustein 5 grün bio (189524, 2022)", Part.create({part_group_attributes: {title: "Baustein 5"}, color1: :green, bio: true, hist_numbers_attributes: [{number: "189524", year: 2022}]}).title
		assert_equal "Poster Profi (2008)", Part.create({part_group_attributes: {title: "Poster Profi"}, hist_numbers_attributes: [{year: 2008}]}).title
		assert_equal "Poster Profi (2008)", Part.create({part_group_attributes: {title: "Poster Profi"}, hist_numbers_attributes: [{number: "", year: 2008}]}).title
	end

	test "update year" do
		assert_equal 1981, Part.create({part_group_attributes: {title: "Start 100"}, hist_numbers_attributes: [{number: "30141", year: 1981}]}).year
		part = Part.create({part_group_attributes: {title: "Start 100"}, hist_numbers_attributes: [{number: "30141", year: 1981}, {number: "test1", year: 1980}, {number: "test2", year: 1982}]})
		assert_equal 1980, part.year

		part.hist_numbers.select { |hn| hn.number == "test1" }.first.mark_for_destruction
		part.save
		assert_equal 1981, part.year
	end

	test "update current_number" do
		assert_equal "30141", Part.create({part_group_attributes: {title: "Start 100"}, hist_numbers_attributes: [{number: "30141", year: 1981}]}).current_number
		part = Part.create({part_group_attributes: {title: "Start 100"}, hist_numbers_attributes: [{number: "30141", year: 1981}, {number: "test2", year: 1982}, {number: "test1", year: 1980}]})
		assert_equal "test2", part.current_number

		part.hist_numbers.select { |hn| hn.number == "test2" }.first.mark_for_destruction
		part.save
		assert_equal "30141", part.current_number
	end

	test "update current_number year nil" do
		assert_equal "30141", Part.create({part_group_attributes: {title: "Start 100"}, hist_numbers_attributes: [{number: "30141", year: 1981}, {number: "test", year: nil}]}).current_number
	end

	test "part update part_number" do
		cat = Category.create(title: "test")
		item = Part.create({part_group_attributes: {category: cat, title: "Baustein 30"}, color1: :grey, hist_numbers_attributes: [{number: "31003", year: 1966}]})
		part = Part.create({part_group_attributes: {category: cat, title: "Start 100"}, hist_numbers_attributes: [{number: "30141", year: 1981}], part_list_attributes: [{item: item, amount: 10}]})
		item.reload
		assert_equal "31003", part.part_list.first.part_number

		item.hist_numbers.build({number: "test", year: 1982})
		item.save
		assert_equal "31003", part.reload.part_list.first.part_number

		part.hist_numbers.first.update(year: 1982)
		part.save
		assert_equal "test", part.reload.part_list.first.part_number
	end

	test "part update part_number year nil" do
		cat = Category.create(title: "test")
		item = Part.create({part_group_attributes: {category: cat, title: "Baustein 30"}, color1: :grey})
		part = Part.create({part_group_attributes: {category: cat, title: "Start 100"}, hist_numbers_attributes: [{number: "30141", year: 1981}], part_list_attributes: [{item: item, amount: 10}]})
		item.reload
		assert_nil part.part_list.first.part_number
	end

	test "item update part_number" do
		cat = Category.create(title: "test")
		item = Part.create({part_group_attributes: {category: cat, title: "Baustein 30"}, color1: :grey, hist_numbers_attributes: [{number: "31003", year: 1966}]})
		part = Part.create({part_group_attributes: {category: cat, title: "Start 100"}, hist_numbers_attributes: [{number: "30141", year: 1981}], part_list_attributes: [{item: item, amount: 10}]})
		item.reload
		assert_equal "31003", part.part_list.first.part_number

		item.hist_numbers.build({number: "test", year: 1981})
		item.save
		assert_equal "test", part.reload.part_list.first.part_number

		item.hist_numbers.build({number: "test2", year: 1982})
		item.save
		assert_equal "test", part.reload.part_list.first.part_number
	end

	test "item update part_number year nil" do
		cat = Category.create(title: "test")
		item = Part.create({part_group_attributes: {category: cat, title: "Baustein 30"}, color1: :grey, hist_numbers_attributes: [{number: "31003", year: 1966}]})
		part = Part.create({part_group_attributes: {category: cat, title: "Start 100"}, part_list_attributes: [{item: item, amount: 10}]})
		item.reload
		assert_equal "31003", part.part_list.first.part_number

		item.hist_numbers.build({number: "test", year: 1981})
		item.save
		assert_equal "test", part.reload.part_list.first.part_number
	end

	test "prod_periods_from_hist_numbers" do
		assert_equal [], Part.create({}).prod_periods_from_hist_numbers
		assert_equal [], Part.create({hist_numbers_attributes: []}).prod_periods_from_hist_numbers
		assert_equal [{from: 1966}], Part.create({hist_numbers_attributes: [{number: "31003", year: 1966}]}).prod_periods_from_hist_numbers
		assert_equal [{from: 1999, until: 2001}, {from: 2002, until: 2005}, {from: 2006, until: 2007}], Part.create({hist_numbers_attributes: [{number: "49113", year: 2002}, {number: "49112", year: 1999}, {number: "40994", year: 2006}, {year: 2008}]}).prod_periods_from_hist_numbers
		assert_equal [{from: 2007, until: 2015}, {from: 2025}], Part.create({hist_numbers_attributes: [{number: "75302", year: 2007}, {year: 2016}, {number: "215786", year: 2025}]}).prod_periods_from_hist_numbers
		assert_equal [{from: 2007, until: 2015}, {from: 2025}], Part.create({hist_numbers_attributes: [{number: "75302", year: 2007}, {number: "", year: 2016}, {number: "215786", year: 2025}]}).prod_periods_from_hist_numbers
	end

	test "alternative_title replaces the group title" do
		group = PartGroup.create!(title: "Family", category: Category.create!(title: "Kits"))
		part = Part.create!(part_group: group, alternative_title: " Edition ", color1: :red)
		assert_equal "Edition #{I18n.t(:red, scope: :colors)}", part.reload.title
		part.update!(alternative_title: "  ")
		assert_nil part.reload.alternative_title
		assert_equal "Family", part.base_title
	end

	test "variants with the same features need different names" do
		group = PartGroup.create!(title: "Family", category: Category.create!(title: "Kits"))
		attrs = {part_group: group, color1: :blue, language: :de}
		Part.create!(attrs)
		edition = Part.create!(alternative_title: "Edition", **attrs)
		assert_not Part.new(alternative_title: "Family", **attrs).valid?
		assert_not Part.new(alternative_title: "Edition", **attrs).valid?
		assert Part.new(**attrs, alternative_title: "Edition", color1: :red).valid?
		assert_not edition.update(alternative_title: nil)
		assert_not group.update(title: "Edition")
	end
end
