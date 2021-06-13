require 'hakuban'
require_relative './cpu-usage.rb'


class Utilization < Hakuban::ObjectManager::ManagedObject
	include Hakuban::ObjectManager::ObservedObject
	include Hakuban::ObjectManager::ExposedObject
	
	attr_reader :id

	def initialize(contract, descriptor)
		super
		@id = descriptor.json["id"]
	end
end


id = "#{$$}@#{`hostname`.strip}"

hakuban = Hakuban::LocalNode.new
connector = Hakuban::WebsocketConnector.new("ws://localhost:3001").start(hakuban)
all_utilizations = hakuban.tag("utilizations").observe.manage(Utilization)
my_utilization = hakuban.object(["utilizations"],{id: id}).expose.manage(Utilization)

previous_cpu_usage_state = nil
loop {
	previous_cpu_usage_state, cpu_usage = CPU::current_usage(previous_cpu_usage_state)
	my_utilization.data = [cpu_usage]

	utilizations = all_utilizations.objects.values.sort_by(&:id).map { |utilization|
		[utilization.id, utilization.data&.first]
	}.select { |id, utilization| utilization }
	next sleep 1 if utilizations.empty?

	widest_id_width = utilizations.transpose[0].map(&:size).max
	utilizations.each.with_index { |(id, utilization), i|
		bars = utilization.map { |percentage| " ▁▂▃▄▅▆▇█"[percentage*9/100] }.join("")
		bg_color = [0,0,180 + (i % 2)*64]
		fg_color = [255,255,0]
		puts "%s -> \e[48;2;%i;%i;%im\e[38;2;%i;%i;%im%s\e[49m\e[39m"%([id.ljust(widest_id_width)]+bg_color+fg_color+[bars])
	}

	sleep 1
	#TODO: make this more friendly, save state, etc.
	print "\e[2J\e[f"
}