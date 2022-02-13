
RSpec.describe Hakuban::ObjectObserve do

	it "can be created and dropped" do
		node = Hakuban::LocalNode.new
		object_observe = node.object([],"xxx").observe
		object_observe.drop
	end

	it "can successfully retrieve object state" do
		node = Hakuban::LocalNode.new
		object_observe = node.object([],"xxx").observe
		object_expose = node.object([], "xxx").expose
		expect(object_expose.set_object_state([1], "data")).to be true
		state = object_observe.object_state
		expect(state.data).to eq "data"
		expect(state.version).to eq [1]
	end

	#this one's nasty. there is no reader for "active" state, but we rely on events being fired for the change of it.
	it "receives events" do  
		node = Hakuban::LocalNode.new
		object_observe_events = []
		object_observe = node.object([], "xxx").observe
		
		object_observe_events = Queue.new		
		events = object_observe.new_callback_event_queue
		events.callback_register { |descriptor, action| object_observe_events.push([action, descriptor]) }

		expect(object_observe_events.shift).to eq [:insert, object_observe.descriptor]
		expect(object_observe.object_state).to be_nil

		object_expose = node.object([], "xxx").expose
		expect(object_expose.assignment).to be > 0
		expect(object_observe_events.shift).to eq [:change, object_expose.descriptor]
		expect(object_observe.object_state).to be_nil

		expect(object_expose.set_object_state([1], "data", assignment: object_expose.assignment)).to be true
		expect(object_observe_events.shift).to eq [:change, object_expose.descriptor]
		expect(object_observe.object_state).not_to be_nil
		expect(object_observe.object_state.synchronized).to be == 0

		object_expose.drop
		expect(object_observe_events.shift).to eq [:change, object_observe.descriptor]
		expect(object_observe.object_state).not_to be_nil
		expect(object_observe.object_state.synchronized).to be > 0
	end

end