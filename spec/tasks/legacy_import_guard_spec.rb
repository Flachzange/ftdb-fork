require 'rails_helper'
require 'rake'

RSpec.describe 'Legacy import tasks' do
  before do
    Rails.application.load_tasks unless Rake::Task.task_defined?('db:importftdb')
    # Nothing may reach the public site from here.
    allow(URI).to receive(:open).and_raise('remote access')
    ENV.delete('FTDB_CONFIRM')
  end

  after { ENV.delete('FTDB_CONFIRM') }

  def run(name)
    [name, "confirm_#{name}"].each { |task| Rake::Task["db:#{task}"].reenable }
    Rake::Task["db:#{name}"].invoke
  end

  %w[importftdb updateftdb].each do |name|
    it "stops db:#{name} before it changes existing articles" do
      part = Part.create!(part_group: PartGroup.create!(title: 'Stein', category: Category.create!(title: 'Steine')))
      expect { run(name) }.to raise_error(SystemExit).and output(/FTDB_CONFIRM=#{name}/).to_stderr
      expect(Part.exists?(part.id)).to be(true)
      ENV['FTDB_CONFIRM'] = name
      expect { run(name) }.to raise_error('remote access')
    end

    it "runs db:#{name} without confirmation in an empty database" do
      expect { run(name) }.to raise_error('remote access')
    end
  end
end
