# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Form::CommissionSettings do
  let(:account) { Fabricate(:account) }

  def form(**attributes)
    described_class.new(**attributes)
  end

  it 'saves an open status with a normalized note and a link' do
    settings = form(status: 'open', note: "  Sketches ‮ and\n\nrefs  ", url: ' https://example.com/tos ')

    expect(settings.save(account)).to be true
    expect(account.reload).to have_attributes(commission_status: 'open', commission_note: 'Sketches and refs', commission_url: 'https://example.com/tos')
  end

  it 'stores hidden as nil and keeps the note for later' do
    expect(form(status: 'hidden', note: 'Back in spring').save(account)).to be true
    expect(account.reload).to have_attributes(commission_status: nil, commission_note: 'Back in spring')
  end

  it 'defaults to hidden without a status' do
    expect(form.save(account)).to be true
    expect(account.reload.commission_status).to be_nil
  end

  it 'rejects an unknown status' do
    settings = form(status: 'maybe')

    expect(settings.save(account)).to be false
    expect(settings.errors).to include(:status)
  end

  describe 'note' do
    it 'accepts exactly 200 characters and rejects 201' do
      expect(form(status: 'open', note: 'a' * 200)).to be_valid
      expect(form(status: 'open', note: 'a' * 201).tap(&:valid?).errors).to include(:note)
    end

    it 'counts the length after normalization' do
      expect(form(status: 'open', note: "#{'a' * 100}     #{'b' * 99}")).to be_valid
    end

    it 'rejects text that looks like a link, with a localized message' do
      ['see https://example.com', 'http://x.y', 'WWW.example.com', 'my site: www.example.com'].each do |note|
        settings = form(status: 'open', note: note)

        expect(settings).to_not be_valid, note
        expect(settings.errors[:note]).to include(I18n.t('commissions.errors.note_has_link'))
      end
    end

    it 'allows words that merely contain www or http' do
      expect(form(status: 'open', note: 'awww. http stuff, httpsfoo')).to be_valid
    end

    it 'localizes the error message' do
      I18n.with_locale(:hu) do
        settings = form(status: 'open', note: 'a' * 201)
        settings.valid?

        expect(settings.errors[:note].first).to eq 'A tájékoztató szöveg legfeljebb 200 karakter lehet.'
      end
    end
  end

  describe 'url' do
    it 'accepts http and https links' do
      expect(form(status: 'open', url: 'http://example.com')).to be_valid
      expect(form(status: 'open', url: 'HTTPS://example.com/path?a=1')).to be_valid
    end

    it 'rejects javascript:, data: and other schemes or broken links' do
      ['javascript:alert(1)', 'JavaScript:alert(1)', 'data:text/html,<script>alert(1)</script>', 'ftp://example.com',
       'example.com', '//example.com', 'https://', 'https://exa mple.com', "https://exa\u0000mple.com/"].each do |url|
        settings = form(status: 'open', url: url)

        expect(settings).to_not be_valid, url
        expect(settings.errors[:url]).to include(I18n.t('commissions.errors.url_invalid'))
      end
    end

    it 'accepts 500 characters and rejects 501' do
      base = 'https://example.com/'
      expect(form(status: 'open', url: base + ('a' * (500 - base.length)))).to be_valid
      expect(form(status: 'open', url: base + ('a' * (501 - base.length))).tap(&:valid?).errors).to include(:url)
    end
  end
end
