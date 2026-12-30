require 'rails_helper'

RSpec.describe 'Catalog collections', type: :request do
  it 'returns empty JSON collections before the first import' do
    get '/categories.json'
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq([])

    get '/parts.json'
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq('content' => [], 'totalElements' => 0)
  end

  it 'returns an empty result for a search without matches' do
    category = Category.create!(title: 'Components')
    Part.create!(part_group: PartGroup.create!(title: 'Block', category: category))
    get '/parts.json', params: { searchtext: 'nomatchingpart' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq('content' => [], 'totalElements' => 0)
  end

  %w[partlist contained attachments].each do |collection|
    it "distinguishes an empty #{collection} from an unknown part" do
      category = Category.create!(title: 'Components')
      group = PartGroup.create!(title: 'Block', category: category)
      part = Part.create!(part_group: group)
      get "/parts/#{part.id}/#{collection}.json"
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq([])

      get "/parts/#{part.id + 1}/#{collection}.json"
      expect(response).to have_http_status(:not_found)
    end
  end
end
