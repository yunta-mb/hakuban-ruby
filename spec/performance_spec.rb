
RSpec.describe Hakuban::ObjectObserve do

	it "can successfully retrieve object state" do
	end

	#this one's nasty. there is no reader for "active" state, but we rely on events being fired for the change of it.
	it "receives events" do  
		node = Hakuban::LocalNode.new
		object_observe_events = []
		object_observe = node.object([], "xxx").observe
		object_observe.send_events_to(object_observe_events)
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