# locales module for Puppet

[![Build Status](https://github.com/saz/puppet-locales/workflows/CI/badge.svg)](https://github.com/saz/puppet-locales/actions?query=workflow%3ACI)

Manage locales via Puppet

## Usage

By default, en and de locales will be generated.

```
  class { 'locales': }
```

Configure a bunch of locales.

```
  class { 'locales':
    locales   => ['en_US.UTF-8 UTF-8', 'fr_CH.UTF-8 UTF-8'],
  }
```

Advanced usage allows you to select which locales will be configured as well as the default one.

```
  class { 'locales':
    default_locale  => 'en_US.UTF-8',
    locales         => ['en_US.UTF-8 UTF-8', 'fr_CH.UTF-8 UTF-8'],
  }
```

You can also set specific locale environment variables. See the locale man-page
for available LC_* environment variables and their descriptions:

```
  class { 'locales':
    default_locale  => 'en_US.UTF-8',
    locales         => ['en_US.UTF-8 UTF-8', 'fr_CH.UTF-8 UTF-8', 'en_DK.UTF-8 UTF-8', 'de_DE.UTF-8 UTF-8' ],
    lc_time         => 'en_DK.UTF-8',
    lc_paper        => 'de_DE.UTF-8',
  }
```

## Locale generation file

On platforms that use `locale-gen` (Debian/Ubuntu, Archlinux and Gentoo) the
module manages the file that `locale-gen` reads (`/etc/locale.gen`). By default
it does so incrementally: the locales listed in `locales` are enabled (or
added), and other enabled locales are commented out. This keeps the file stable
when a package postinst script rewrites it, for example on Debian/Ubuntu
package upgrades. See [issue #89](https://github.com/saz/puppet-locales/issues/89)
for details.

Incremental management requires the
[puppetlabs-augeas_core](https://forge.puppet.com/modules/puppetlabs/augeas_core)
and [puppetlabs-stdlib](https://forge.puppet.com/modules/puppetlabs/stdlib)
modules on the Puppet server, and the Augeas libraries, Ruby bindings and lenses
on the agent. If Augeas is not available, or if you prefer the file to contain
only the configured locales, switch back to full template management:

```
  class { 'locales':
    config_mode => 'template',
    locales     => ['en_US.UTF-8 UTF-8', 'de_DE.UTF-8 UTF-8'],
  }
```

`config_mode => 'incremental'` cannot be combined with `locales => ['ALL']`;
`ALL` always uses the `/usr/share/i18n/SUPPORTED` symlink.
