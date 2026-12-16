
-include .env
export

.PHONY: deploy upgrade

deploy:
	@forge script script/DeployBox.s.sol \
		--rpc-url $(SEPOLIA_RPC_URL) \
		--account $(ACCOUNT) \
		--sender $$(cast wallet address --account $(ACCOUNT)) \
		--broadcast \
		--verify \
		--etherscan-api-key $(ETHERSCAN_API_KEY)

upgrade:
	@forge script script/UpgradeBox.s.sol \
		--rpc-url $(SEPOLIA_RPC_URL) \
		--account $(ACCOUNT) \
		--sender $$(cast wallet address --account $(ACCOUNT)) \
		--broadcast \
		--verify \
		--etherscan-api-key $(ETHERSCAN_API_KEY)
