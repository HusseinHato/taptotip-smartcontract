// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title TipJar - minimal, pass-through tipping with optional platform fee
contract TipJar {
    error InvalidRecipient();
    error NoValueSent();
    error FeeTooHigh();
    error ZeroAddress();
    error NotOwner();

    event Tipped(address indexed from, address indexed to, uint256 amount, uint256 fee, string ref);
    event FeeUpdated(uint16 feeBps, address indexed feeRecipient);

    address public owner;
    address public feeRecipient;
    uint16  public feeBps; // 1% = 100 bps

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor(address _owner, address _feeRecipient, uint16 _feeBps) {
        if (_owner == address(0)) revert ZeroAddress();
        if (_feeBps > 10_000) revert FeeTooHigh();
        if (_feeBps > 0 && _feeRecipient == address(0)) revert ZeroAddress();

        owner = _owner;
        feeRecipient = _feeRecipient;
        feeBps = _feeBps;
        emit FeeUpdated(_feeBps, _feeRecipient);
    }

    function tipTo(address payable to, string calldata ref ) external payable {
        if (to == address(0)) revert InvalidRecipient();
        if (msg.value == 0) revert NoValueSent();

        uint256 fee;
        if (feeBps != 0) {
            fee = (msg.value * feeBps) / 10_000;
            if (fee != 0) {
                (bool fOk, ) = payable(feeRecipient).call{value: fee}("");
                require(fOk, "Fee transfer failed");
            }
        }

        uint256 net = msg.value - fee;
        (bool ok, ) = to.call{value: net}("");
        require(ok, "Payout failed");

        emit Tipped(msg.sender, to, msg.value, fee, ref);
    }

    function setFee(address _feeRecipient, uint16 _feeBps) external onlyOwner {
        if (_feeBps > 10_000) revert FeeTooHigh();
        if (_feeBps > 0 && _feeRecipient == address(0)) revert ZeroAddress();
        feeRecipient = _feeRecipient;
        feeBps = _feeBps;
        emit FeeUpdated(_feeBps, _feeRecipient);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        owner = newOwner;
    }

    receive() external payable {}
    function sweep(address payable to) external onlyOwner {
        if (to == address(0)) revert ZeroAddress();
        (bool ok, ) = to.call{value: address(this).balance}("");
        require(ok, "Sweep failed");
    }
}
