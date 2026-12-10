// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Errors} from "@openzeppelin/contracts/interfaces/draft-IERC6093.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";
import {PagoToken} from "../src/PagoToken.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";

contract PaymentGatewayTest is Test {
    bytes32 internal constant PERMIT_TYPEHASH =
        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)");

    PagoToken internal token;
    PaymentReceipt internal nft;
    PaymentGateway internal gw;

    address internal owner = makeAddr("owner");
    address internal merchant = makeAddr("merchant");
    address internal alice = makeAddr("alice");
    address internal attacker = makeAddr("attacker");

    uint16 internal constant INITIAL_FEE_BPS = 250; // 2.5%
    string internal constant INITIAL_RECEIPT_URI = "ipfs://bafybeigdyrzt5sfp7udm7hu76uh7y26nf3efuylqabf3oclgtqy55fbzdi";

    function setUp() public {
        vm.startPrank(owner);
        token = new PagoToken(owner);
        nft = new PaymentReceipt(owner, INITIAL_RECEIPT_URI);
        gw = new PaymentGateway(
            IERC20(address(token)),
            IReceiptNFT(address(nft)),
            owner,
            INITIAL_FEE_BPS
        );
        nft.setMinter(address(gw));
        vm.stopPrank();

        deal(address(token), alice, 1_000e18);
    }

    function _signPermit(
        address permitOwner,
        uint256 privateKey,
        address spender,
        uint256 value,
        uint256 nonce,
        uint256 deadline
    ) internal view returns (uint8 v, bytes32 r, bytes32 s) {
        bytes32 structHash = keccak256(
            abi.encode(
                PERMIT_TYPEHASH,
                permitOwner,
                spender,
                value,
                nonce,
                deadline
            )
        );
        bytes32 digest = keccak256(
            abi.encodePacked("\x19\x01", token.DOMAIN_SEPARATOR(), structHash)
        );
        (v, r, s) = vm.sign(privateKey, digest);
    }

    function test_pay_creditsMerchantAndMintsReceipt() public {
        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        uint256 id = gw.pay(merchant, 100e18, "order-1");
        vm.stopPrank();

        assertEq(nft.ownerOf(id), alice);
        assertEq(gw.pending(merchant), 97.5e18);
        assertEq(gw.accruedFees(), 2.5e18);
    }

    function test_pay_emitsPaymentReceived() public {
        uint256 amount = 100e18;
        uint256 expectedFee = 2.5e18;
        bytes32 orderRef = "order-event-1";

        vm.prank(alice);
        token.approve(address(gw), amount);

        vm.expectEmit(true, true, true, true, address(gw));
        emit PaymentGateway.PaymentReceived(orderRef, alice, merchant, amount, expectedFee, 0);

        vm.prank(alice);
        gw.pay(merchant, amount, orderRef);
    }

    function test_pay_revertsWithoutAllowance() public {
        uint256 amount = 100e18;

        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(
                IERC20Errors.ERC20InsufficientAllowance.selector,
                address(gw),
                0,
                amount
            )
        );
        gw.pay(merchant, amount, "order-no-allowance");
    }

    function test_pay_revertsOnDuplicateOrderRef() public {
        bytes32 orderRef = "order-dup-1";

        vm.startPrank(alice);
        token.approve(address(gw), 200e18);
        gw.pay(merchant, 100e18, orderRef);

        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.OrderAlreadyPaid.selector, orderRef));
        gw.pay(merchant, 100e18, orderRef);
        vm.stopPrank();
    }

    function test_pay_revertsOnZeroAmount() public {
        vm.prank(alice);
        vm.expectRevert(PaymentGateway.ZeroAmount.selector);
        gw.pay(merchant, 0, "order-zero");
    }

    function test_withdraw_transfersPendingAndRevertsWhenEmpty() public {
        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        gw.pay(merchant, 100e18, "order-withdraw-1");
        vm.stopPrank();

        uint256 merchantBalanceBefore = token.balanceOf(merchant);

        vm.startPrank(merchant);
        gw.withdraw();
        assertEq(gw.pending(merchant), 0);
        assertEq(token.balanceOf(merchant), merchantBalanceBefore + 97.5e18);

        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        gw.withdraw();
        vm.stopPrank();
    }

    function test_pay_revertsWhenPaused() public {
        vm.prank(owner);
        gw.pause();

        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        gw.pay(merchant, 100e18, "order-paused");
        vm.stopPrank();
    }

