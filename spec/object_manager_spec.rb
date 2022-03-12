require 'hakuban/async'
require 'hakuban/thread'


def check_async_and_thread
	Async {
		yield :with_async
	}.wait
	Thread.new {
		yield :with_thread
	}.join
end

RSpec.describe Hakuban::AsyncObjectManager do


	it "Allows observing tags and exposing objects" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			tag_observe_managed = node.tag("xxx").observe.manage.send(async_interface)
			object_expose_managed = node.object(["xxx"], "a").expose.manage.send(async_interface)
			sleep 0.1
			expect(tag_observe_managed.objects.size).to eq(0)
			expect(object_expose_managed.objects.size).to eq(1)
			object_expose_managed.object.state = [0], "data1"
			sleep 0.1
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
			tag_expose_managed = node.tag("xxx").expose.manage.send(async_interface)
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
			sleep 0.1
			expect(tag_expose_managed.objects.size).to eq(1)
			expect(object_observe_managed.objects.size).to eq(0)
			tag_expose_managed.objects[object_observe_managed.contract.descriptor].state = [0], "data1"
			sleep 0.1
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

	it "Runs async loop of ObjectObserve when first data arrives, and delivers changes through object.next_change " do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			proc_started = false
			proc_next_change_triggered = false
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface) { |object|
				proc_started = true
				object.next_change  #TODO: maybe this should be triggered by SECOND data change only?
				proc_next_change_triggered = true
				nil  while object.next_change
			}
			sleep 0.1
			expect(proc_started).to eq false
			object_expose_managed = node.object(["xxx"], "a").expose.manage.send(async_interface)
			sleep 0.1
			expect(proc_started).to eq false
			object_expose_managed.object.data = "data1"
			sleep 0.1
			expect(proc_started).to eq true
			expect(proc_next_change_triggered).to eq true
			object_observe_managed.drop
			object_expose_managed.drop
		}
	end

	it "Runs async loop of ObjectExpose when observer appears, and delivers changes through object.next_change " do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			proc_started = false
			proc_next_change_triggered = false
			object_expose_managed = node.object(["xxx"], "a").expose.manage.send(async_interface) { |object|
				proc_started = true
				object.next_change  #TODO: maybe this shouldn't get triggered by this test?
				proc_next_change_triggered = true
				nil  while object.next_change
			}
			sleep 0.1
			expect(proc_started).to eq false
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
			sleep 0.1
			expect(proc_started).to eq true
			expect(proc_next_change_triggered).to eq true
			object_observe_managed.drop
			object_expose_managed.drop
		}
	end

	it "Runs async loop of TagObserve when first data arrives, and delivers changes through object.next_change " do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			proc_started = false
			proc_next_change_triggered = false
			tag_observe_managed = node.tag("xxx").observe.manage.send(async_interface) { |object|
				proc_started = true
				object.next_change
				proc_next_change_triggered = true
				nil  while object.next_change
			}
			sleep 0.1
			expect(proc_started).to eq false
			object_expose_managed = node.object(["xxx"], "a").expose.manage.send(async_interface)
			sleep 0.1
			expect(proc_started).to eq false
			object_expose_managed.object.data = "data1"
			sleep 0.1
			expect(proc_started).to eq true
			expect(proc_next_change_triggered).to eq true
			tag_observe_managed.drop
			object_expose_managed.drop
		}
	end

	it "Runs async loop of TagExpose when observer appears, and delivers changes through object.next_change " do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			proc_started = false
			proc_next_change_triggered = false
			tag_expose_managed = node.tag("xxx").expose.manage.send(async_interface) { |object|
				proc_started = true
				object.next_change
				proc_next_change_triggered = true
				nil  while object.next_change
			}
			sleep 0.1
			expect(proc_started).to eq false
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
			sleep 0.1
			expect(proc_started).to eq true
			expect(proc_next_change_triggered).to eq true
			tag_expose_managed.drop
			object_observe_managed.drop
		}
	end

	it "delivers object.next_change events even if it got triggered before next_change call" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			marker = false
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface) { |object|
				sleep 0.2
				object.next_change  #TODO: this should not actually trigger or first data assignment?
				marker = true
			}
			expect(marker).to eq false
			object_expose_managed = node.object(["xxx"], "a").expose.manage.send(async_interface)
			sleep 0.1
			object_expose_managed.object.data = "data1"
			sleep 0.3
			expect(marker).to eq true
			object_observe_managed.drop
			object_expose_managed.drop
		}
	end

	it "Desynchronizes object when async lambda ends" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			lambda_run_times = 0
			object_expose_managed = node.object(["xxx"], "a").expose.manage.send(async_interface) { |object|
				lambda_run_times += 1
				if lambda_run_times > 1
					nil  while object.next_change
				else
					sleep 0.1
					object.next_change
					object.data = 123
					sleep 0.2
					#object_expose_managed.drop_nonblock
				end
			}
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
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
			lambda_run_times = 0
			tag_expose_managed = node.tag("xxx").expose.manage.send(async_interface) { |object|
				lambda_run_times += 1
				if lambda_run_times > 1
					nil  while object.next_change
				else
					object.next_change
					object.data = 123
					sleep 0.2
				end
			}
			sleep 0.1
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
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
			object_expose_managed = node.tag("xxx").expose.manage.send(async_interface) { |object|
				marker += 1
				sleep 0.6
				expect(marker).to eq 1
				marker -= 1
				counter += 1
			}
			sleep 0.1
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
			sleep 0.1
			object_observe_managed.drop
			sleep 0.1
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
			sleep 0.1
			object_observe_managed.drop
			sleep 1.8
			expect(marker).to eq 0
			expect(counter).to eq 1
			object_expose_managed.drop
		}
	end


	it "Reruns the block on exceptions" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			proc_started = 0
			object_expose_managed = node.object(["xxx"], "a").expose.manage.retry_backoff([0.001,0.01,0.1,1,10]).send(async_interface) { |object|
				proc_started += 1
				raise "whatever"
			}
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
			sleep 5
			expect(proc_started).to eq 5
			object_observe_managed.drop
			object_expose_managed.drop
		}
	end


	it "Delays rerun on exception" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			test_started_at = Time.new
			proc_started_at = []
			object_expose_managed = node.object(["xxx"], "a").expose.manage.retry_backoff(0.1,0.5,1).send(async_interface) { |object|
				proc_started_at << Time.new - test_started_at
				raise "whatever"
			}
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
			sleep 3
			[0.001304608, 0.102225375, 0.603836109, 1.605968387, 2.608056943].zip(proc_started_at).each { |expected, found|
				raise  if expected > found + 0.1 or expected < found - 0.1
			}
			object_observe_managed.drop
			object_expose_managed.drop
		}
	end


	it "Can heal from exception delay" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			test_started_at = Time.new
			proc_started_at = []
			object_expose_managed = node.object(["xxx"], "a").expose.manage.retry_backoff(0.1,0.2).send(async_interface) { |object|
				proc_started_at << Time.new - test_started_at
				if proc_started_at.size != 3
				else
					sleep 2
				end
				raise "whatever"
			}
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
			sleep 3
			[0.001249456, 0.101819358, 0.302497336, 2.405478002, 2.606467107, 2.807233265].zip(proc_started_at).each { |expected, found|
				raise  if expected > found + 0.1 or expected < found - 0.1
			}
			object_observe_managed.drop
			object_expose_managed.drop
		}
	end

	it "Can kill lambda on object deactivation" do
		check_async_and_thread { |async_interface|
			node = Hakuban::LocalNode.new
			proc_started = 0
			object_expose_managed = node.object(["xxx"], "a").expose.manage.terminate_on_deactivation.send(async_interface) { |object|
				proc_started += 1
				sleep 1000
			}
			sleep 0.1
			expect(proc_started).to eq 0
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
			sleep 0.1
			expect(proc_started).to eq 1
			object_observe_managed.drop
			sleep 0.1
			expect(object_expose_managed.object).to be_nil
			object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
			sleep 0.1
			expect(proc_started).to eq 2
			object_observe_managed.drop
			object_expose_managed.drop
		}
	end


	# it "Can re-raise exception" do
	# 	check_async_and_thread { |async_interface|
	# 		node = Hakuban::LocalNode.new
	# 		object_expose_managed = node.object(["xxx"], "a").expose.manage.on_exception(:raise).send(async_interface) { |object|
	# 			raise 1/0
	# 		}
	# 		sleep 0.1
	# 		object_observe_managed = node.object(["xxx"], "a").observe.manage.send(async_interface)
	# 		sleep 0.1
	# 		object_observe_managed.drop
	# 		object_expose_managed.drop
	# 	}
	# end
	
end