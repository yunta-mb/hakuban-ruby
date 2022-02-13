
RSpec.describe Hakuban::TagExpose do

	it "can be created and dropped" do
		node = Hakuban::LocalNode.new
		tag_expose = node.tag("xxx").expose
		tag_expose.drop
	end

	it "gets exposed object in object_descriptors list" do
		node = Hakuban::LocalNode.new
		tag_expose = node.tag("xxx").expose
		object_observe = node.object(["xxx"], "a").observe
		expect(tag_expose.object_descriptors).to eq [ object_observe.descriptor ]
	end

	it "can successfully change object state" do
		node = Hakuban::LocalNode.new
		tag_expose = node.tag("xxx").expose
		object_observe = node.object(["xxx"], "a").observe
		expect(tag_expose.set_object_state(object_observe.descriptor, [1], "data")).to be true
		state = object_observe.object_state
		expect(state.data).to eq "data"
		expect(state.version).to eq [1]
	end

	it "receives events" do
		node = Hakuban::LocalNode.new
		tag_expose = node.tag("xxx").expose
	
		tag_expose_events = Queue.new
		events = tag_expose.new_callback_event_queue
		events.callback_register { |descriptor, action| tag_expose_events.push([action, descriptor]) }	
		
		Thread.new {
			sleep 0.1
			object_observe = node.object(["xxx"], "a").observe
			sleep 0.1
			object_observe.drop
		}

		expect(tag_expose_events.shift).to eq [:insert, Hakuban::ObjectDescriptor.new(["xxx"], "a")]
		expect(tag_expose_events.shift).to eq [:change, Hakuban::ObjectDescriptor.new(["xxx"], "a")]
		expect(tag_expose_events.shift).to eq [:change, Hakuban::ObjectDescriptor.new(["xxx"], "a")]
		expect(tag_expose_events.shift).to eq [:remove, Hakuban::ObjectDescriptor.new(["xxx"], "a")]
	end

end