function test_setFeeBps_revertsIfNotOwner() public {
        vm.prank(attacker);
        vm.expectRevert(
            abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, attacker)
        );
        gw.setFeeBps(300);
    }

    function test_setFeeBps_revertsIfAboveMaxFee() public {
    uint16 maxFee = gw.MAX_FEE_BPS();
    uint16 tooHigh = maxFee + 1;

    vm.prank(owner);
    vm.expectRevert(
        abi.encodeWithSelector(
            PaymentGateway.FeeTooHigh.selector,
            tooHigh,
            maxFee
        )
    );
    gw.setFeeBps(tooHigh);
}

    function test_payWithPermit_succeedsWithValidSignature() public {
        (address signer, uint256 pk) = makeAddrAndKey("signer");
        uint256 amount = 200e18;
        uint256 deadline = block.timestamp + 1 hours;
        bytes32 orderRef = "order-permit-ok";

        deal(address(token), signer, amount);

        (uint8 v, bytes32 r, bytes32 s) = _signPermit(
            signer,
            pk,
            address(gw),
            amount,
            token.nonces(signer),
            deadline
        );

        vm.prank(signer);
        uint256 receiptId = gw.payWithPermit(
            merchant,
            amount,
            orderRef,
            deadline,
            v,
            r,
            s
        );

        assertEq(nft.ownerOf(receiptId), signer);
        assertEq(gw.pending(merchant), 195e18);
        assertEq(gw.accruedFees(), 5e18);
        assertTrue(gw.paid(orderRef));
    }

    function test_payWithPermit_revertsWhenExpiredAndNoAllowance() public {
        (address signer, uint256 pk) = makeAddrAndKey("signer");
        uint256 amount = 200e18;
        uint256 deadline = block.timestamp + 1 hours;
        bytes32 orderRef = "order-permit-expired";

        deal(address(token), signer, amount);

        (uint8 v, bytes32 r, bytes32 s) = _signPermit(
            signer,
            pk,
            address(gw),
            amount,
            token.nonces(signer),
            deadline
        );

        vm.warp(deadline + 1);

        // Como `permit` vence y se captura en `try/catch`, `pay()` continúa e intenta `safeTransferFrom`,
        // revirtiendo por falta de allowance (`ERC20InsufficientAllowance`).
        vm.prank(signer);
        vm.expectRevert(
            abi.encodeWithSelector(
                IERC20Errors.ERC20InsufficientAllowance.selector,
                address(gw),
                0,
                amount
            )
        );
        gw.payWithPermit(merchant, amount, orderRef, deadline, v, r, s);
    }
    function testFuzz_pay_splitsAmountExactly(uint256 amount, uint16 feeBps) public {
        amount = bound(amount, 1, 1_000e18);
        feeBps = uint16(bound(feeBps, 0, gw.MAX_FEE_BPS()));

        deal(address(token), alice, amount);

        vm.prank(owner);
        gw.setFeeBps(feeBps);

        bytes32 orderRef = keccak256(abi.encode(amount, feeBps));

        vm.startPrank(alice);
        token.approve(address(gw), amount);
        uint256 receiptId = gw.pay(merchant, amount, orderRef);
        vm.stopPrank();

        assertEq(nft.ownerOf(receiptId), alice);
        assertEq(gw.pending(merchant) + gw.accruedFees(), amount);
        assertEq(token.balanceOf(address(gw)), amount);
    }

    function testFuzz_withdraw_onlyOwnBalance(address stranger) public {
        vm.assume(stranger != merchant);

        uint256 amount = 100e18;
        bytes32 orderRef = "order-fuzz-withdraw";

        vm.startPrank(alice);
        token.approve(address(gw), amount);
        gw.pay(merchant, amount, orderRef);
        vm.stopPrank();

        vm.prank(stranger);
        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        gw.withdraw();
    }
    function test_constructor_revertsOnZeroAddressOrHighFee() public {
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);
        new PaymentGateway(IERC20(address(0)), IReceiptNFT(address(nft)), owner, INITIAL_FEE_BPS);

        vm.expectRevert(PaymentGateway.ZeroAddress.selector);
        new PaymentGateway(IERC20(address(token)), IReceiptNFT(address(0)), owner, INITIAL_FEE_BPS);

        vm.expectRevert(
            abi.encodeWithSelector(Ownable.OwnableInvalidOwner.selector, address(0))
        );
        new PaymentGateway(IERC20(address(token)), IReceiptNFT(address(nft)), address(0), INITIAL_FEE_BPS);

        uint16 maxFee = gw.MAX_FEE_BPS();
        uint16 tooHigh = maxFee + 1;

        vm.expectRevert(
            abi.encodeWithSelector(PaymentGateway.FeeTooHigh.selector, tooHigh, maxFee)
        );
        new PaymentGateway(IERC20(address(token)), IReceiptNFT(address(nft)), owner, tooHigh);
    }

    function test_withdrawFees_successAndReverts() public {
        address feeRecipient = makeAddr("feeRecipient");

        vm.prank(owner);
        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        gw.withdrawFees(feeRecipient);

        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        gw.pay(merchant, 100e18, "order-fee-1");
        vm.stopPrank();

        vm.prank(attacker);
        vm.expectRevert(
            abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, attacker)
        );
        gw.withdrawFees(feeRecipient);

        vm.prank(owner);
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);
        gw.withdrawFees(address(0));

        uint256 beforeBal = token.balanceOf(feeRecipient);
        vm.prank(owner);
        gw.withdrawFees(feeRecipient);

        assertEq(gw.accruedFees(), 0);
        assertEq(token.balanceOf(feeRecipient), beforeBal + 2.5e18);
    }

    function test_pauseUnpause_and_setFeeBpsUpdates() public {
        vm.startPrank(owner);
        gw.pause();
        gw.unpause();

        uint16 oldFee = gw.feeBps();
        uint16 newFee = 500;
        vm.expectEmit(true, true, true, true, address(gw));
        emit PaymentGateway.FeeUpdated(oldFee, newFee);
        gw.setFeeBps(newFee);
        vm.stopPrank();

        assertEq(gw.feeBps(), newFee);

        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        gw.pay(merchant, 100e18, "order-after-unpause");
        vm.stopPrank();

        assertEq(gw.accruedFees(), 5e18);
        assertEq(gw.pending(merchant), 95e18);
    }
}