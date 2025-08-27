// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

contract FundMe {

    AggregatorV3Interface internal dataFeed;

    mapping (address => uint256) public fundersToAmount;

    uint256 constant MINIMUM_VALUE_WEI = 0.01 * 10 ** 18; // wei
    uint256 constant MINIMUM_VALUE_USD = 100 * 10 ** 18; // usd

    uint256 constant TARGET = 1000 * 10 ** 18;

    address public owner;

    uint256 deploymentTimestamp;
    uint256 lockTime = 100; // s

    address erc20Addr;

    bool public getFundSuccess;

    constructor(uint256 _lockTime) {
        // sepolia测试网
        dataFeed = AggregatorV3Interface(0x694AA1769357215DE4FAC081bf1f309aDC325306);
        owner = msg.sender;
        deploymentTimestamp = block.timestamp;
        lockTime = _lockTime;
    }

    function fund() external payable {
        require(block.timestamp < deploymentTimestamp + lockTime, "window is closed");
        require(msg.value >= MINIMUM_VALUE_WEI, "send more eth");
        fundersToAmount[msg.sender] += msg.value;
    }

    /**
     * Returns the latest answer.
     */
    function getChainlinkDataFeedLatestAnswer() public view returns (int) {
        // prettier-ignore
        (
            /* uint80 roundId */,
            int256 answer,
            /*uint256 startedAt*/,
            /*uint256 updatedAt*/,
            /*uint80 answeredInRound*/
        ) = dataFeed.latestRoundData();
        return answer; // ETH 对 USD的价格，表示1个ETH值多少USD
    }

    function convertEthToUsd(uint256 ethAmount) internal view returns(uint256) {
        // ethAmout单位为wei，ethPrice的精度为10^8，意思是比如1个eth价格是2000，后面要再加多少个零
        uint256 ethPrice = uint256(getChainlinkDataFeedLatestAnswer());
        // 由于chainlink预言机对于获取到的USD的价钱扩大了10^8，所以在ETH转换成USD时，需要除以10^8
        // Chainlink预言机（如AggregatorV3Interface）返回的ETH/USD价格具有8位小数精度。
        // 这意味着，如果当前ETH价格是2000 USD，预言机返回的answer值将是2000 * 10^8 = 200,000,000,000。
        return ethAmount * ethPrice / (10 ** 8); // 精度为10^8
    }
    
    function getFund() external windowClosed onlyOwner {
        require(convertEthToUsd(address(this).balance) >= TARGET, "target is not reached");
        // transfer
        // payable(msg.sender).transfer(address(this).balance);

        // send
        // bool success = payable(msg.sender).send(address(this.balance));
        // require(success, "tx failed");

        // call
        bool success;
        (success, ) = payable(msg.sender).call{value: address(this).balance}("");
        require(success, "transfer tx failed");
        getFundSuccess = true;
    }

    function refund() external windowClosed {
        require(convertEthToUsd(address(this).balance) < TARGET, "target is reached");
        require(fundersToAmount[msg.sender] != 0, "there is no fund for you");
        bool success;
        (success, ) = payable(msg.sender).call{value: address(this).balance}("");
        require(success, "transfer tx failed");
        fundersToAmount[msg.sender] = 0;
    }

    function transferOwnerShip(address newOwner) public onlyOwner {
        owner = newOwner;
    }

    function setFunderToAmount(address funder, uint256 amountToUpdate) external  {
        require(msg.sender == erc20Addr, "you do not have permission to call this function");
        fundersToAmount[funder] = amountToUpdate;
    }

    function setErc20Addr(address _erc20Addr) public onlyOwner {
        erc20Addr = _erc20Addr;
    }

    modifier windowClosed() {
        require(block.timestamp >= deploymentTimestamp + lockTime, "window is not closed");
        _;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "this function can only be called by owner");
        _;
    }
}