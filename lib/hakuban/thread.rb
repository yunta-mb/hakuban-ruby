require 'hakuban'
require 'hakuban/manager'

module Hakuban

	class ThreadObjectManager < ObjectManager

		def async_run
			Thread.new { yield }
		end

		def async_join(thread)
			thread.value
		end

		def async_stop(thread)
			thread.kill
		end
		
		def async_filter_out_stop_exception
			yield
		end
		
	end


	class ObjectManagerBuilder
	
		def with_thread(&block)
			build(ThreadObjectManager, block)
		end

	end

end