// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";

contract PaymentReceiptTest is Test {
    PaymentReceipt internal receipt;

    address internal owner = makeAddr("owner");
    address internal gateway = makeAddr("gateway");
    address internal buyer = makeAddr("buyer");
    address internal attacker = makeAddr("attacker");

    string internal constant INITIAL_URI = "ipfs://bafybeigdyrzt5sfp7udm7hu76uh7y26nf3efuylqabf3oclgtqy55fbzdi";

    function setUp() public {
        vm.startPrank(owner);
        receipt = new PaymentReceipt(owner, INITIAL_URI);
        receipt.setMinter(gateway);
        vm.stopPrank();
    }

    function test_MinterMintsReceiptAndSetsURI() public {
        vm.prank(gateway);
        uint256 tokenId = receipt.mintReceipt(buyer);

        assertEq(tokenId, 0);
        assertEq(receipt.ownerOf(tokenId), buyer);
        assertEq(receipt.tokenURI(tokenId), INITIAL_URI);
    }

    function test_RevertWhen_NonMinterCallsMintReceipt() public {
        vm.prank(attacker);
        vm.expectRevert(abi.encodeWithSelector(PaymentReceipt.NotMinter.selector, attacker));
        receipt.mintReceipt(buyer);
    }

    function test_RevertWhen_OwnerWithoutMinterRoleCallsMintReceipt() public {
        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(PaymentReceipt.NotMinter.selector, owner));
        receipt.mintReceipt(buyer);
    }

    function test_SetReceiptURIUpdatesFutureMints() public {
        string memory nextUri = "ipfs://bafkreih4v2x5z6y7w8u9t0a1b2c3d4e5f6g7h8i9j0k1l2m3n4o5p6q";

        vm.prank(owner);
        receipt.setReceiptURI(nextUri);

        vm.prank(gateway);
        uint256 tokenId = receipt.mintReceipt(buyer);

        assertEq(receipt.tokenURI(tokenId), nextUri);
    }
}