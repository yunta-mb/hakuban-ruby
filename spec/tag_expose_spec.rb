require 'hakuban'


RSpec.describe Hakuban::TagExposeContract do

	it "can be created and dropped" do
		exchange = Hakuban::LocalExchange.new
		tag_expose = exchange.tag("xxx").expose
		tag_expose.drop
	end


	it "can successfully set object state via promise" do
		exchange = Hakuban::LocalExchange.new
		object_observe_contract = exchange.object(["yyy"],"xxx").observe
		tag_expose_contract = exchange.tag("yyy").expose
		object_state_sink = tag_expose_contract.next
		new_state = Hakuban::ObjectState.new("data", version: [1,2], format: ["t1"])
		object_state_sink.send(new_state)
		stream = object_observe_contract.next
		state = stream.next
		expect(state.data).to eq "data"
		expect(state.format).to eq ["t1"]
		expect(state.version).to eq [1,2]
		expect(state.synchronized_us_ago).to eq 0
		descriptor = stream.descriptor
		expect(descriptor.json).to eq "xxx"
	end


	it "can successfully set object state via 'ready'/'current' functions" do
		exchange = Hakuban::LocalExchange.new
		object_observe_contract = exchange.object(["yyy"],"xxx").observe
		expect(object_observe_contract.ready()).to be_nil
		tag_expose_contract = exchange.tag("yyy").expose
		object_state_sinks = tag_expose_contract.ready()
		expect(object_state_sinks).not_to be_nil
		expect(object_state_sinks.size).to eq 1
		object_state_sink = object_state_sinks[0]
		#object_state_sink.send(JsonState.new([1], "data"))
		new_state = Hakuban::ObjectState.new("data", version: [1,2], format: ["t1"])
		expect(object_state_sink.current()).not_to be_nil
		object_state_sink.send(new_state)
		stream = object_observe_contract.ready()
		state = stream.current()
		expect(state.data).to eq "data"
		expect(state.format).to eq ["t1"]
		expect(state.version).to eq [1,2]
		expect(state.synchronized_us_ago).to eq 0
		stream.drop
		object_observe_contract.drop
		expect(object_state_sink.current).to be_nil
		object_state_sink.drop
		expect(tag_expose_contract.ready).to eq []
	end


	it "can successfully set object state via 'ready'/'current' functions, using blocks" do
		exchange = Hakuban::LocalExchange.new
		tag_expose_contract = exchange.tag("yyy").expose
		tag_expose_contract.ready { |ready|
			expect(ready).to eq []
		}
		object_observe_contract = exchange.object(["yyy"],"xxx").observe
		tag_expose_contract.ready { |object_state_sinks|
			expect(object_state_sinks).not_to be_nil
			expect(object_state_sinks.size).to eq 1
			object_state_sink = object_state_sinks[0]
			new_state = Hakuban::ObjectState.new("data", version: [1,2], format: ["t1"])
			object_state_sink.current { |object_state_sink_params|
				expect(object_state_sink_params).not_to be_nil
			}
			object_state_sink.send(new_state)
		}
		object_observe_contract.ready { |stream|
			stream.current { |state|
				expect(state.data).to eq "data"
				expect(state.format).to eq ["t1"]
				expect(state.version).to eq [1,2]
				expect(state.synchronized_us_ago).to be > 0
			}
		}
		object_observe_contract.drop
		tag_expose_contract.ready { |ready|
			expect(ready).to eq []
		}
	end


	it "receives stream termination on contract termination" do  
		exchange = Hakuban::LocalExchange.new
		object_expose = exchange.tag("xxx").expose		

		thread = Thread.new {
			assert_order 1
			object_state_sink = object_expose.next
			assert_order 3
			expect(object_state_sink).to be_nil
		}

		sleep 0.1
		assert_order 2
		object_expose.terminate
		sleep 0.1
		assert_order 4
		thread.join
	end


end