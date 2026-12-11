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
