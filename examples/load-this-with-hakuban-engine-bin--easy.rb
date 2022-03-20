require 'hakuban/async'
require_relative './cpu-usage.rb'

id = "#{$$}@#{`hostname`.strip}"

my_utilization = $hakuban.object(["utilizations"],{id: id}).expose.manage.with_async { |object|
	previous_cpu_usage_state = nil
	loop {
		previous_cpu_usage_state, cpu_usage = CPU::current_usage(previous_cpu_usage_state)
		object.data = {"percentage"=>cpu_usage}  if cpu_usage
		sleep 1
	}
}
