require 'hakuban'


RSpec.describe Hakuban::Engine do

	it "can be created, used, and stopped" do

		exchange = Hakuban::LocalExchange.new

		class MyBrokenEngine < Hakuban::Engine
		end

		class MyCorrectEngine < Hakuban::Engine
			def init(exchange)
				exchange.object([],0).observe
			end
		end

		expect(Hakuban::Engine.engines.size).to eq 2
		Hakuban::Engine.engines.each { |engine|
			instance = engine.new
			if engine == MyBrokenEngine 
				expect { instance.start(exchange) }.to raise_error(RuntimeError)
			else
				instance.start(exchange)
			end
			instance.stop
		}

	end

end