require 'hakuban'
require 'async'

RSpec.describe Hakuban::Stream do

	it "can be used to iterate over items synchronously     ,         dropping items" do
		exchange = Hakuban::LocalExchange.new

		go = Queue.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					expect(go.pop).to eq "d1"
					object_state_sink.send Hakuban::ObjectState.new("d2")
					expect(go.pop).to eq "d2"
				}
			}
		}

		t2 = Thread.new {
			exchange.tag("aaa").observe { |tag_observe_contract|
				tag_observe_contract.next { |object_state_stream|
					previous_state = nil
					object_state_stream.each { |state|
						if previous_state
							expect(previous_state.dropped?).to eq true
						end
						if state.data == "d1"
							go.push "d1"
						elsif state.data == "d2"
							go.push "d2"
						else
							# :unreachable:
							raise
							# :unreachable:
						end
						previous_state = state
					}
				}
			}
		}

		t1.join
		t2.join
	end


	it "can be used to iterate over items synchronously     , without dropping items" do
		exchange = Hakuban::LocalExchange.new

		go = Queue.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					expect(go.pop).to eq "d1"
					object_state_sink.send Hakuban::ObjectState.new("d2")
					expect(go.pop).to eq "d2"
				}
			}
		}

		t2 = Thread.new {
			exchange.tag("aaa").observe { |tag_observe_contract|
				tag_observe_contract.next { |object_state_stream|
					previous_state = nil
					object_state_stream.each.without_implicit_drop { |state|
						if previous_state
							expect(previous_state.dropped?).to eq false
						end
						if state.data == "d1"
							go.push "d1"
						elsif state.data == "d2"
							go.push "d2"
						else
							# :unreachable:
							raise
							# :unreachable:
						end
						previous_state = state
					}
				}
			}
		}

		t1.join
		t2.join
	end


	it "can be used to iterate over items with Async  blocks,         dropping items, not killing tasks" do
		exchange = Hakuban::LocalExchange.new

		go = Queue.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					expect(go.pop).to eq "d1"
					object_state_sink.send Hakuban::ObjectState.new("d2")
					expect(go.pop).to eq "d2"
					object_state_sink.send Hakuban::ObjectState.new("end")
					expect(go.pop).to eq "end"
				}
			}
		}

		t2 = Thread.new {
			Async {
				exchange.tag("aaa").observe { |tag_observe_contract|
					tag_observe_contract.next { |object_state_stream|
						d1_state = nil
						d2_state = nil
						d1_task = nil
						d1_task_go = Queue.new
						d2_task = nil
						d2_task_go = Queue.new
						object_state_stream.each.async { |state|
							if state.data == "d1"
								d1_state = state
								d1_task = :running
								go.push "d1"
								d1_task_go.pop
								d1_task = :exit
							elsif state.data == "d2"
								d2_state = state
								d2_task = :running
								go.push "d2"
								d2_task_go.pop
								d2_task = :exit
							else
								go.push "end"
							end
						}
						expect(d1_state.data).to eq "d1"
						expect(d2_state.data).to eq "d2"
						expect(d1_state.dropped?).to eq false
						expect(d2_state.dropped?).to eq false
						expect(d1_task).to eq :running
						expect(d2_task).to eq :running
						d1_task_go.push true
						sleep 0.1
						expect(d1_state.data).to eq "d1"
						expect(d2_state.data).to eq "d2"
						expect(d1_state.dropped?).to eq true
						expect(d2_state.dropped?).to eq false
						expect(d1_task).to eq :exit
						expect(d2_task).to eq :running
						d2_task_go.push true
						sleep 0.2
						expect(d1_state.data).to eq "d1"
						expect(d2_state.data).to eq "d2"
						expect(d1_state.dropped?).to eq true
						expect(d2_state.dropped?).to eq true
						expect(d1_task).to eq :exit
						expect(d2_task).to eq :exit
					}
				}
			}
		}

		t1.join
		t2.join
	end

	it "can be used to iterate over items with Async  blocks, without dropping items, not killing tasks" do
		exchange = Hakuban::LocalExchange.new

		go = Queue.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					expect(go.pop).to eq "d1"
					object_state_sink.send Hakuban::ObjectState.new("d2")
					expect(go.pop).to eq "d2"
					object_state_sink.send Hakuban::ObjectState.new("end")
					expect(go.pop).to eq "end"
				}
			}
		}

		t2 = Thread.new {
			Async {
				exchange.tag("aaa").observe { |tag_observe_contract|
					tag_observe_contract.next { |object_state_stream|
						d1_state = nil
						d2_state = nil
						d1_task = nil
						d1_task_go = Queue.new
						d2_task = nil
						d2_task_go = Queue.new
						object_state_stream.each.async.without_implicit_drop { |state|
							if state.data == "d1"
								d1_state = state
								d1_task = :running
								go.push "d1"
								d1_task_go.pop
								d1_task = :exit
							elsif state.data == "d2"
								d2_state = state
								d2_task = :running
								go.push "d2"
								d2_task_go.pop
								d2_task = :exit
							else
								go.push "end"
							end
						}
						expect(d1_state.data).to eq "d1"
						expect(d2_state.data).to eq "d2"
						expect(d1_state.dropped?).to eq false
						expect(d2_state.dropped?).to eq false
						expect(d1_task).to eq :running
						expect(d2_task).to eq :running
						d1_task_go.push true
						sleep 0.1
						expect(d1_state.data).to eq "d1"
						expect(d2_state.data).to eq "d2"
						expect(d1_state.dropped?).to eq false
						expect(d2_state.dropped?).to eq false
						expect(d1_task).to eq :exit
						expect(d2_task).to eq :running
						d2_task_go.push true
						sleep 0.2
						expect(d1_state.data).to eq "d1"
						expect(d2_state.data).to eq "d2"
						expect(d1_state.dropped?).to eq false
						expect(d2_state.dropped?).to eq false
						expect(d1_task).to eq :exit
						expect(d2_task).to eq :exit
					}
				}
			}
		}

		t1.join
		t2.join
	end


	it "can be used to iterate over items with Thread blocks,         dropping items, not killing tasks" do
		exchange = Hakuban::LocalExchange.new

		go = Queue.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					expect(go.pop).to eq "d1"
					object_state_sink.send Hakuban::ObjectState.new("d2")
					expect(go.pop).to eq "d2"
					object_state_sink.send Hakuban::ObjectState.new("end")
					expect(go.pop).to eq "end"
				}
			}
		}

		t2 = Thread.new {
			exchange.tag("aaa").observe { |tag_observe_contract|
				tag_observe_contract.next { |object_state_stream|
					d1_state = nil
					d2_state = nil
					d1_task = nil
					d1_task_go = Queue.new
					d2_task = nil
					d2_task_go = Queue.new
					object_state_stream.each.thread { |state|
						if state.data == "d1"
							d1_state = state
							d1_task = :running
							go.push "d1"
							d1_task_go.pop
							d1_task = :exit
						elsif state.data == "d2"
							d2_state = state
							d2_task = :running
							go.push "d2"
							d2_task_go.pop
							d2_task = :exit
						else
							go.push "end"
						end
					}
					expect(d1_state.data).to eq "d1"
					expect(d2_state.data).to eq "d2"
					expect(d1_state.dropped?).to eq false
					expect(d2_state.dropped?).to eq false
					expect(d1_task).to eq :running
					expect(d2_task).to eq :running
					d1_task_go.push true
					sleep 0.1
					expect(d1_state.data).to eq "d1"
					expect(d2_state.data).to eq "d2"
					expect(d1_state.dropped?).to eq true
					expect(d2_state.dropped?).to eq false
					expect(d1_task).to eq :exit
					expect(d2_task).to eq :running
					d2_task_go.push true
					sleep 0.2
					expect(d1_state.data).to eq "d1"
					expect(d2_state.data).to eq "d2"
					expect(d1_state.dropped?).to eq true
					expect(d2_state.dropped?).to eq true
					expect(d1_task).to eq :exit
					expect(d2_task).to eq :exit
				}
			}
		}

		t1.join
		t2.join
	end

	it "can be used to iterate over items with Thread blocks, without dropping items, not killing tasks" do
		exchange = Hakuban::LocalExchange.new

		go = Queue.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					expect(go.pop).to eq "d1"
					object_state_sink.send Hakuban::ObjectState.new("d2")
					expect(go.pop).to eq "d2"
					object_state_sink.send Hakuban::ObjectState.new("end")
					expect(go.pop).to eq "end"
				}
			}
		}

		t2 = Thread.new {
			exchange.tag("aaa").observe { |tag_observe_contract|
				tag_observe_contract.next { |object_state_stream|
					d1_state = nil
					d2_state = nil
					d1_task = nil
					d1_task_go = Queue.new
					d2_task = nil
					d2_task_go = Queue.new
					object_state_stream.each.thread.without_implicit_drop { |state|
						if state.data == "d1"
							d1_state = state
							d1_task = :running
							go.push "d1"
							d1_task_go.pop
							d1_task = :exit
						elsif state.data == "d2"
							d2_state = state
							d2_task = :running
							go.push "d2"
							d2_task_go.pop
							d2_task = :exit
						else
							go.push "end"
						end
					}
					expect(d1_state.data).to eq "d1"
					expect(d2_state.data).to eq "d2"
					expect(d1_state.dropped?).to eq false
					expect(d2_state.dropped?).to eq false
					expect(d1_task).to eq :running
					expect(d2_task).to eq :running
					d1_task_go.push true
					sleep 0.1
					expect(d1_state.data).to eq "d1"
					expect(d2_state.data).to eq "d2"
					expect(d1_state.dropped?).to eq false
					expect(d2_state.dropped?).to eq false
					expect(d1_task).to eq :exit
					expect(d2_task).to eq :running
					d2_task_go.push true
					sleep 0.2
					expect(d1_state.data).to eq "d1"
					expect(d2_state.data).to eq "d2"
					expect(d1_state.dropped?).to eq false
					expect(d2_state.dropped?).to eq false
					expect(d1_task).to eq :exit
					expect(d2_task).to eq :exit
				}
			}
		}

		t1.join
		t2.join
	end


	it "can be used to iterate over items with Async  blocks,         dropping items,     killing tasks" do
		exchange = Hakuban::LocalExchange.new

		go = Queue.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					expect(go.pop).to eq "d1"
					object_state_sink.send Hakuban::ObjectState.new("d2")
					expect(go.pop).to eq "d2"
					object_state_sink.send Hakuban::ObjectState.new("end")
					expect(go.pop).to eq "end"
				}
			}
		}

		t2 = Thread.new {
			Async {
				exchange.tag("aaa").observe { |tag_observe_contract|
					tag_observe_contract.next { |object_state_stream|
						d1_state = nil
						d2_state = nil
						d1_task = nil
						d1_task_go = Queue.new
						d2_task = nil
						d2_task_go = Queue.new
						object_state_stream.each.async.kill_on_next { |state|
							if state.data == "d1"
								begin
									d1_state = state
									d1_task = :running
									go.push "d1"
									d1_task_go.pop
									# :unreachable:
									raise
									# :unreachable:
								ensure
									d1_task = :exited
								end
							elsif state.data == "d2"
								begin
									expect(d1_state.data).to eq "d1"
									expect(d1_state.dropped?).to eq true
									expect(d1_task).to eq :exited
									d2_state = state
									d2_task = :running
									go.push "d2"
									d2_task_go.pop
									# :unreachable:
									raise
									# :unreachable:
								ensure
									d2_task = :exited
								end
							else
								go.push "end"
							end
						}
						expect(d1_state.data).to eq "d1"
						expect(d2_state.data).to eq "d2"
						expect(d1_state.dropped?).to eq true
						expect(d2_state.dropped?).to eq true
						expect(d1_task).to eq :exited
						expect(d2_task).to eq :exited
					}
				}
			}
		}

		t1.join
		t2.join
	end


	it "can be used to iterate over items with Async  blocks, without dropping items,     killing tasks" do
		exchange = Hakuban::LocalExchange.new

		go = Queue.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					expect(go.pop).to eq "d1"
					object_state_sink.send Hakuban::ObjectState.new("d2")
					expect(go.pop).to eq "d2"
					object_state_sink.send Hakuban::ObjectState.new("end")
					expect(go.pop).to eq "end"
				}
			}
		}

		t2 = Thread.new {
			Async {
				exchange.tag("aaa").observe { |tag_observe_contract|
					tag_observe_contract.next { |object_state_stream|
						d1_state = nil
						d2_state = nil
						d1_task = nil
						d1_task_go = Queue.new
						d2_task = nil
						d2_task_go = Queue.new
						object_state_stream.each.async.kill_on_next.without_implicit_drop { |state|
							if state.data == "d1"
								begin
									d1_state = state
									d1_task = :running
									go.push "d1"
									d1_task_go.pop
									# :unreachable:
									raise
									# :unreachable:
								ensure
									d1_task = :exited
								end
							elsif state.data == "d2"
								begin
									expect(d1_state.data).to eq "d1"
									expect(d1_state.dropped?).to eq false
									expect(d1_task).to eq :exited
									d2_state = state
									d2_task = :running
									go.push "d2"
									d2_task_go.pop
									# :unreachable:
									raise
									# :unreachable:
								ensure
									d2_task = :exited
								end
							else
								go.push "end"
							end
						}
						expect(d1_state.data).to eq "d1"
						expect(d2_state.data).to eq "d2"
						expect(d1_state.dropped?).to eq false
						expect(d2_state.dropped?).to eq false
						expect(d1_task).to eq :exited
						expect(d2_task).to eq :exited
					}
				}
			}
		}

		t1.join
		t2.join
	end




	it "can be used to iterate over items with Thread blocks,         dropping items,     killing tasks" do
		exchange = Hakuban::LocalExchange.new

		go = Queue.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					expect(go.pop).to eq "d1"
					object_state_sink.send Hakuban::ObjectState.new("d2")
					expect(go.pop).to eq "d2"
					object_state_sink.send Hakuban::ObjectState.new("end")
					expect(go.pop).to eq "end"
				}
			}
		}

		t2 = Thread.new {
			exchange.tag("aaa").observe { |tag_observe_contract|
				tag_observe_contract.next { |object_state_stream|
					d1_state = nil
					d2_state = nil
					d1_task = nil
					d1_task_go = Queue.new
					d2_task = nil
					d2_task_go = Queue.new
					object_state_stream.each.thread.kill_on_next { |state|
						if state.data == "d1"
							begin
								d1_state = state
								d1_task = :running
								go.push "d1"
								d1_task_go.pop
								# :unreachable:
								raise
								# :unreachable:
							ensure
								d1_task = :exited
							end
						elsif state.data == "d2"
							begin
								expect(d1_state.data).to eq "d1"
								expect(d1_state.dropped?).to eq true
								expect(d1_task).to eq :exited
								d2_state = state
								d2_task = :running
								go.push "d2"
								d2_task_go.pop
								# :unreachable:
								raise
								# :unreachable:
							ensure
								d2_task = :exited
							end
						else
							go.push "end"
						end
					}
					expect(d1_state.data).to eq "d1"
					expect(d2_state.data).to eq "d2"
					expect(d1_state.dropped?).to eq true
					expect(d2_state.dropped?).to eq true
					expect(d1_task).to eq :exited
					expect(d2_task).to eq :exited
				}
			}
		}

		t1.join
		t2.join
	end


	it "can be used to iterate over items with Thread blocks, without dropping items,     killing tasks" do
		exchange = Hakuban::LocalExchange.new

		go = Queue.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					expect(go.pop).to eq "d1"
					object_state_sink.send Hakuban::ObjectState.new("d2")
					expect(go.pop).to eq "d2"
					object_state_sink.send Hakuban::ObjectState.new("end")
					expect(go.pop).to eq "end"
				}
			}
		}

		t2 = Thread.new {
			exchange.tag("aaa").observe { |tag_observe_contract|
				tag_observe_contract.next { |object_state_stream|
					d1_state = nil
					d2_state = nil
					d1_task = nil
					d1_task_go = Queue.new
					d2_task = nil
					d2_task_go = Queue.new
					object_state_stream.each.thread.kill_on_next.without_implicit_drop { |state|
						if state.data == "d1"
							begin
								d1_state = state
								d1_task = :running
								go.push "d1"
								d1_task_go.pop
								# :unreachable:
								raise
								# :unreachable:
							ensure
								d1_task = :exited
							end
						elsif state.data == "d2"
							begin
								expect(d1_state.data).to eq "d1"
								expect(d1_state.dropped?).to eq false
								expect(d1_task).to eq :exited
								d2_state = state
								d2_task = :running
								go.push "d2"
								d2_task_go.pop
								# :unreachable:
								raise
								# :unreachable:
							ensure
								d2_task = :exited
							end
						else
							go.push "end"
						end
					}
					expect(d1_state.data).to eq "d1"
					expect(d2_state.data).to eq "d2"
					expect(d1_state.dropped?).to eq false
					expect(d2_state.dropped?).to eq false
					expect(d1_task).to eq :exited
					expect(d2_task).to eq :exited
				}
			}
		}

		t1.join
		t2.join
	end

	it "can pass extra args to block" do
		exchange = Hakuban::LocalExchange.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					object_state_sink.each {}
				}
			}
		}

		t2 = Thread.new {
			exchange.tag("aaa").observe { |tag_observe_contract|
				tag_observe_contract.next { |object_state_stream|
					object_state_stream.each(1) { |state, a1|
						expect(a1).to eq 1
						tag_observe_contract.terminate
					}
				}
			}
		}

		t1.join
		t2.join
	end

	it "can pass extra kwargs to block" do
		exchange = Hakuban::LocalExchange.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					object_state_sink.each {}
				}
			}
		}

		t2 = Thread.new {
			exchange.tag("aaa").observe { |tag_observe_contract|
				tag_observe_contract.next { |object_state_stream|
					object_state_stream.each(a: 1) { |state, a:|
						expect(a).to eq 1
						tag_observe_contract.terminate
					}
				}
			}
		}

		t1.join
		t2.join
	end

	it "can pass extra args and kwargs to block" do
		exchange = Hakuban::LocalExchange.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					object_state_sink.each {}
				}
			}
		}

		t2 = Thread.new {
			exchange.tag("aaa").observe { |tag_observe_contract|
				tag_observe_contract.next { |object_state_stream|
					object_state_stream.each(1, a: 2) { |state, b, a:|
						expect(b).to eq 1
						expect(a).to eq 2
						tag_observe_contract.terminate
					}
				}
			}
		}

		t1.join
		t2.join
	end

	it "can pass extra args and kwargs to block, over multiple steps" do
		exchange = Hakuban::LocalExchange.new

		t1 = Thread.new {
			exchange.object(["aaa"], "xxx").expose { |object_expose_contract|
				object_expose_contract.next { |object_state_sink|
					object_state_sink.send Hakuban::ObjectState.new("d1")
					object_state_sink.each {}
				}
			}
		}

		t2 = Thread.new {
			exchange.tag("aaa").observe { |tag_observe_contract|
				tag_observe_contract.next { |object_state_stream|
					object_state_stream.each(1).without_implicit_drop(a: 2) { |state, b, a:|
						expect(b).to eq 1
						expect(a).to eq 2
						tag_observe_contract.terminate
					}
				}
			}
		}

		t1.join
		t2.join
	end


end
