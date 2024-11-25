#!/bin/sh
./bin/rails db:migrate
bundle exec puma -e production -p 80 -S /tmp/puma -C config/puma.rb