
RSpec.describe Hakuban::ObjectObserve do

	it "can successfully retrieve object state" do
	end

	#this one's nasty. there is no reader for "active" state, but we rely on events being fired for the change of it.
	it "receives events" do  
		node = Hakuban::LocalNode.new

		object_observe = node.object([], "xxx").observe

		object_observe_events = []
		events = object_observe.new_callback_event_queue
		events.callback_register { |descriptor, action| object_observe_events.push([action, descriptor]) }

		expect(object_observe_events.shift).to eq [:insert, object_observe.descriptor]
		#expect(object_observe.assigned).to be false   # ACTIVE
		object_expose = node.object([], "xxx").expose
		#expect(object_expose.assigned).to be true   # ACTIVE
		expect(object_observe_events.shift).to eq [:change, object_expose.descriptor]
		object_expose.drop
		#expect(object_expose.assigned).to be false   # ACTIVE
		expect(object_observe_events.shift).to eq [:change, object_observe.descriptor]
	end

end