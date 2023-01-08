
module Hakuban

	module Stream

		def each(*args,**kwargs,&block)
			StreamEnumerator.new(self,false,false,false,args,kwargs).call_or_return(&block)
		end

		class KilledOnNext < Exception; end
		
		#TODO: meh
		class StreamEnumerator

			def initialize(stream, without_implicit_drop, async, kill_on_next, args, kwargs)
				@stream, @without_implicit_drop, @async, @kill_on_next, @args, @kwargs = stream, without_implicit_drop, async, kill_on_next, args, kwargs
			end

			def async(*args,**kwargs,&block)
				StreamEnumerator.new(@stream, @without_implicit_drop, :async, @kill_on_next, @args+args, @kwargs.merge(kwargs)).call_or_return(&block)
			end

			def thread(*args,**kwargs,&block)
				StreamEnumerator.new(@stream, @without_implicit_drop, :thread, @kill_on_next, @args+args, @kwargs.merge(kwargs)).call_or_return(&block)
			end
			
			def without_implicit_drop(*args,**kwargs,&block)
				StreamEnumerator.new(@stream, true, @async, @kill_on_next, @args+args, @kwargs.merge(kwargs)).call_or_return(&block)
			end

			def kill_on_next(*args,**kwargs,&block)
				StreamEnumerator.new(@stream, @without_implicit_drop, @async, true, @args+args, @kwargs.merge(kwargs)).call_or_return(&block)
			end

			def call_or_return(&block)
				if block
					Thread.handle_interrupt(Object => :never) {
						begin
							to_kill = nil
							Thread.handle_interrupt(Object => :immediate) {
								while new_item = @stream.next
									case @async
									when false
										sync_call(new_item, block)
									when :async
										if @kill_on_next
											if to_kill
												to_kill.stop
												to_kill.wait
											end
										end
										to_kill = Async(new_item) { |_task, item|
											sync_call(item, block)
										}						
									when :thread
										if @kill_on_next
											if to_kill
												to_kill.raise KilledOnNext.new
												to_kill.value 
											end
										end
										to_kill = Thread.new(new_item) { |item|
											sync_call(item, block)
										}						
									end
								end

								case @async
								when false
								when :async
									if @kill_on_next
										if to_kill
											to_kill.stop
											to_kill.wait
										end
									end
								when :thread
									if @kill_on_next
										if to_kill
											to_kill.raise KilledOnNext.new
											to_kill.value 
										end
									end
								end
							}
						ensure
							#TODO: should we kill still-running sub-tasks here, or await? or maybe kill on exception, and await otherwise?
						end
					}
				else
					self
				end
			end

			private def sync_call(item, block)
				if @without_implicit_drop
					begin
						block.call(item, *@args, **@kwargs)
					rescue KilledOnNext
					end
				else
					Thread.handle_interrupt(Object => :never) {
						begin
							Thread.handle_interrupt(Object => :immediate) {
								block.call(item, *@args, **@kwargs)
							}
						rescue KilledOnNext
						ensure
							item.drop
						end
					}
				end
			end

		end

	end

end