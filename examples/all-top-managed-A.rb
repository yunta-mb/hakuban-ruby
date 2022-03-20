require 'hakuban/async'
require_relative './cpu-usage.rb'

Async do

	id = "#{$$}@#{`hostname`.strip}"
	hakuban = Hakuban::LocalNode.new
	connector = Hakuban::WebsocketConnector.new(hakuban, "ws://localhost:3001")


	my_utilization = hakuban.object(["utilizations"],{id: id}).expose.manage.with_async { |object|
		previous_cpu_usage_state = nil
		loop {
			previous_cpu_usage_state, cpu_usage = CPU::current_usage(previous_cpu_usage_state)
			object.data = {"percentage"=>cpu_usage}  if cpu_usage
			sleep 1
		}
	}


	all_utilizations = hakuban.tag("utilizations").observe.manage.with_async { |object|
		while object.next_change
			print "\e[2J\e[f" #TODO: make this more friendly, save state, etc.

			utilizations = all_utilizations.objects.map { |descriptor, object|
				[descriptor.json["id"], object.data&.dig("percentage")]
			}.select { |id, utilization| utilization }.sort

			widest_id_width = utilizations.transpose[0]&.map(&:size)&.max
			utilizations.each.with_index { |(id, utilization), i|
				bars = utilization.map { |percentage| " ▁▂▃▄▅▆▇█"[percentage/11.2222] }.join("")
				bg_color = [0,0,180 + (i % 2)*64]
				fg_color = [255,255,0]
				puts "%s -> \e[48;2;%i;%i;%im\e[38;2;%i;%i;%im%s\e[49m\e[39m"%([id.ljust(widest_id_width)]+bg_color+fg_color+[bars])
			}
		end
	}

end
