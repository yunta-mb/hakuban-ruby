
RSpec.describe Hakuban::TagObserve do

	it "can be created and dropped" do
		node = Hakuban::LocalNode.new
		tag_expose = node.tag("xxx").observe
		tag_expose.drop
	end

	it "gets active object in object_descriptors list" do
		node = Hakuban::LocalNode.new
		tag_observe = node.tag("xxx").observe
		object_expose = node.object(["xxx"], "a").expose
		expect(tag_observe.object_descriptors).to eq [ object_expose.descriptor ]
	end

	it "can successfully retrieve object state" do
		node = Hakuban::LocalNode.new
		tag_observe = node.tag("xxx").observe
		object_expose = node.object(["xxx"], "a").expose
		expect(object_expose.set_object_state([1], "data")).to be true
		state = tag_observe.object_state(object_expose.descriptor)
		expect(state.data).to eq "data"
		expect(state.version).to eq [1]
	end

	it "receives events" do
		node = Hakuban::LocalNode.new
		tag_observe = node.tag("xxx").observe

		tag_observe_events = Queue.new		
		events = tag_observe.new_callback_event_queue
		events.callback_register { |descriptor, action| tag_observe_events.push([action, descriptor]) }

		Thread.new {
			sleep 0.1
			object_expose = node.object(["xxx"], "a").expose
			sleep 0.1
			object_expose.drop
		}
		
		expect(tag_observe_events.shift).to eq [:insert, Hakuban::ObjectDescriptor.new(["xxx"], "a")]
		expect(tag_observe_events.shift).to eq [:change, Hakuban::ObjectDescriptor.new(["xxx"], "a")]
		expect(tag_observe_events.shift).to eq [:change, Hakuban::ObjectDescriptor.new(["xxx"], "a")]
		expect(tag_observe_events.shift).to eq [:remove, Hakuban::ObjectDescriptor.new(["xxx"], "a")]
	end

end