require 'hakuban/engine'
require_relative './cpu-usage.rb'

class CPUUtilizationEngine < ::Hakuban::Engine
	
	def init(hakuban)
		id = "#{$$}@#{`hostname`.strip}"

		hakuban.object(["utilizations"],{id: id}).expose.manage.with_thread { |object|
			previous_cpu_usage_state = nil
			loop {
				previous_cpu_usage_state, cpu_usage = CPU::current_usage(previous_cpu_usage_state)
				object.data = {"percentage"=>cpu_usage}  if cpu_usage
				sleep 1
			}
		}
	end

end
