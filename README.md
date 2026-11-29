# Sloop Base

Shared Rails application helpers for reading application configuration and
credentials.

## Installation

Add this line to your application's Gemfile:

```ruby
gem "sloop-base"
```

Then require it from the application:

```ruby
require "sloop/base"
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
sloop-base init app_name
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

## Releasing

Sign in to RubyGems with `gem signin`, update `lib/sloop/base/version.rb` to
an unpublished version, and run `rake release` from the repository. This builds
the gem and publishes it to RubyGems.org; the account must have permission to
publish `sloop-base`. Rake must be installed.
