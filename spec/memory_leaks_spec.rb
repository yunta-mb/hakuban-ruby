require 'hakuban'

Thread::abort_on_exception=true
#Thread::ignore_deadlock=true

def get_rss
	open("/proc/self/statm") { |stats| stats.read.split(" ")[1].to_i } * 4096
end 

RSpec.describe Hakuban::Exchange do

	LOAD = "a"*1024*1024

	it "doesn't leak payload data" do
		Hakuban::Exchange.new { |exchange|

			go = Queue.new
			iterations = 1000

			t1 = Thread.new {
				exchange.object_observe_contract([],"xxx").build { |object_observe_contract|
					object_observe_contract.next { |stream|
						i = 0
						stream.each { |state|
							#print ">"
							expect(state.data).to eq LOAD+i.to_s
							expect(state.format).to eq ["t1"]
							expect(state.version).to eq [i]
							expect(state.synchronized_us_ago).to eq 0
							i += 1
							go.push "go"
							break if i == iterations
						}
					}
				}
			}
		 	t2 = Thread.new {
				exchange.object_expose_contract([], "xxx").build { |object_expose_contract|
					object_expose_contract.next { |sink|
						iterations.times { |i|
							#print "<"
							sink.send Hakuban::ObjectState.new(LOAD+i.to_s, version: [i], format: ["t1"])
							go.pop
							GC.start
							raise "Memory quota exceeded"  if get_rss > 100*1024*1024
						}
					}
				}
			}
			t2.join
			t1.join
		}
	end


	it "doesn't leak descriptor data in object-expose/tag-observe scenario" do
		Hakuban::Exchange.new { |exchange|

			go1 = Queue.new
			go2 = Queue.new
			iterations = 1000

			t1 = Thread.new {
				exchange.tag_observe_contract("xxx").build { |tag_observe_contract|
					i = 0
					tag_observe_contract.each { |stream|
						stream.next { |state|
							#print ">"
							expect(stream.descriptor.json["i"]).to eq i
							expect(stream.descriptor.json["load"]).to eq LOAD+i.to_s
							expect(state.data).to eq i.to_s
							expect(state.format).to eq ["t1"]
							expect(state.version).to eq [i]
							expect(state.synchronized_us_ago).to eq 0
							go2.push "go"
						}
						go1.pop
						i += 1
						break if i == iterations
					}
				}
			}
		 	t2 = Thread.new {
				iterations.times { |i|
					exchange.object_expose_contract(["xxx"], {i: i, load: LOAD+i.to_s}).build { |object_expose_contract|
						object_expose_contract.next { |sink|
							#print "<"
							sink.send Hakuban::ObjectState.new(i.to_s, version: [i], format: ["t1"])
							go2.pop
							GC.start
							raise "Memory quota exceeded"  if get_rss > 100*1024*1024
						}
					}
					go1.push "go"
				}
			}
			t2.join
			t1.join
		}
	end


	it "doesn't leak descriptor data in tag-expose/object-observe scenario" do
		Hakuban::Exchange.new { |exchange|

			go2 = Queue.new
			iterations = 1000

			t1 = Thread.new {
				iterations.times { |i|
					exchange.object_observe_contract(["xxx"], {i: i, load: LOAD+i.to_s}).build { |object_observe_contract|
						object_observe_contract.next { |stream|
							stream.next { |state|
								#print ">"
								expect(state.data).to eq i.to_s
								expect(state.format).to eq ["t1"]
								expect(state.version).to eq [i]
								expect(state.synchronized_us_ago).to eq 0
							}
						}
					}
					go2.push "go"
				}
			}
		 	t2 = Thread.new {
				exchange.tag_expose_contract("xxx").build { |tag_expose_contract|
					i = 0
					tag_expose_contract.each { |sink|
						#print "<"
						expect(sink.descriptor.json["i"]).to eq i
						expect(sink.descriptor.json["load"]).to eq LOAD+i.to_s
						sink.send Hakuban::ObjectState.new(i.to_s, version: [i], format: ["t1"])
						go2.pop
						GC.start
						raise "Memory quota exceeded"  if get_rss > 100*1024*1024
						i += 1
						break if i == iterations
					}
				}
			}
			t2.join
			t1.join
		}
	end

end