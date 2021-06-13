require 'hakuban'


node = LocalNode.new
connector = WebsocketConnector.new("ws://localhost:3001#diff-request=false,diff-produce=false").start(node)
object_observe = node.object([], ARGV[0]).observe
object_observe.send_events_to(object_observe_events = Queue.new)
object_observe_events.shift
object_expose = node.object([], ARGV[1]).expose
while not object_expose.assigned; end
100000.times { |i|
	print "."
	object_expose.state([i], [], "data#{i}")
	loop {
		(state = object_observe.state)
		break  if (state.data == "data#{i}" and state.version == [i]) or (state.data == "data#{i+1}" and state.version == [i+1])
		object_observe_events.shift
	}
}
sleep 1

