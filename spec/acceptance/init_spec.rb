# frozen_string_literal: true

require 'spec_helper_acceptance'

describe 'locales' do
  # These values have to be known while the example groups are defined, so they
  # cannot be implemented as let() blocks.
  # rubocop:disable RSpec/LeakyLocalVariable

  # Path of the file that contains the default LANG/LC_* settings. This mirrors
  # the logic in locales::params, which moved from /etc/default/locale to
  # /etc/locale.conf on recent Debian and Ubuntu releases.
  default_file = case fact('os.family')
                 when 'Debian'
                   case fact('os.name')
                   when 'Ubuntu', 'LinuxMint', 'Linuxmint', 'Pop!_OS'
                     if Gem::Version.new(fact('os.release.full')) >= Gem::Version.new('24.04')
                       '/etc/locale.conf'
                     else
                       '/etc/default/locale'
                     end
                   when 'Debian', 'Raspbian', 'Kali', 'Parrot'
                     if Gem::Version.new(fact('os.release.major')) >= Gem::Version.new('13')
                       '/etc/locale.conf'
                     else
                       '/etc/default/locale'
                     end
                   else
                     '/etc/default/locale'
                   end
                 when 'Suse'
                   '/etc/sysconfig/language'
                 else
                   '/etc/locale.conf'
                 end

  locales_package = case fact('os.family')
                    when 'Debian'
                      case fact('os.name')
                      when 'Ubuntu', 'LinuxMint', 'Linuxmint', 'Pop!_OS'
                        'locales'
                      else
                        'locales-all'
                      end
                    when 'RedHat'
                      'glibc-common'
                    when 'Suse'
                      'glibc-locale'
                    else
                      'glibc'
                    end

  # Only these platforms manage /etc/locale.gen and run locale-gen.
  locale_gen_file = '/etc/locale.gen' if %w[Debian Archlinux Gentoo].include?(fact('os.family'))

  suse = fact('os.family') == 'Suse'
  # rubocop:enable RSpec/LeakyLocalVariable

  context 'with defaults' do
    it_behaves_like 'an idempotent resource' do
      let(:manifest) { 'include locales' }

      describe package(locales_package) do
        it { is_expected.to be_installed }
      end

      describe file(default_file) do
        it { is_expected.to be_file }
        it { is_expected.to be_owned_by 'root' }
        it { is_expected.to be_mode '644' }
      end

      if locale_gen_file
        describe file(locale_gen_file) do
          it { is_expected.to be_file }
          its(:content) { is_expected.to match(%r{^en_US\.UTF-8 UTF-8$}) }
          its(:content) { is_expected.to match(%r{^de_DE\.UTF-8 UTF-8$}) }
        end
      end

      describe command('locale -a') do
        its(:exit_status) { is_expected.to eq 0 }
        its(:stdout) { is_expected.to match(%r{^en_US\.utf-?8$}i) }

        # Archlinux only ships a subset of the locale definitions.
        its(:stdout) { is_expected.to match(%r{^de_DE\.utf-?8$}i) } unless fact('os.family') == 'Archlinux'
      end

      if fact('os.family') == 'Debian'
        if default_file == '/etc/default/locale'
          describe file('/etc/locale.conf') do
            it { is_expected.not_to exist }
          end
        else
          describe file('/etc/default/locale') do
            it { is_expected.to be_symlink }
            it { is_expected.to be_linked_to '../locale.conf' }
          end
        end
      end
    end
  end

  context 'with custom locales and locale variables' do
    it_behaves_like 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          class { 'locales':
            locales        => ['en_US.UTF-8 UTF-8', 'en_GB.UTF-8 UTF-8'],
            default_locale => 'en_GB.UTF-8',
            lc_time        => 'en_US.UTF-8',
            lc_numeric     => 'en_US.UTF-8',
          }
        PUPPET
      end

      prefix = suse ? 'RC_' : ''

      describe file(default_file) do
        it { is_expected.to be_file }
        its(:content) { is_expected.to match(%r{^#{prefix}LANG="en_GB\.UTF-8"$}) }
        its(:content) { is_expected.to match(%r{^#{prefix}LC_TIME="en_US\.UTF-8"$}) }
        its(:content) { is_expected.to match(%r{^#{prefix}LC_NUMERIC="en_US\.UTF-8"$}) }
      end

      if locale_gen_file
        describe file(locale_gen_file) do
          its(:content) { is_expected.to match(%r{^en_US\.UTF-8 UTF-8$}) }
          its(:content) { is_expected.to match(%r{^en_GB\.UTF-8 UTF-8$}) }
        end
      end

      describe command('locale -a') do
        its(:exit_status) { is_expected.to eq 0 }
        its(:stdout) { is_expected.to match(%r{^en_GB\.utf-?8$}i) }
        its(:stdout) { is_expected.to match(%r{^en_US\.utf-?8$}i) }
      end
    end
  end

  # Only Debian-like systems provide /usr/share/i18n/SUPPORTED to link to.
  # /bin/true is used as locale-gen command so the test does not spend
  # minutes generating every locale on the machine.
  if fact('os.family') == 'Debian'
    context 'with all locales' do
      it_behaves_like 'an idempotent resource' do
        let(:manifest) do
          <<~PUPPET
            class { 'locales':
              locales        => ['ALL'],
              locale_gen_cmd => '/bin/true',
            }
          PUPPET
        end

        describe file('/etc/locale.gen') do
          it { is_expected.to be_symlink }
          it { is_expected.to be_linked_to '/usr/share/i18n/SUPPORTED' }
        end
      end
    end
  end

  # On Debian the locales package postinst rewrites /etc/locale.gen on every
  # upgrade/reconfigure: it comments all enabled locales, appends every
  # supported locale as a comment and re-enables the debconf selection (which
  # is derived from the current file). Incremental management must keep the
  # configured locales enabled and must not replace the file again.
  if fact('os.family') == 'Debian' && locale_gen_file
    context 'when the locales package is reconfigured' do
      let(:manifest) do
        <<~PUPPET
          class { 'locales':
            locales => ['en_US.UTF-8 UTF-8', 'en_GB.UTF-8 UTF-8'],
          }
        PUPPET
      end

      it 'keeps the configured locales and leaves the postinst comments alone' do
        apply_manifest(manifest, catch_failures: true)

        shell('dpkg-reconfigure -f noninteractive locales', acceptable_exit_codes: [0])

        after_reconfigure = shell('cat /etc/locale.gen').stdout
        expect(after_reconfigure).to match(%r{^en_US\.UTF-8 UTF-8$})
        expect(after_reconfigure).to match(%r{^en_GB\.UTF-8 UTF-8$})
        expect(after_reconfigure).to match(%r{^# en_US\.ISO-8859-15 ISO-8859-15$})

        apply_manifest(manifest, catch_failures: true)

        after_puppet = shell('cat /etc/locale.gen').stdout
        expect(after_puppet).to match(%r{^en_US\.UTF-8 UTF-8$})
        expect(after_puppet).to match(%r{^en_GB\.UTF-8 UTF-8$})
        expect(after_puppet).to match(%r{^# en_US\.ISO-8859-15 ISO-8859-15$})

        locale_a = shell('locale -a').stdout
        expect(locale_a).to match(%r{^en_US\.utf-?8$}i)
        expect(locale_a).to match(%r{^en_GB\.utf-?8$}i)
      end
    end
  end

  context 'with ensure absent and package management disabled' do
    # The package is left alone on purpose: removing the system libc package
    # on some distributions is not safe. This only verifies that the
    # configuration file is removed.
    it_behaves_like 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          class { 'locales':
            ensure            => 'absent',
            manage_package    => false,
            update_locale_pkg => false,
          }
        PUPPET
      end

      describe file(default_file) do
        it { is_expected.not_to exist }
      end

      if fact('os.family') == 'Debian'
        describe file('/etc/default/locale') do
          it { is_expected.not_to exist }
        end
      end
    end
  end
end
