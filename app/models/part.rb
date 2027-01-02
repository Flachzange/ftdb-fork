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
#  inlay              :string
#  english_title      :string
#  weight             :float
#  length             :float
#  width              :float
#  height             :float
#  own_english_title  :boolean          default(FALSE), not null
#  own_measures       :boolean          default(FALSE), not null
#  own_inlay          :boolean          default(FALSE), not null
#
class Part < ApplicationRecord
	include ApplicationHelper
	include ActiveSnapshot

	COLORS = [:black, :green, :pink, :silver, :white, :red, :purple, :orange, :brown, :transparent, :blue, :grey, :yellow, :metallic, :chrome, :greywhite]
	MEASURES = %w[weight length width height].freeze
	# Values a variant takes from its group unless the flag is set. With the flag
	# an empty value means unknown.
	OWN_VALUES = { 'own_english_title' => %w[english_title], 'own_measures' => MEASURES, 'own_inlay' => %w[inlay] }.freeze
	INLAYS = %w[tray blister styrofoam cardboard none other].freeze
	LANGUAGES = [:de, :ru, :en, :nl, :es, :pt, :fr, :ju, :ml, :it]

	belongs_to :part_group
	has_many :hist_numbers, -> { order(year: :asc) }, :class_name => 'PartHistNumber', dependent: :destroy, index_errors: :nested_attributes_order
	has_many :prod_periods, -> { order(from: :asc) }, :class_name => 'ProdPeriod', dependent: :destroy, index_errors: :nested_attributes_order
	has_many :part_list, -> { includes(:item).order('parts.current_number') }, :class_name => 'PartListEntry', dependent: :destroy, index_errors: :nested_attributes_order
	has_many :contained, :class_name => 'PartListEntry', inverse_of: :item
	has_many :supplements, -> { order(:id) }, :class_name => 'PartSupplement', inverse_of: :part, dependent: :destroy, index_errors: :nested_attributes_order
	has_many :supplement_of, -> { order(:id) }, :class_name => 'PartSupplement', foreign_key: :item_id, inverse_of: :item
	has_many :attachments, dependent: :destroy, index_errors: :nested_attributes_order
	has_one :note, :class_name => 'PartNote', inverse_of: :part, dependent: :destroy
	belongs_to :image, :class_name => 'Attachment', optional: true
	monetize :price_cents, allow_nil: true

	scope :eager_group, -> { eager_load(:part_group) }
	scope :eager_all, -> { eager_load(:part_group, :hist_numbers, :part_group => :category, :image => {file_attachment: :blob}) }
	scope :eager_attachments, -> { eager_load(:part_group, :hist_numbers, :part_group => :category, :image => {file_attachment: :blob}, :attachments => {file_attachment: :blob}) }
	scope :eager_variants, -> { eager_load(:part_group => :variants) }

	accepts_nested_attributes_for :hist_numbers, :allow_destroy => true, reject_if: :all_blank
	accepts_nested_attributes_for :prod_periods, :allow_destroy => true, reject_if: :all_blank
	accepts_nested_attributes_for :attachments, :allow_destroy => true, reject_if: :all_blank
	accepts_nested_attributes_for :part_list, :allow_destroy => true, reject_if: :all_blank
	accepts_nested_attributes_for :supplements, :allow_destroy => true, reject_if: ->(attrs) { attrs['id'].blank? && attrs['item_id'].blank? }
	accepts_nested_attributes_for :part_group
	accepts_nested_attributes_for :note, update_only: true, reject_if: :blank_new_note?

	validates :year, numericality: { only_integer: true, greater_than_or_equal_to: 1960, allow_nil: true }
	validate :color_validation
	VARIANT_FIELDS = %w[color1 color2 color3 language bio year].freeze
	normalizes :alternative_title, with: ->(name) { name.strip.presence }
	normalizes :inlay, with: ->(inlay) { inlay.presence }
	validates :inlay, inclusion: { in: INLAYS }, allow_nil: true
	normalizes :english_title, with: ->(name) { name.strip.presence }
	validates(*MEASURES, numericality: { greater_than_or_equal_to: 0, allow_nil: true })
	validate :unique_variant
	validate :unique_supplements
	validates :model_count, numericality: { greater_than_or_equal_to: 0, allow_nil: true }
	validates_presence_of :base_price, :unless => lambda { price.nil? }

	before_validation :before_save
	before_validation :drop_unused_own_values

	has_snapshot_children do
		### Executed in the context of the instance / self

		### Reload record from database to ensure a clean state and eager load the specified associations
		instance = self.class.includes(:part_group, :hist_numbers, :prod_periods, :part_list, :supplements, :attachments).find(id)

		### Define the associated records that will be restored
		{
			part_group: instance.part_group,
			hist_numbers: instance.hist_numbers,
			prod_periods: instance.prod_periods,
			part_list: instance.part_list,
			supplements: instance.supplements,
			attachments: instance.attachments
		}
	end

	def color1
		COLORS[read_attribute(:color1)] if !read_attribute(:color1).nil?
	end

	def color1= (value)
		write_attribute(:color1, COLORS.index(value&.to_sym))
	end

	def color2
		COLORS[read_attribute(:color2)] if !read_attribute(:color2).nil?
	end

	def color2= (value)
		write_attribute(:color2, COLORS.index(value&.to_sym))
	end

	def color3
		COLORS[read_attribute(:color3)] if !read_attribute(:color3).nil?
	end

	def color3= (value)
		write_attribute(:color3, COLORS.index(value&.to_sym))
	end

	def language
		LANGUAGES[read_attribute(:language)] if !read_attribute(:language).nil?
	end

	def language= (value)
		write_attribute(:language, LANGUAGES.index(value&.to_sym))
	end

	def update_number
		self.current_number = hist_numbers_filtered.last&.number # assuming always in past, so current is last
	end

	def update_year
		self.year = hist_numbers_filtered.first&.year
	end

	def colors
		[color1, color2, color3].compact.uniq
	end

	def base_title
		alternative_title.presence || part_group&.title
	end

	# The value that applies to this variant, its own or that of the group.
	def effective(name)
		flag = OWN_VALUES.find { |_, names| names.include?(name.to_s) }.first
		self[flag] ? self[name] : part_group&.public_send(name)
	end

	def self.effective_sql(name)
		flag = OWN_VALUES.find { |_, names| names.include?(name.to_s) }.first
		"CASE WHEN parts.#{flag} THEN parts.#{name} ELSE part_groups.#{name} END"
	end

	# Reified snapshots have an id but are not persisted ActiveRecord objects.
	# Use the stored integers for colors and language, not the symbolic readers.
	def variant_conflict?
		return false unless part_group&.persisted?

		peers = Part.where(part_group_id: part_group.id).where(attributes.slice(*VARIANT_FIELDS))
		peers = peers.where.not(id: id) if id
		names = [base_title]
		names << nil if base_title == part_group.title
		peers.exists?(alternative_title: names)
	end

	def title
		ret = base_title
		ret += " #{colors.map { |color| I18n.t(color, scope: "colors")}.join('/') }" if !colors.blank?
		ret += " #{I18n.t(language, scope: "languages")}" if !language.blank?
		ret += " #{I18n.t("bio", scope: "part")}".downcase if bio
		ret += " (#{[current_number.presence, year].compact.join(", ")})" if !current_number.blank? or !year.blank?
		return ret
	end

	def number_at(year = Date.today.year)
		if self.changed?
			return hist_numbers_filtered.select{|hn| hn.year <= year}.last&.number
		else
			return hist_numbers.where("year <= ?", year).last&.number
		end
	end

	def image= (value)
		if is_number? value
			value = self.attachments[value.to_i]
		end
		super(value)
	end

	def destroy
		raise "Cannot delete part with partlist" unless contained.count == 0
		raise "Cannot delete linked supplement" if last_supplement_variant?
		transaction do
			PartSupplement.repoint(self, part_group_id)
			supplement_of.reset
			super
		end
	end

	# The link would be lost: no other revision could take its place.
	def last_supplement_variant?
		PartSupplement.exists?(item_id: id) && !Part.where(part_group_id: part_group_id).where.not(id: id).exists?
	end

	# One entry per document group, newest revision first.
	def supplement_groups
		links = supplements.select(&:item).sort_by { |link| [PartSupplement::KINDS.index(link.kind) || 99, link.id || 0] }
		links.uniq { |link| link.item.part_group_id }.map do |link|
			variants = link.item.part_group.variants.to_a
			[link, variants.sort_by { |variant| [-(variant.year || 0), -variant.id] }]
		end
	end

	# Kits that show this article because of a link to any variant of its group.
	def supplemented_kits
		ids = PartSupplement.where(item_id: Part.where(part_group_id: part_group_id).select(:id)).select(:part_id)
		Part.eager_group.where(id: ids).order(:current_number, :id)
	end

	def histentry(idx)
		snapshot = snapshots[idx]
		return [nil, nil] unless snapshot
		part, reified_children_hash = snapshot.fetch_reified_items
		ActiveRecord::Base.transaction do
			if !part.nil?
				part.part_group = reified_children_hash["part_group"]&.dig(0)
				part.hist_numbers = reified_children_hash["hist_numbers"] || []
				part.prod_periods = reified_children_hash["prod_periods"] || []
				part.part_list = reified_children_hash["part_list"] || []
				part.supplements = reified_children_hash["supplements"] || []
				part.attachments = reified_children_hash["attachments"] || []
				before_save
				raise ActiveRecord::Rollback
			end
		end
		return snapshot, part
	end

	def is_box?
		part_list.size > 0 || !model_count.nil?
	end

	def prod_periods_from_hist_numbers
		prod_periods = []
		sorted = hist_numbers.sort{|a, b| a.year && b.year ? a.year <=> b.year : a ? -1 : 1 }
		sorted.each_cons(2) do |hn_cur, hn_next|
			prod_periods.push({from: hn_cur.year, until: hn_next&.year-1}.compact) unless hn_cur.number.blank?
		end
		if sorted.size > 0 and !sorted.last.number.blank?
			prod_periods.push({from: sorted.last&.year}.compact)
		end
		return prod_periods
	end

	private
		def before_save
			update_number
			update_year
			update_number_at
			set_base_price
			if self.image.nil?
				# if only one image attached set this as default
				images = self.attachments.filter { |att| att.file.content_type&.starts_with?('image/')}
				if images.length == 1
					self.image = images[0]
				end
			end
		end

		def drop_unused_own_values
			OWN_VALUES.each { |flag, names| names.each { |name| self[name] = nil } unless self[flag] }
		end

		def blank_new_note?(attrs)
			note.nil? && attrs['body'].blank?
		end

		def unique_variant
			errors.add(:part_group, I18n.t('errors.messages.takenVariant')) if variant_conflict?
		end

		def unique_supplements
			ids = supplements.reject(&:marked_for_destruction?).map(&:item_id).compact
			errors.add(:base, I18n.t('errors.messages.supplement_twice')) if ids.uniq.size != ids.size
		end

		def color_validation
			if color1.nil? && !color2.nil?
				errors.add(:color2, I18n.t('errors.messages.color_gap1'))
			end
			if color2.nil? && !color3.nil?
				errors.add(:color3, I18n.t('errors.messages.color_gap2'))
			end
			if !color2.nil? && color2 == color1
				errors.add(:color2, I18n.t('errors.messages.color_uniq'))
			end
			if !color3.nil? && (color3 == color1 || color3 == color2)
				errors.add(:color3, I18n.t('errors.messages.color_uniq'))
			end
		end

		def update_number_at
			part_list.each do |e|
				e.part_number = e.item.number_at(self.year || Date.today.year)
			end
			contained.each do |e|
				e.part_number = number_at(e.part.year || Date.today.year)
				e.save(validate: false)
			end
		end

		def hist_numbers_filtered
			self.hist_numbers.reject(&:marked_for_destruction?).reject{|hn| hn.year.nil?}.sort{|a, b| a.year <=> b.year}
		end

		def set_base_price
			self.base_price = nil if price.nil?
			self.base_price = price.exchange_to(MoneyRails.default_currency) unless price.nil?
		end
end
