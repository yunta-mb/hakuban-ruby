require 'hakuban'
require 'async'
require_relative './cpu-usage.rb'

Async do

	exchange = Hakuban::LocalExchange.new
	connector = Hakuban::WebsocketConnector.new(exchange, "ws://localhost:3001")

	Async do
	 	exchange.object(["utilizations"],{host: Socket.gethostname, process: $$}).expose { |contract|
			previous_cpu_usage_state = nil
			contract.each { |state_sink|
				while state_sink.current
					previous_cpu_usage_state, cpu_usage = CPU::current_usage(previous_cpu_usage_state)
					state_sink.send Hakuban::ObjectState.new({"percentage"=>cpu_usage}).json_serialize  if cpu_usage
					sleep 1
				end
			}
		}
	end

	Async do
		exchange.tag("utilizations").observe { |contract|
			all_utilizations = {}
			contract.each.async { |state_stream|
				remote_id = "#{state_stream.descriptor.json["host"]}:#{state_stream.descriptor.json["process"]}"
				state_stream.each { |state|
					all_utilizations[remote_id] = state.json_deserialize.data["percentage"]

					print "\e[2J\e[f" #TODO: make this more friendly, save state, etc.
					widest_id_width = all_utilizations.keys.map(&:size)&.max
					all_utilizations.to_a.sort.each.with_index { |(remote_id, utilization), i|
						bars = utilization.map { |percentage| " ▁▂▃▄▅▆▇█"[percentage/11.2222] }.join("")
						bg_color = [0,0,180 + (i % 2)*64]
						fg_color = [255,255,0]
						puts "%s -> \e[48;2;%i;%i;%im\e[38;2;%i;%i;%im%s\e[49m\e[39m"%([remote_id.ljust(widest_id_width)]+bg_color+fg_color+[bars])
					}
				}
				all_utilizations.delete(remote_id)
			}
		}
	end

end
