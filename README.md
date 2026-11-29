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
