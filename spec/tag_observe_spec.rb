require 'hakuban'


RSpec.describe Hakuban::TagObserveContract do

	it "can be created and dropped" do
		exchange = Hakuban::LocalExchange.new
		tag_expose = exchange.tag("xxx").observe
		tag_expose.drop
	end

	it "can successfully retrieve object state via promise" do
		exchange = Hakuban::LocalExchange.new
		tag_observe_contract = exchange.tag("yyy").observe
		object_expose_contract = exchange.object(["yyy"], "xxx").expose
		object_state_sink = object_expose_contract.next
		new_state = Hakuban::ObjectState.new("data", version: [1,2], format: ["t1"])
		object_state_sink.send(new_state)
		stream = tag_observe_contract.next
		state = stream.next
		expect(state.data).to eq "data"
		expect(state.format).to eq ["t1"]
		expect(state.version).to eq [1,2]
		expect(state.synchronized_us_ago).to eq 0
		descriptor = stream.descriptor
		expect(descriptor.json).to eq "xxx"
	end


	it "can successfully retrieve object state via 'ready'/'current' functions" do
		exchange = Hakuban::LocalExchange.new
		tag_observe_contract = exchange.tag("yyy").observe
		expect(tag_observe_contract.ready()).to eq []
		object_expose_contract = exchange.object(["yyy"], "xxx").expose
		object_state_sink = object_expose_contract.next()
		new_state = Hakuban::ObjectState.new("data", version: [1,2], format: ["t1"])
		expect(object_state_sink.current()).not_to be_nil
		object_state_sink.send(new_state)
		streams = tag_observe_contract.ready() 
		expect(streams).not_to be_nil
		expect(streams.size).to eq 1
		stream = streams[0]
		state = stream.current()
		expect(state.data).to eq "data"
		expect(state.format).to eq ["t1"]
		expect(state.version).to eq [1,2]
		expect(state.synchronized_us_ago).to eq 0
		stream.drop
		tag_observe_contract.drop
		expect(object_state_sink.current).to be_nil
		object_state_sink.drop
		expect(object_expose_contract.ready).to be_nil
	end

	it "can successfully retrieve object state via 'ready'/'current' functions, using blocks" do
		exchange = Hakuban::LocalExchange.new
		tag_observe_contract = exchange.tag("yyy").observe
		tag_observe_contract.ready { |ready|
			expect(ready).to eq []
		}
		object_expose_contract = exchange.object(["yyy"], "xxx").expose
		object_state_sink = object_expose_contract.next()
		new_state = Hakuban::ObjectState.new("data", version: [1,2], format: ["t1"])
		expect(object_state_sink.current()).not_to be_nil
		object_state_sink.send(new_state)
		tag_observe_contract.ready { |streams|
			expect(streams).not_to be_nil
			expect(streams.size).to eq 1
			stream = streams[0]
			stream.current { |state|
				expect(state.data).to eq "data"
				expect(state.format).to eq ["t1"]
				expect(state.version).to eq [1,2]
				expect(state.synchronized_us_ago).to eq 0
			}
		}
		tag_observe_contract.drop
		expect(object_state_sink.current).to be_nil
		object_state_sink.drop
		expect(object_expose_contract.ready).to be_nil
	end


	it "receives stream termination on contract termination" do  
		exchange = Hakuban::LocalExchange.new
		object_observe = exchange.tag("xxx").observe		

		thread = Thread.new {
			assert_order 1
			object_state_stream = object_observe.next
			assert_order 3
			expect(object_state_stream).to be_nil
		}

		sleep 0.1
		assert_order 2
		object_observe.terminate
		sleep 0.1
		assert_order 4
		thread.join
	end

end