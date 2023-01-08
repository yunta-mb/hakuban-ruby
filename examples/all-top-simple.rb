require 'hakuban'
require 'socket'
require_relative './cpu-usage.rb'


exchange = Hakuban::LocalExchange.new
connector = Hakuban::WebsocketConnector.new(exchange, "ws://localhost:3001")

my_utilization = exchange.object(["utilizations"],{host: Socket.gethostname, process: $$}).expose
all_utilizations = exchange.tag("utilizations").observe

previous_cpu_usage_state = nil

loop {
	previous_cpu_usage_state, cpu_usage = CPU::current_usage(previous_cpu_usage_state)
	my_utilization.ready { |state_sink|
		state_sink.send Hakuban::ObjectState.new({"percentage"=>cpu_usage}).json_serialize  if cpu_usage
	}

	all_utilizations.ready { |state_streams|
		state_streams.each { |state_stream|
			state_stream.current { |state|
				puts "#{state_stream.descriptor.json["host"]}:#{state_stream.descriptor.json["process"]} -> #{state.json_deserialize.data["percentage"]}"
			}
		}
	}

	sleep 1
	puts
}
