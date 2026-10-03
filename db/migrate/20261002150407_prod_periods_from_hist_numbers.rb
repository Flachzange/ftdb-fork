class ProdPeriodsFromHistNumbers < ActiveRecord::Migration[7.2]
	def change
		Part.all.each do |part|
			if part.prod_periods.size == 0
				part.prod_periods_from_hist_numbers.each do |period|
					prodperiod = part.prod_periods.build({from: period[:from], until: period[:until]})
					prodperiod.save!(validate: false)
				end
			end
		end
	end
end
