require 'hakuban/engine'
require_relative './cpu-usage.rb'


class CPUUtilizationEngine < ::Hakuban::Engine
	
	def init(exchange)
		contract = exchange.object(["utilizations"],{host: Socket.gethostname, process: $$}).expose

		Thread.new {
			previous_cpu_usage_state = nil
			contract.each { |state_sink|
				state_sink.each.thread.kill_on_next {
					loop {
						previous_cpu_usage_state, cpu_usage = CPU::current_usage(previous_cpu_usage_state)
						state_sink.send Hakuban::ObjectState.new({"percentage"=>cpu_usage}).json_serialize  if cpu_usage
						sleep 1
					}
				}
			}
		}

		contract
	end

end
