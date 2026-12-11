# frozen_string_literal: true

require 'spec_helper_acceptance'

describe 'ini_section resource' do
  basedir = setup_test_directory

  after :all do
    run_shell("rm #{basedir}/*.ini", expect_failures: true)
  end

  shared_examples 'has_content' do |path, pp, content|
    before :all do
      run_shell("rm #{path}", expect_failures: true)
    end

    it 'applies the manifest twice' do
      expect { idempotent_apply(pp) }.not_to raise_error
    end

    describe file(path) do
      let(:file_content) { file(path).content }

      it { is_expected.to be_file }
      it { expect(file_content).to match content }
    end
  end

  shared_examples 'has_error' do |path, pp, error|
    before :all do
      run_shell("rm #{path}", expect_failures: true)
    end

    it 'applies the manifest and gets a failure message' do
      expect(apply_manifest(pp, expect_failures: true).stderr).to match(error)
    end

    describe file(path) do
      it { is_expected.not_to be_file }
    end
  end

  context 'when ensure parameter => present for a new file' do
    pp = <<-MANIFEST
    ini_section { 'ensure => present for section':
      ensure  => present,
      path    => "#{basedir}/ini_section.ini",
      section => 'one',
    }
    MANIFEST

    it_behaves_like 'has_content', "#{basedir}/ini_section.ini", pp, %r{\[one\]}
  end

  context 'when ensure parameter => present for an existing section' do
    before :all do
      ipp = <<-MANIFEST
        file { '#{basedir}/ini_section.ini':
          content => "[one]\ntwo = three\n",
          force   => true,
        }
      MANIFEST

      apply_manifest(ipp)
    end

    after :all do
      run_shell("rm #{basedir}/ini_section.ini", expect_failures: true)
    end

    pp = <<-MANIFEST
    ini_section { 'ensure => present for section':
      ensure  => present,
      path    => "#{basedir}/ini_section.ini",
      section => 'one',
    }
    MANIFEST

    it 'applies the manifest twice without changing existing settings' do
      expect { idempotent_apply(pp) }.not_to raise_error
    end

    describe file("#{basedir}/ini_section.ini") do
      let(:file_content) { file("#{basedir}/ini_section.ini").content }

      it { is_expected.to be_file }
      it { expect(file_content).to match %r{\[one\]} }
      it { expect(file_content).to match %r{two = three} }
    end
  end

  context 'when ensure parameter => absent for a section with settings' do
    before :all do
      ipp = <<-MANIFEST
        file { '#{basedir}/ini_section.ini':
          content => "[one]\ntwo = three\n\n[four]\nfive = six\n",
          force   => true,
        }
      MANIFEST

      apply_manifest(ipp)
    end

    after :all do
      run_shell("rm #{basedir}/ini_section.ini", expect_failures: true)
    end

    pp = <<-MANIFEST
    ini_section { 'ensure => absent for section':
      ensure  => absent,
      path    => "#{basedir}/ini_section.ini",
      section => 'one',
    }
    MANIFEST

    it 'applies the manifest twice' do
      expect { idempotent_apply(pp) }.not_to raise_error
    end

    describe file("#{basedir}/ini_section.ini") do
      let(:file_content) { file("#{basedir}/ini_section.ini").content }

      it { is_expected.to be_file }
      it { expect(file_content).not_to match %r{\[one\]} }
      it { expect(file_content).not_to match %r{two = three} }
      it { expect(file_content).to match %r{\[four\]} }
      it { expect(file_content).to match %r{five = six} }
    end
  end

  context 'when used together with ini_setting in the same section' do
    pp = <<-MANIFEST
    ini_section { 'ensure => present for section':
      ensure  => present,
      path    => "#{basedir}/ini_section.ini",
      section => 'one',
    }
    ini_setting { 'ensure => present for setting':
      ensure  => present,
      path    => "#{basedir}/ini_section.ini",
      section => 'one',
      setting => 'two',
      value   => 'three',
      require => Ini_section['ensure => present for section'],
    }
    MANIFEST

    it_behaves_like 'has_content', "#{basedir}/ini_section.ini", pp, %r{\[one\]\Rtwo = three}
  end

  context 'when section_prefix and section_suffix are set and ensure parameter => present' do
    pp = <<-MANIFEST
    ini_section { 'ensure => present for nonstandard section':
      ensure         => present,
      path           => "#{basedir}/ini_section.ini",
      section        => 'one',
      section_prefix => '-',
      section_suffix => '-',
    }
    MANIFEST

    it_behaves_like 'has_content', "#{basedir}/ini_section.ini", pp, %r{-one-}
  end

  context 'when section_prefix and section_suffix are set and ensure parameter => absent' do
    before :all do
      ipp = <<-MANIFEST
        file { '#{basedir}/ini_section.ini':
          content => "-one-\ntwo = three\n\n-four-\nfive = six\n",
          force   => true,
        }
      MANIFEST

      apply_manifest(ipp)
    end

    after :all do
      run_shell("rm #{basedir}/ini_section.ini", expect_failures: true)
    end

    pp = <<-MANIFEST
    ini_section { 'ensure => absent for nonstandard section':
      ensure         => absent,
      path           => "#{basedir}/ini_section.ini",
      section        => 'one',
      section_prefix => '-',
      section_suffix => '-',
    }
    MANIFEST

    it 'applies the manifest twice' do
      expect { idempotent_apply(pp) }.not_to raise_error
    end

    describe file("#{basedir}/ini_section.ini") do
      let(:file_content) { file("#{basedir}/ini_section.ini").content }

      it { is_expected.to be_file }
      it { expect(file_content).not_to match %r{-one-} }
      it { expect(file_content).not_to match %r{two = three} }
      it { expect(file_content).to match %r{-four-} }
      it { expect(file_content).to match %r{five = six} }
    end
  end

  describe 'path parameter' do
    context 'when path => foo' do
      pp = <<-MANIFEST
        ini_section { 'path => foo':
          ensure  => present,
          section => 'one',
          path    => 'foo',
        }
      MANIFEST

      it_behaves_like 'has_error', 'foo', pp, %r{must be fully qualified}
    end
  end
end
