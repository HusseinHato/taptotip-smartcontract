// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {TipJar} from "src/TipJar.sol";

contract TipJarTest is Test {
    TipJar public tipJar;
    
    address public owner = address(1);
    address public feeRecipient = address(2);
    address public tipper = address(3);
    address public recipient = address(4);
    address public newOwner = address(5);
    
    uint16 public constant DEFAULT_FEE_BPS = 250; // 2.5%
    uint256 public constant TIP_AMOUNT = 1 ether;
    
    event Tipped(address indexed from, address indexed to, uint256 amount, uint256 fee, string ref);
    event FeeUpdated(uint16 feeBps, address indexed feeRecipient);
    
    function setUp() public {
        vm.prank(owner);
        tipJar = new TipJar(owner, feeRecipient, DEFAULT_FEE_BPS);
    }
    
    /*//////////////////////////////////////////////////////////////
                        CONSTRUCTOR TESTS
    //////////////////////////////////////////////////////////////*/
    
    function test_Constructor_Success() public view {
        assertEq(tipJar.owner(), owner);
        assertEq(tipJar.feeRecipient(), feeRecipient);
        assertEq(tipJar.feeBps(), DEFAULT_FEE_BPS);
    }
    
    function test_Constructor_ZeroFeeNoRecipient() public {
        TipJar jar = new TipJar(owner, address(0), 0);
        assertEq(jar.feeBps(), 0);
        assertEq(jar.feeRecipient(), address(0));
    }
    
    function test_Constructor_RevertZeroOwner() public {
        vm.expectRevert(TipJar.ZeroAddress.selector);
        new TipJar(address(0), feeRecipient, DEFAULT_FEE_BPS);
    }
    
    function test_Constructor_RevertFeeTooHigh() public {
        vm.expectRevert(TipJar.FeeTooHigh.selector);
        new TipJar(owner, feeRecipient, 10_001);
    }
    
    function test_Constructor_RevertNonZeroFeeZeroRecipient() public {
        vm.expectRevert(TipJar.ZeroAddress.selector);
        new TipJar(owner, address(0), 100);
    }
    
    function test_Constructor_EmitsFeeUpdated() public {
        vm.expectEmit(true, true, false, true);
        emit FeeUpdated(DEFAULT_FEE_BPS, feeRecipient);
        new TipJar(owner, feeRecipient, DEFAULT_FEE_BPS);
    }
    
    /*//////////////////////////////////////////////////////////////
                           TIPTO TESTS
    //////////////////////////////////////////////////////////////*/
    
    function test_TipTo_Success() public {
        uint256 expectedFee = (TIP_AMOUNT * DEFAULT_FEE_BPS) / 10_000;
        uint256 expectedNet = TIP_AMOUNT - expectedFee;
        
        uint256 recipientBalBefore = recipient.balance;
        uint256 feeRecipientBalBefore = feeRecipient.balance;
        
        vm.deal(tipper, TIP_AMOUNT);
        vm.prank(tipper);
        tipJar.tipTo{value: TIP_AMOUNT}(payable(recipient), "test tip");
        
        assertEq(recipient.balance, recipientBalBefore + expectedNet);
        assertEq(feeRecipient.balance, feeRecipientBalBefore + expectedFee);
    }
    
    function test_TipTo_EmitsTippedEvent() public {
        uint256 expectedFee = (TIP_AMOUNT * DEFAULT_FEE_BPS) / 10_000;
        
        vm.deal(tipper, TIP_AMOUNT);
        vm.prank(tipper);
        
        vm.expectEmit(true, true, false, true);
        emit Tipped(tipper, recipient, TIP_AMOUNT, expectedFee, "test ref");
        
        tipJar.tipTo{value: TIP_AMOUNT}(payable(recipient), "test ref");
    }
    
    function test_TipTo_NoFee() public {
        vm.prank(owner);
        tipJar.setFee(address(0), 0);
        
        uint256 recipientBalBefore = recipient.balance;
        
        vm.deal(tipper, TIP_AMOUNT);
        vm.prank(tipper);
        tipJar.tipTo{value: TIP_AMOUNT}(payable(recipient), "no fee");
        
        assertEq(recipient.balance, recipientBalBefore + TIP_AMOUNT);
    }
    
    function test_TipTo_RevertZeroValue() public {
        vm.prank(tipper);
        vm.expectRevert(TipJar.NoValueSent.selector);
        tipJar.tipTo{value: 0}(payable(recipient), "");
    }
    
    function test_TipTo_RevertZeroAddress() public {
        vm.deal(tipper, TIP_AMOUNT);
        vm.prank(tipper);
        vm.expectRevert(TipJar.InvalidRecipient.selector);
        tipJar.tipTo{value: TIP_AMOUNT}(payable(address(0)), "");
    }
    
    function test_TipTo_EmptyReference() public {
        vm.deal(tipper, TIP_AMOUNT);
        vm.prank(tipper);
        tipJar.tipTo{value: TIP_AMOUNT}(payable(recipient), "");
        // Should succeed with empty string
        assertGt(recipient.balance, 0);
    }
    
    function test_TipTo_LongReference() public {
        string memory longRef = "This is a very long reference string that should still work fine";
        
        vm.deal(tipper, TIP_AMOUNT);
        vm.prank(tipper);
        tipJar.tipTo{value: TIP_AMOUNT}(payable(recipient), longRef);
        
        assertGt(recipient.balance, 0);
    }
    
    /*//////////////////////////////////////////////////////////////
                           SETFEE TESTS
    //////////////////////////////////////////////////////////////*/
    
    function test_SetFee_Success() public {
        address newFeeRecipient = address(99);
        uint16 newFeeBps = 500; // 5%
        
        vm.prank(owner);
        tipJar.setFee(newFeeRecipient, newFeeBps);
        
        assertEq(tipJar.feeRecipient(), newFeeRecipient);
        assertEq(tipJar.feeBps(), newFeeBps);
    }
    
    function test_SetFee_EmitsFeeUpdated() public {
        address newFeeRecipient = address(99);
        uint16 newFeeBps = 500;
        
        vm.expectEmit(true, true, false, true);
        emit FeeUpdated(newFeeBps, newFeeRecipient);
        
        vm.prank(owner);
        tipJar.setFee(newFeeRecipient, newFeeBps);
    }
    
    function test_SetFee_SetToZero() public {
        vm.prank(owner);
        tipJar.setFee(address(0), 0);
        
        assertEq(tipJar.feeBps(), 0);
        assertEq(tipJar.feeRecipient(), address(0));
    }
    
    function test_SetFee_MaxFee() public {
        vm.prank(owner);
        tipJar.setFee(feeRecipient, 10_000); // 100%
        
        assertEq(tipJar.feeBps(), 10_000);
    }
    
    function test_SetFee_RevertNotOwner() public {
        vm.prank(tipper);
        vm.expectRevert(TipJar.NotOwner.selector);
        tipJar.setFee(feeRecipient, 100);
    }
    
    function test_SetFee_RevertFeeTooHigh() public {
        vm.prank(owner);
        vm.expectRevert(TipJar.FeeTooHigh.selector);
        tipJar.setFee(feeRecipient, 10_001);
    }
    
    function test_SetFee_RevertNonZeroFeeZeroRecipient() public {
        vm.prank(owner);
        vm.expectRevert(TipJar.ZeroAddress.selector);
        tipJar.setFee(address(0), 100);
    }
    
    /*//////////////////////////////////////////////////////////////
                      TRANSFEROWNERSHIP TESTS
    //////////////////////////////////////////////////////////////*/
    
    function test_TransferOwnership_Success() public {
        vm.prank(owner);
        tipJar.transferOwnership(newOwner);
        
        assertEq(tipJar.owner(), newOwner);
    }
    
    function test_TransferOwnership_NewOwnerCanCallOnlyOwner() public {
        vm.prank(owner);
        tipJar.transferOwnership(newOwner);
        
        // New owner can set fee
        vm.prank(newOwner);
        tipJar.setFee(address(100), 100);
        
        assertEq(tipJar.feeBps(), 100);
    }
    
    function test_TransferOwnership_OldOwnerCannotCallOnlyOwner() public {
        vm.prank(owner);
        tipJar.transferOwnership(newOwner);
        
        // Old owner cannot set fee
        vm.prank(owner);
        vm.expectRevert(TipJar.NotOwner.selector);
        tipJar.setFee(address(100), 100);
    }
    
    function test_TransferOwnership_RevertNotOwner() public {
        vm.prank(tipper);
        vm.expectRevert(TipJar.NotOwner.selector);
        tipJar.transferOwnership(newOwner);
    }
    
    function test_TransferOwnership_RevertZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert(TipJar.ZeroAddress.selector);
        tipJar.transferOwnership(address(0));
    }
    
    /*//////////////////////////////////////////////////////////////
                        RECEIVE/SWEEP TESTS
    //////////////////////////////////////////////////////////////*/
    
    function test_Receive_AcceptsEther() public {
        uint256 amount = 5 ether;
        vm.deal(tipper, amount);
        
        vm.prank(tipper);
        (bool success, ) = address(tipJar).call{value: amount}("");
        
        assertTrue(success);
        assertEq(address(tipJar).balance, amount);
    }
    
    function test_Sweep_Success() public {
        uint256 amount = 3 ether;
        vm.deal(address(tipJar), amount);
        
        uint256 recipientBalBefore = recipient.balance;
        
        vm.prank(owner);
        tipJar.sweep(payable(recipient));
        
        assertEq(address(tipJar).balance, 0);
        assertEq(recipient.balance, recipientBalBefore + amount);
    }
    
    function test_Sweep_EmptyBalance() public {
        vm.prank(owner);
        tipJar.sweep(payable(recipient));
        
        assertEq(address(tipJar).balance, 0);
    }
    
    function test_Sweep_RevertNotOwner() public {
        vm.deal(address(tipJar), 1 ether);
        
        vm.prank(tipper);
        vm.expectRevert(TipJar.NotOwner.selector);
        tipJar.sweep(payable(recipient));
    }
    
    function test_Sweep_RevertZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert(TipJar.ZeroAddress.selector);
        tipJar.sweep(payable(address(0)));
    }
    
    /*//////////////////////////////////////////////////////////////
                        INTEGRATION TESTS
    //////////////////////////////////////////////////////////////*/
    
    function test_Integration_MultipleTips() public {
        address recipient1 = vm.addr(uint256(10));
        address recipient2 = vm.addr(uint256(11));

        vm.deal(recipient1, 0);
        vm.deal(recipient2, 0);
        vm.deal(feeRecipient, 0);

        uint256 r1Before = recipient1.balance;
        uint256 r2Before = recipient2.balance;
        uint256 feeBefore = feeRecipient.balance;
        
        vm.deal(tipper, 10 ether);
        
        // First tip
        vm.prank(tipper);
        tipJar.tipTo{value: 1 ether}(payable(recipient1), "tip1");
        
        // Second tip
        vm.prank(tipper);
        tipJar.tipTo{value: 2 ether}(payable(recipient2), "tip2");
        
        // Third tip to first recipient
        vm.prank(tipper);
        tipJar.tipTo{value: 0.5 ether}(payable(recipient1), "tip3");
        
        uint256 fee1 = (1 ether * uint256(DEFAULT_FEE_BPS)) / 10_000;
        uint256 fee2 = (2 ether * uint256(DEFAULT_FEE_BPS)) / 10_000;
        uint256 fee3 = (0.5 ether * uint256(DEFAULT_FEE_BPS)) / 10_000;
        
        assertEq(recipient1.balance, r1Before + (1 ether - fee1) + (0.5 ether - fee3));
        assertEq(recipient2.balance, r2Before + (2 ether - fee2));
        assertEq(feeRecipient.balance, feeBefore + fee1 + fee2 + fee3);
    }
    
    function test_Integration_ChangeFeeAndTip() public {
        // Initial tip with 2.5% fee
        vm.deal(tipper, 10 ether);
        vm.prank(tipper);
        tipJar.tipTo{value: 1 ether}(payable(recipient), "first");
        
        uint256 initialFee = feeRecipient.balance;
        
        // Change fee to 5%
        vm.prank(owner);
        tipJar.setFee(feeRecipient, 500);
        
        // Second tip with new fee
        vm.prank(tipper);
        tipJar.tipTo{value: 1 ether}(payable(recipient), "second");
        
        uint256 expectedNewFee = (1 ether * 500) / 10_000;
        assertEq(feeRecipient.balance, initialFee + expectedNewFee);
    }
    
    function test_Integration_OwnershipTransferAndActions() public {
        // Transfer ownership
        vm.prank(owner);
        tipJar.transferOwnership(newOwner);
        
        // New owner changes fee
        vm.prank(newOwner);
        tipJar.setFee(address(200), 1000);
        
        // Verify changes
        assertEq(tipJar.feeBps(), 1000);
        assertEq(tipJar.feeRecipient(), address(200));
        
        // New owner can sweep
        vm.deal(address(tipJar), 1 ether);
        vm.prank(newOwner);
        tipJar.sweep(payable(newOwner));
        assertEq(newOwner.balance, 1 ether);
    }
}