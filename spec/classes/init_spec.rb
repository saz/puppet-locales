# frozen_string_literal: true

require 'spec_helper'

describe 'locales' do
  let :node do
    'rspec.puppet.com'
  end

  on_supported_os.each do |os, facts|
    context "on #{os}" do
      let :facts do
        facts
      end

      let(:default_file) do
        case facts[:os]['family'].downcase
        when 'debian'
          case facts[:os]['name'].downcase
          when 'debian'
            if Gem::Version.new(facts[:os]['release']['major']) > Gem::Version.new('12')
              '/etc/locale.conf'
            else
              '/etc/default/locale'
            end
          when 'ubuntu'
            if Gem::Version.new(facts[:os]['release']['full']) >= Gem::Version.new('24.04')
              '/etc/locale.conf'
            else
              '/etc/default/locale'
            end
          end
        when 'sles', 'suse'
          '/etc/sysconfig/language'
        else
          '/etc/locale.conf'
        end
      end

      let(:locale_gen_file) do
        '/etc/locale.gen' if %w[Debian Archlinux Gentoo].include?(facts[:os]['family'])
      end

      describe 'with all defaults' do
        it { is_expected.to compile.with_all_deps }

        it do
          is_expected.to contain_file(default_file).with(
            'ensure' => 'file',
            'owner' => 'root',
            'group' => 0,
            'mode' => '0644',
          )
        end

        if os =~ %r{^(debian|ubuntu)}
          legacy = if facts[:os]['name'].downcase == 'debian'
                     Gem::Version.new(facts[:os]['release']['major']) <= Gem::Version.new('12')
                   else
                     Gem::Version.new(facts[:os]['release']['full']) < Gem::Version.new('24.04')
                   end

          if legacy
            it do
              is_expected.to contain_file('/etc/locale.conf').with(
                'ensure' => 'absent',
              )
            end
          else
            it do
              is_expected.to contain_file('/etc/default/locale').with(
                'ensure' => 'present',
                'target' => '../locale.conf',
              )
            end
          end
        end

        if %w[Debian Archlinux Gentoo].include?(facts[:os]['family'])
          it do
            is_expected.to contain_file(locale_gen_file).without('content')
          end

          it do
            is_expected.to contain_augeas("locales::#{locale_gen_file}").with(
              'lens' => 'Simplelines.lns',
              'incl' => locale_gen_file,
            )
          end

          it do
            is_expected.to contain_augeas("locales::#{locale_gen_file}").with_changes(
              ["rename *[label() != '#comment' and label() != '' and . != 'en_US.UTF-8 UTF-8' and . != 'de_DE.UTF-8 UTF-8'] #comment"],
            )
          end

          ['en_US.UTF-8 UTF-8', 'de_DE.UTF-8 UTF-8'].each do |locale|
            it do
              is_expected.to contain_file_line("locales::#{locale_gen_file}[#{locale}]").with(
                'path' => locale_gen_file,
                'line' => locale,
                'match' => "^\\s*#?\\s*#{locale.gsub('.', '[.]')}\\s*$",
              )
            end
          end
        else
          it { is_expected.not_to contain_augeas('locales::/etc/locale.gen') }
        end
      end

      describe 'with template config mode' do
        let(:params) do
          {
            'config_mode' => 'template',
          }
        end

        it { is_expected.to compile.with_all_deps }

        if %w[Debian Archlinux Gentoo].include?(facts[:os]['family'])
          it do
            is_expected.to contain_file(locale_gen_file).with_content(%r{^en_US\.UTF-8 UTF-8$})
          end

          it { is_expected.not_to contain_augeas("locales::#{locale_gen_file}") }
        end
      end

      describe 'with incremental config mode' do
        let(:params) do
          {
            'config_mode' => 'incremental',
          }
        end

        if %w[Debian Archlinux Gentoo].include?(facts[:os]['family'])
          it { is_expected.to compile.with_all_deps }

          it do
            is_expected.to contain_file(locale_gen_file).without('content')
          end

          it do
            is_expected.to contain_augeas("locales::#{locale_gen_file}")
          end
        else
          it do
            is_expected.to compile.and_raise_error(%r{requires locale_gen_cmd to be set})
          end
        end
      end

      describe 'with incremental config mode and ensure absent' do
        let(:params) do
          {
            'config_mode' => 'incremental',
            'ensure' => 'absent',
          }
        end

        if %w[Debian Archlinux Gentoo].include?(facts[:os]['family'])
          it { is_expected.to compile.with_all_deps }

          it do
            is_expected.to contain_file(locale_gen_file).with_ensure('absent')
          end

          it { is_expected.not_to contain_augeas("locales::#{locale_gen_file}") }
        end
      end

      describe 'with no locales and incremental config mode' do
        let(:params) do
          {
            'config_mode' => 'incremental',
            'locales' => [],
          }
        end

        if %w[Debian Archlinux Gentoo].include?(facts[:os]['family'])
          it { is_expected.to compile.with_all_deps }

          it do
            is_expected.to contain_augeas("locales::#{locale_gen_file}").with_changes(
              ["rename *[label() != '#comment' and label() != ''] #comment"],
            )
          end
        end
      end

      describe 'with all locales and incremental config mode' do
        let(:params) do
          {
            'config_mode' => 'incremental',
            'locales' => ['ALL'],
          }
        end

        if %w[Debian Archlinux Gentoo].include?(facts[:os]['family'])
          it do
            is_expected.to compile.and_raise_error(%r{cannot be combined with locales => \['ALL'\]})
          end
        end
      end

      describe 'with all locales and default config mode' do
        let(:params) do
          {
            'locales' => ['ALL'],
          }
        end

        if facts[:os]['family'] == 'Debian'
          it { is_expected.to compile.with_all_deps }

          it do
            is_expected.to contain_file(locale_gen_file).with(
              'ensure' => 'link',
              'target' => '/usr/share/i18n/SUPPORTED',
            )
          end
        end
      end

      describe 'with ensure absent' do
        let(:params) do
          {
            'ensure' => 'absent',
          }
        end

        it { is_expected.to compile.with_all_deps }

        it do
          is_expected.to contain_file(default_file).with(
            'ensure' => 'absent',
          )
        end
      end

      describe 'without package management' do
        let(:params) do
          {
            'manage_package' => false,
          }
        end

        it { is_expected.to compile.with_all_deps }

        it do
          is_expected.to contain_file(default_file).with(
            'ensure' => 'file',
          )
        end
      end
    end
  end
end
