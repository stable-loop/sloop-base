# Sloop Base

Shared Rails application helpers for reading application configuration and
credentials.

## Installation

Add this line to your application's Gemfile:

```ruby
gem "sloop-base", github: "stable-loop/sloop-base", require: "sloop/base"
```

The gem provides the top-level `App` and `Cred` helpers:

```ruby
App[:name]
Cred[:database_password]
```

## Creating an application

With the gem and Rails installed, to change into the new application
automatically in Bash, add this line to
`~/.bashrc` and reload it (or run the line in your current shell):

```bash
source "$(ruby -e 'print Gem::Specification.find_by_name("sloop-base").full_gem_path')/lib/sloop/base/sloop-base.bash"
```

Then run:

```sh
sloop-base new app_name
```

This creates a Rails application with PostgreSQL, importmap and Bootstrap,
ignores `.idea/`, adds `sloop-base` to the Gemfile, runs `bundle install`, and installs a database
configuration based on the Menufio template. The Bash function changes into the application directory only on
success; without it, change directory manually. The configuration uses
`Cred[:db_user]` and `Cred[:db_pass]`; create those credentials with the
`cred` console command before accessing the database.
The warning includes an example with a randomly generated 24-character
production password; configure the PostgreSQL user with the same password.
After creating the credentials, create the database and start the server:

```sh
rails db:create
rails s
```

## Application skeleton

From the root of a Rails application with `sloop-base` installed, run:

```sh
bundle exec sloop-base skeleton
```

The engine supplies the documentation pages, layouts, PWA, localization,
pricing features and Stimulus controllers. The command adds their routes,
copies the default `config/features.yml` and navigation images when missing,
removes the generated ERB layout and PWA manifest files so the engine's Haml
views can be used, and configures the documentation stylesheet. The application must have an importmap and
Bootstrap CSS setup. Without authentication the public pages remain usable;
install and initialize `sloop-auth` to enable the sign-in links.

## Releasing

Sign in to RubyGems with `gem signin`, then run the release task from the
repository. It increments the final number of the current version by default:

```sh
rake release
```

You can also provide the version explicitly:

```sh
rake 'release[1.0.2]'
```

The task updates and stages the version, builds the gem, then commits and pushes
the staged changes to `origin main` before publishing the gem to RubyGems.org.
Other unstaged or untracked files are not staged automatically. The generated
gem artifact is removed when finished. The account must have permission to
publish `sloop-base`.
