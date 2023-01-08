module Hakuban

	class Engine

		def initialize
			raise "Hakuban::Engine is abstract"  if self.class == Hakuban::Engine
			@contracts = []
		end


		def start(exchange)
			@contracts.concat([init(exchange)])
			@contracts.flatten!
			@contracts.compact!
			@contracts.uniq!
		end

		def init(exchange)
			raise "Hakuban::Engine::init is a pure virtual function, descendants should bring their own implementation"
		end

		def stop
			@contracts.each { |contract|
				contract.drop
			}
		end


		
		@@descendants = []


		def self.engines
			@@descendants
		end


		def self.inherited(subclass)
			@@descendants << subclass
		end

	end

end