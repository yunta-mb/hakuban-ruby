
RSpec.describe Hakuban::ObjectManager do

	class TestObjectManager < Hakuban::ObjectManager
	end

	
	it "Allows observing tags and exposing objects" do
		node = Hakuban::LocalNode.new
		tag_observe_managed = node.tag("xxx").observe.manage(TestObjectManager.new)
		object_expose_managed = node.object(["xxx"], "a").expose.manage(TestObjectManager.new)
		sleep 1
		expect(tag_observe_managed.size).to eq(1)
		object_expose_managed.state = [0], [], "data1"
		expect(tag_observe_managed.values.first.data).to eq("data1")
		state = tag_observe_managed.values.first.state
		expect(state.version).to eq([0])
		expect(state.data).to eq("data1")
		object_expose_managed.data = "data2"
		expect(tag_observe_managed.size).to eq(1)
		expect(tag_observe_managed.values.first.data).to eq("data2")
		state = tag_observe_managed.values.first.state
		expect(state.version[0]).to eq(1)
		expect(state.version.size).to eq(4)
		expect(state.data).to eq("data2")
		object_expose_managed.contract.drop
		sleep 0.1
		expect(tag_observe_managed.size).to eq(0)
		tag_observe_managed.drop
	end

	it "Allows exposing tags and observing objects" do
		node = Hakuban::LocalNode.new
		tag_expose_managed = node.tag("xxx").expose.manage(TestObjectManager.new)
		object_observe_managed = node.object(["xxx"], "a").observe.manage(TestObjectManager.new)
		expect(tag_expose_managed.size).to eq(1)
		tag_expose_managed[object_observe_managed.descriptor].state = [0], [], "data1"
		expect(object_observe_managed.data).to eq("data1")
		state = object_observe_managed.state
		expect(state.version).to eq([0])
		expect(state.data).to eq("data1")
		tag_expose_managed[object_observe_managed.descriptor].data = "data2"
		expect(tag_expose_managed.size).to eq(1)
		expect(object_observe_managed.data).to eq("data2")
		state = object_observe_managed.state
		expect(state.version[0]).to eq(1)
		expect(state.version.size).to eq(4)
		expect(state.data).to eq("data2")
		object_observe_managed.contract.drop
		sleep 0.1
		expect(tag_expose_managed.size).to eq(0)
		tag_expose_managed.drop
	end


end