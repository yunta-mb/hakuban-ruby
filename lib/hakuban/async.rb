require 'hakuban'
require 'hakuban/manager'
require 'async'

module Hakuban

	class AsyncObjectManager < ObjectManager

		def async_run
			Async { yield }
		end

		def async_join(task)
			task.wait
		end

		def async_stop(task)
			task.stop	
		end
		
	end


	class ObjectManagerBuilder
	
		def with_async(&block)
			build(AsyncObjectManager, block)
		end
		
	end

end