# == Schema Information
#
# Table name: attachments
#
#  id                 :integer          not null, primary key
#  part_id            :integer
#  ftdb30TicketNumber :string
#  title              :string
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  link               :string
#
class Attachment < ApplicationRecord
	belongs_to :part, :touch => true
	has_one_attached :file

	validates :title, presence: true
	validate :file_validation, if: Proc.new { |a| a.link.blank? }

	before_destroy :ensure_not_referenced

	def url
		file.attached? ? Rails.application.routes.url_helpers.polymorphic_path(file, :only_path => true) : link
	end

	def pdf?
		file.attached? ? file.content_type == 'application/pdf' : link.to_s.match?(/\.pdf(\z|[?#])/i)
	end

	private
		def file_validation
			if !file.attached?
				errors.add(:file, I18n.t('errors.messages.blank'))
				false
			else
				if !file.content_type.starts_with?('image/') && !['application/pdf', 'video/mp4', 'application/zip', 'video/x-flv', 'video/x-msvideo'].include?(file.content_type)
					file.purge
					errors.add(:file, I18n.t('errors.messages.file_type'))
					false
				else
					true
				end
			end
		end

		def ensure_not_referenced
			if part.image == self
				part.image = nil
				part.save(validate: false) unless part.readonly?
			end
		end
end
