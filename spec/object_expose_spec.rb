
RSpec.describe Hakuban::ObjectExpose do

	it "can be created and dropped" do
		node = Hakuban::LocalNode.new
		object_expose = node.object([],"xxx").expose
		object_expose.drop
	end

	it "can successfully change object state" do
		node = Hakuban::LocalNode.new
		object_expose = node.object([],"xxx").expose
		object_observe = node.object([], "xxx").observe
		expect(object_expose.set_object_state([1], "data")).to be true
		state = object_observe.object_state
		expect(state.data).to eq "data"
		expect(state.version).to eq [1]
	end

	it "receives events" do
		node = Hakuban::LocalNode.new
		object_expose_events = []
		object_expose = node.object([], "xxx").expose

		object_expose_events = Queue.new		
		events = object_expose.new_callback_event_queue
		events.callback_register { |descriptor, action| object_expose_events.push([action, descriptor]) }

		expect(object_expose_events.shift).to eq [:insert, object_expose.descriptor]
		expect(object_expose.assignment).to be 0

		object_observe = node.object([], "xxx").observe
		expect(object_expose_events.shift).to eq [:change, object_observe.descriptor]
		expect(object_expose.assignment).to be > 0

		object_observe.drop
		expect(object_expose_events.shift).to eq [:change, object_expose.descriptor]
		expect(object_expose.assignment).to be 0
	end

end