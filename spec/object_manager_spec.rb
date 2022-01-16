require 'hakuban/async'
require 'hakuban/thread'


def check_async_and_thread
	Async {
		yield :async
	}.wait
	Thread.new {
		yield :thread
	}.join
end

RSpec.describe Hakuban::AsyncObjectManager do

	
	it "Allows observing tags and exposing objects" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			tag_observe_managed = node.tag("xxx").observe.send(async_interface)
			object_expose_managed = node.object(["xxx"], "a").expose.send(async_interface)
			sleep 0.1
			expect(tag_observe_managed.objects.size).to eq(1)
			object_expose_managed.object.state = [0], "data1"
			expect(tag_observe_managed.objects.values.first.data).to eq("data1")
			state = tag_observe_managed.objects.values.first.state
			expect(state.version).to eq([0])
			expect(state.data).to eq("data1")
			object_expose_managed.object.data = "data2"
			expect(tag_observe_managed.objects.size).to eq(1)
			expect(tag_observe_managed.objects.values.first.data).to eq("data2")
			state = tag_observe_managed.objects.values.first.state
			expect(state.version[0]).to eq(1)
			expect(state.version.size).to eq(4)
			expect(state.data).to eq("data2")
			object_expose_managed.drop
			sleep 0.1
			expect(tag_observe_managed.objects.size).to eq(0)
			tag_observe_managed.drop
		}
	end

	it "Allows exposing tags and observing objects" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			tag_expose_managed = node.tag("xxx").expose.send(async_interface)
			object_observe_managed = node.object(["xxx"], "a").observe.send(async_interface)
			sleep 0.1
			expect(tag_expose_managed.objects.size).to eq(1)
			tag_expose_managed.objects[object_observe_managed.object.descriptor].state = [0], "data1"
			expect(object_observe_managed.object.data).to eq("data1")
			state = object_observe_managed.object.state
			expect(state.version).to eq([0])
			expect(state.data).to eq("data1")
			tag_expose_managed.objects[object_observe_managed.object.descriptor].data = "data2"
			expect(tag_expose_managed.objects.size).to eq(1)
			expect(object_observe_managed.object.data).to eq("data2")
			state = object_observe_managed.object.state
			expect(state.version[0]).to eq(1)
			expect(state.version.size).to eq(4)
			expect(state.data).to eq("data2")
			object_observe_managed.drop
			sleep 0.1
			expect(tag_expose_managed.objects.size).to eq(0)
			tag_expose_managed.drop
		}
	end

	it "Runs async loop of ObjectObserve and delivers changes through object.next_change " do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			marker = false
			object_observe_managed = node.object(["xxx"], "a").observe.send(async_interface) { |object|
				object.next_change
				marker = true
			}
			sleep 0.1
			expect(marker).to eq false
			object_expose_managed = node.object(["xxx"], "a").expose.send(async_interface)
			sleep 0.1
			expect(marker).to eq true
			object_observe_managed.drop
			object_expose_managed.drop
		}
	end

	it "Runs async loop of ObjectExpose and delivers changes through object.next_change " do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			marker = false
			object_expose_managed = node.object(["xxx"], "a").expose.send(async_interface) { |object|
				object.next_change
				marker = true
			}
			sleep 0.1
			expect(marker).to eq false
			object_observe_managed = node.object(["xxx"], "a").observe.send(async_interface)
			sleep 0.1
			expect(marker).to eq true
			object_observe_managed.drop
			object_expose_managed.drop
		}
	end

	it "Runs async loop of TagObserve and delivers changes through object.next_change " do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			marker = false
			tag_observe_managed = node.tag("xxx").observe.send(async_interface) { |object|
				object.next_change
				marker = true
			}
			sleep 0.1
			expect(marker).to eq false
			object_expose_managed = node.object(["xxx"], "a").expose.send(async_interface)
			sleep 0.1
			expect(marker).to eq true
			tag_observe_managed.drop
			object_expose_managed.drop
		}
	end

	it "Runs async loop of TagExpose and delivers changes through object.next_change " do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			marker = false
			tag_expose_managed = node.tag("xxx").expose.send(async_interface) { |object|
				object.next_change
				marker = true
			}
			sleep 0.1
			expect(marker).to eq false
			object_observe_managed = node.object(["xxx"], "a").observe.send(async_interface)
			sleep 0.1
			expect(marker).to eq true
			tag_expose_managed.drop
			object_observe_managed.drop
		}
	end

	it "delivers object.next_change events even if it got triggered before next_change call" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			marker = false
			object_observe_managed = node.object(["xxx"], "a").observe.send(async_interface) { |object|
				sleep 0.2
				object.next_change
				marker = true
			}
			expect(marker).to eq false
			object_expose_managed = node.object(["xxx"], "a").expose.send(async_interface)
			sleep 0.3
			expect(marker).to eq true
			object_observe_managed.drop
			object_expose_managed.drop
		}
	end

	it "Desynchronizes object when async lambda ends" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			object_expose_managed = node.object(["xxx"], "a").expose.send(async_interface) { |object|
				sleep 0.1
				object.next_change
				object.data = 123
				sleep 0.2
				object_expose_managed.drop_nonblock
			}
			object_observe_managed = node.object(["xxx"], "a").observe.send(async_interface)
			sleep 0.2
			expect(object_observe_managed.object.state.synchronized).to eq 0
			sleep 0.3
			expect(object_observe_managed.object.state.synchronized).to be > 0
			object_expose_managed.drop
			object_observe_managed.drop
		}
	end

	it "Desynchronizes tag-exposed object when async lambda ends" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			tag_expose_managed = node.tag("xxx").expose.send(async_interface) { |object|
				object.next_change
				object.data = 123
				sleep 0.2
			}
			sleep 0.1
			object_observe_managed = node.object(["xxx"], "a").observe.send(async_interface)
			sleep 0.1
			expect(object_observe_managed.object.state.synchronized).to eq 0
			sleep 0.3
			expect(object_observe_managed.object.state.synchronized).to be > 0
			tag_expose_managed.drop
			object_observe_managed.drop
		}
	end

	it "Guarantees that async blocks for single descriptor don't coexecute" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			marker = 0
			counter = 0
			object_expose_managed = node.tag("xxx").expose.send(async_interface) { |object|
				marker += 1
				sleep 0.6
				expect(marker).to eq 1
				marker -= 1
				counter += 1
			}
			sleep 0.1
			object_observe_managed = node.object(["xxx"], "a").observe.send(async_interface)
			sleep 0.1
			object_observe_managed.drop
			sleep 0.1
			object_observe_managed = node.object(["xxx"], "a").observe.send(async_interface)
			sleep 0.1
			object_observe_managed.drop
			sleep 1.8
			expect(marker).to eq 0
			expect(counter).to eq 1
			object_expose_managed.drop
		}
	end


end